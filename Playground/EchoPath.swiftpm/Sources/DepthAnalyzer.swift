import ARKit

struct DepthResult: Sendable {
    var left: Float
    var center: Float
    var right: Float
}

/// Stateless helper — marking as `Sendable` lets it be safely shared
/// across concurrency domains without any actor isolation.
final class DepthAnalyzer: Sendable {

    func analyze(depthMap: CVPixelBuffer) -> DepthResult {

        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

        let width  = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)

        guard let baseAddress = CVPixelBufferGetBaseAddress(depthMap) else {
            return DepthResult(left: 0, center: 0, right: 0)
        }

        let buffer = baseAddress.assumingMemoryBound(to: Float32.self)
        let regionWidth = width / 3

        var leftSum: Float = 0, centerSum: Float = 0, rightSum: Float = 0

        for y in 0..<height {
            for x in 0..<width {
                let value = buffer[y * width + x]
                if x < regionWidth {
                    leftSum += value
                } else if x < regionWidth * 2 {
                    centerSum += value
                } else {
                    rightSum += value
                }
            }
        }

        let totalPixels = Float(width * height / 3)
        return DepthResult(
            left:   leftSum   / totalPixels,
            center: centerSum / totalPixels,
            right:  rightSum  / totalPixels
        )
    }
}
