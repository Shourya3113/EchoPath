import SwiftUI
import RealityKit
import ARKit
import UIKit

struct ARExperienceView: UIViewRepresentable {

    @Binding var statusText: String

    func makeCoordinator() -> Coordinator {
        Coordinator(statusText: $statusText)
    }

    @MainActor
    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)

        let configuration = ARWorldTrackingConfiguration()
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            configuration.frameSemantics = .sceneDepth
        }

        arView.session.delegate = context.coordinator
        arView.session.run(configuration)

        context.coordinator.setupOverlay(on: arView)

        return arView
    }

    @MainActor
    func updateUIView(_ uiView: ARView, context: Context) {}

    // MARK: - Coordinator

    /// Coordinator runs AR session callbacks on a background thread.
    /// All UI / @Binding mutations are explicitly hopped to MainActor.
    @MainActor
    final class Coordinator: NSObject, ARSessionDelegate {

        // AudioEngineManager is isolated to its own actor so it's safe to
        // call from any context.
        let audioManager = AudioEngineManager()

        private let heatmapView = UIImageView()
        private var statusBinding: Binding<String>

        init(statusText: Binding<String>) {
            self.statusBinding = statusText
        }

        func setupOverlay(on view: ARView) {
            heatmapView.frame = view.bounds
            heatmapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            heatmapView.contentMode = .scaleToFill
            heatmapView.alpha = 0.5
            view.addSubview(heatmapView)
        }

        // ARSessionDelegate is called on an arbitrary background thread.
        // We use `nonisolated` so Swift 6 allows this, then we explicitly
        // send results back to MainActor where needed.
        nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {

            // ── 1. Update audio listener (AudioEngineManager is actor-isolated) ──
            let transform = frame.camera.transform
            Task { await audioManager.updateListener(transform: transform) }

            // ── 2. Process depth map ──
            guard let depthData = frame.sceneDepth else { return }
            let depthMap = depthData.depthMap

            CVPixelBufferLockBaseAddress(depthMap, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

            let width  = CVPixelBufferGetWidth(depthMap)
            let height = CVPixelBufferGetHeight(depthMap)

            guard let baseAddress = CVPixelBufferGetBaseAddress(depthMap) else { return }
            let buffer = baseAddress.assumingMemoryBound(to: Float32.self)

            let regionWidth = width / 3
            let startY = height / 4
            let endY   = height * 3 / 4

            var leftSum: Float = 0, centerSum: Float = 0, rightSum: Float = 0
            var leftCount = 0,      centerCount = 0,      rightCount = 0

            for y in startY..<endY {
                for x in 0..<width {
                    let depth = buffer[y * width + x]
                    guard depth > 0 else { continue }

                    if x < regionWidth {
                        leftSum += depth;   leftCount += 1
                    } else if x < regionWidth * 2 {
                        centerSum += depth; centerCount += 1
                    } else {
                        rightSum += depth;  rightCount += 1
                    }
                }
            }

            let leftAvg   = leftCount   > 0 ? leftSum   / Float(leftCount)   : 3.0
            let centerAvg = centerCount > 0 ? centerSum / Float(centerCount) : 3.0
            let rightAvg  = rightCount  > 0 ? rightSum  / Float(rightCount)  : 3.0

            // ── 3. Update audio (actor hop) ──
            Task {
                await audioManager.updateFinal(
                    leftDepth: leftAvg,
                    centerDepth: centerAvg,
                    rightDepth: rightAvg
                )
            }

            // ── 4. Compute status string ──
            let newStatus: String
            if centerAvg > 1.5 {
                newStatus = "Clear Path Ahead"
            } else if centerAvg > 0.6 {
                newStatus = "Caution Ahead"
            } else if leftAvg > rightAvg {
                newStatus = "Path Open Left"
            } else if rightAvg > leftAvg {
                newStatus = "Path Open Right"
            } else {
                newStatus = "Obstacle Ahead"
            }

            // ── 5. Build heatmap pixel data (pure computation, no shared state) ──
            var pixelData = [UInt8](repeating: 0, count: width * height * 4)

            for y in 0..<height {
                for x in 0..<width {
                    let depth      = buffer[y * width + x]
                    let pixelIndex = (y * width + x) * 4

                    let r: UInt8, g: UInt8, b: UInt8
                    if depth < 0.6 {
                        (r, g, b) = (255, 0, 0)
                    } else if depth < 1.5 {
                        (r, g, b) = (255, 255, 0)
                    } else {
                        (r, g, b) = (0, 0, 255)
                    }

                    pixelData[pixelIndex]     = r
                    pixelData[pixelIndex + 1] = g
                    pixelData[pixelIndex + 2] = b
                    pixelData[pixelIndex + 3] = 160
                }
            }

            // Build CGImage while still on background thread (no shared state used)
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            guard
                let provider = CGDataProvider(data: Data(pixelData) as CFData),
                let cgImage  = CGImage(
                    width: width, height: height,
                    bitsPerComponent: 8, bitsPerPixel: 32,
                    bytesPerRow: width * 4,
                    space: colorSpace,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                    provider: provider,
                    decode: nil, shouldInterpolate: false,
                    intent: .defaultIntent
                )
            else { return }

            // Capture values so the Task closure is Sendable
            let capturedStatus = newStatus
            let capturedImage  = cgImage

            // ── 6. All UI updates go to MainActor ──
            Task { @MainActor in
                self.statusBinding.wrappedValue = capturedStatus

                let uiImage = UIImage(cgImage: capturedImage)
                let rotated = UIImage(
                    cgImage: capturedImage,
                    scale: uiImage.scale,
                    orientation: .right
                )
                self.heatmapView.image = rotated
            }
        }
    }
}
