import ARKit

struct DepthResult {
    var left: Float
    var center: Float
    var right: Float
}

class DepthAnalyzer {
    
    func analyze(depthMap: CVPixelBuffer) -> DepthResult {
        
        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        
        let width = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)
        
        let baseAddress = CVPixelBufferGetBaseAddress(depthMap)
        let buffer = baseAddress?.assumingMemoryBound(to: Float32.self)
        
        var leftSum: Float = 0
        var centerSum: Float = 0
        var rightSum: Float = 0
        
        let regionWidth = width / 3
        
        if let buffer = buffer {
            for y in 0..<height {
                for x in 0..<width {
                    let index = y * width + x
                    let value = buffer[index]
                    
                    if x < regionWidth {
                        leftSum += value
                    } else if x < regionWidth * 2 {
                        centerSum += value
                    } else {
                        rightSum += value
                    }
                }
            }
        }
        
        CVPixelBufferUnlockBaseAddress(depthMap, .readOnly)
        
        let totalPixels = Float(width * height / 3)
        
        return DepthResult(
            left: leftSum / totalPixels,
            center: centerSum / totalPixels,
            right: rightSum / totalPixels
        )
    }
}
