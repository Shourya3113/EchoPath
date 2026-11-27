import SwiftUI
import RealityKit
import ARKit
import UIKit

struct ARExperienceView: UIViewRepresentable {
    
    @Binding var statusText: String
    
    func makeCoordinator() -> Coordinator {
        Coordinator(statusText: $statusText)
    }
    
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
    
    func updateUIView(_ uiView: ARView, context: Context) {}
    
    class Coordinator: NSObject, ARSessionDelegate {
        
        let audioManager = AudioEngineManager()
        private var heatmapView = UIImageView()
        private var statusText: Binding<String>
        
        init(statusText: Binding<String>) {
            self.statusText = statusText
        }
        
        func setupOverlay(on view: ARView) {
            heatmapView.frame = UIScreen.main.bounds
            heatmapView.contentMode = .scaleToFill
            heatmapView.alpha = 0.5
            view.addSubview(heatmapView)
        }
        
        func session(_ session: ARSession, didUpdate frame: ARFrame) {
            
            audioManager.updateListener(transform: frame.camera.transform)
            
            guard let depthData = frame.sceneDepth else { return }
            let depthMap = depthData.depthMap
            
            CVPixelBufferLockBaseAddress(depthMap, .readOnly)
            
            let width = CVPixelBufferGetWidth(depthMap)
            let height = CVPixelBufferGetHeight(depthMap)
            
            guard let baseAddress = CVPixelBufferGetBaseAddress(depthMap) else {
                CVPixelBufferUnlockBaseAddress(depthMap, .readOnly)
                return
            }
            
            let buffer = baseAddress.assumingMemoryBound(to: Float32.self)
            
            let regionWidth = width / 3
            let startY = height / 4
            let endY = height * 3 / 4
            
            var leftSum: Float = 0
            var centerSum: Float = 0
            var rightSum: Float = 0
            
            var leftCount = 0
            var centerCount = 0
            var rightCount = 0
            
            for y in startY..<endY {
                for x in 0..<width {
                    
                    let index = y * width + x
                    let depth = buffer[index]
                    if depth <= 0 { continue }
                    
                    if x < regionWidth {
                        leftSum += depth
                        leftCount += 1
                    } else if x < regionWidth * 2 {
                        centerSum += depth
                        centerCount += 1
                    } else {
                        rightSum += depth
                        rightCount += 1
                    }
                }
            }
            
            let leftAvg = leftCount > 0 ? leftSum / Float(leftCount) : 3.0
            let centerAvg = centerCount > 0 ? centerSum / Float(centerCount) : 3.0
            let rightAvg = rightCount > 0 ? rightSum / Float(rightCount) : 3.0
            
            audioManager.updateFinal(
                leftDepth: leftAvg,
                centerDepth: centerAvg,
                rightDepth: rightAvg
            )
            
            var newStatus = "Analyzing..."
            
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
            
            DispatchQueue.main.async {
                self.statusText.wrappedValue = newStatus
            }
            
            var pixelData = [UInt8](repeating: 0, count: width * height * 4)
            
            for y in 0..<height {
                for x in 0..<width {
                    
                    let index = y * width + x
                    let depth = buffer[index]
                    let pixelIndex = index * 4
                    
                    var r: UInt8 = 0
                    var g: UInt8 = 0
                    var b: UInt8 = 0
                    
                    if depth < 0.6 {
                        r = 255
                    } else if depth < 1.5 {
                        r = 255
                        g = 255
                    } else {
                        b = 255
                    }
                    
                    pixelData[pixelIndex] = r
                    pixelData[pixelIndex + 1] = g
                    pixelData[pixelIndex + 2] = b
                    pixelData[pixelIndex + 3] = 160
                }
            }
            
            CVPixelBufferUnlockBaseAddress(depthMap, .readOnly)
            
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let provider = CGDataProvider(data: Data(pixelData) as CFData)!
            
            if let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            ) {
                DispatchQueue.main.async {
                    let image = UIImage(cgImage: cgImage)
                    let rotated = UIImage(
                        cgImage: image.cgImage!,
                        scale: image.scale,
                        orientation: .right
                    )
                    self.heatmapView.image = rotated
                }
            }
        }
    }
}
