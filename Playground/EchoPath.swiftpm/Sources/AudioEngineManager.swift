import AVFoundation
import simd

/// Isolated as an `actor` so all mutations to engine/player state are
/// automatically serialised — satisfying Swift 6 strict concurrency.
actor AudioEngineManager {

    private let engine      = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()
    private let player      = AVAudioPlayerNode()

    private var currentPosition = AVAudio3DPoint(x: 0, y: 0, z: -1)
    private var currentVolume: Float = 0.0

    init() {
        // All setup inlined here — actor `init` is fully isolated to self,
        // so direct calls to engine/player/environment are safe in Swift 6.
        engine.attach(environment)
        engine.attach(player)

        engine.connect(player, to: environment, format: nil)
        engine.connect(environment, to: engine.mainMixerNode, format: nil)

        environment.renderingAlgorithm = .HRTF

        try? engine.start()

        // Build and schedule the looping tone buffer
        let sampleRate: Float = 44100
        let duration: Float   = 1.0
        let frameCount        = AVAudioFrameCount(sampleRate * duration)
        let format            = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 2)!

        if let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) {
            buffer.frameLength = frameCount
            let theta = 2.0 * Float.pi * 420.0 / sampleRate
            for frame in 0..<Int(frameCount) {
                let sample = sin(theta * Float(frame)) * 0.3
                buffer.floatChannelData![0][frame] = sample
                buffer.floatChannelData![1][frame] = sample
            }
            player.scheduleBuffer(buffer, at: nil, options: .loops)
        }

        player.play()
    }

    func updateListener(transform: simd_float4x4) {
        let position = transform.columns.3
        environment.listenerPosition = AVAudio3DPoint(
            x: position.x,
            y: position.y,
            z: position.z
        )
    }

    func updateFinal(leftDepth: Float,
                     centerDepth: Float,
                     rightDepth: Float) {

        func color(for depth: Float) -> String {
            if depth < 0.6 { return "red" }
            if depth < 1.5 { return "yellow" }
            return "blue"
        }

        let leftColor   = color(for: leftDepth)
        let centerColor = color(for: centerDepth)
        let rightColor  = color(for: rightDepth)

        var targetPosition = AVAudio3DPoint(x: 0, y: 0, z: -1)
        var targetVolume: Float = 0.0

        if centerColor == "blue" {
            targetPosition = AVAudio3DPoint(x: 0, y: 0, z: -1)
            targetVolume   = 0.15
        } else if centerColor == "yellow" {
            targetPosition = AVAudio3DPoint(x: 0, y: 0, z: -1)
            targetVolume   = 0.25
        } else if leftColor == "blue" {
            targetPosition = AVAudio3DPoint(x: -1.2, y: 0, z: -1)
            targetVolume   = 0.2
        } else if rightColor == "blue" {
            targetPosition = AVAudio3DPoint(x: 1.2, y: 0, z: -1)
            targetVolume   = 0.2
        } else {
            targetVolume = 0.0
        }

        currentPosition.x += (targetPosition.x - currentPosition.x) * 0.1
        currentPosition.z += (targetPosition.z - currentPosition.z) * 0.1
        currentVolume     += (targetVolume - currentVolume) * 0.1

        player.position = currentPosition
        player.volume   = currentVolume
    }
}
