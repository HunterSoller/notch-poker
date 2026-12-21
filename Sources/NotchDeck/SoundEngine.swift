import AVFoundation
import Foundation

/// Zero-dependency procedural audio synth for crisp, cozy playing-card clicks & cheerful chimes.
final class SoundEngine {
    static let shared = SoundEngine()

    private let engine = AVAudioEngine()
    private let sampleRate: Double = 44100.0
    private var format: AVAudioFormat!
    private var nodes: [AVAudioPlayerNode] = []
    private var nextNodeIndex = 0
    private let queue = DispatchQueue(label: "com.notchdeck.sound", qos: .userInteractive)
    private var isStarted = false

    var isMuted: Bool {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: "notchdeck.muted")
        }
    }

    private init() {
        self.isMuted = UserDefaults.standard.bool(forKey: "notchdeck.muted")
        self.format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
        for _ in 0..<6 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            nodes.append(node)
        }
        engine.mainMixerNode.outputVolume = 0.30
    }

    private func ensureStarted() {
        guard !isStarted else { return }
        do {
            try engine.start()
            for node in nodes { node.play() }
            isStarted = true
        } catch {}
    }

    private func playSamples(_ samples: [Float]) {
        guard !isMuted, !samples.isEmpty else { return }
        queue.async { [weak self] in
            guard let self else { return }
            self.ensureStarted()
            guard self.isStarted,
                  let buffer = AVAudioPCMBuffer(pcmFormat: self.format, frameCapacity: AVAudioFrameCount(samples.count)) else {
                return
            }
            buffer.frameLength = AVAudioFrameCount(samples.count)
            if let ch = buffer.floatChannelData?[0] {
                for i in 0..<samples.count { ch[i] = samples[i] }
            }
            let node = self.nodes[self.nextNodeIndex]
            self.nextNodeIndex = (self.nextNodeIndex + 1) % self.nodes.count
            node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        }
    }

    private func synthTone(freqStart: Double, freqEnd: Double, duration: Double, volume: Double, wave: String = "sine") -> [Float] {
        let count = Int(sampleRate * duration)
        var out = [Float](repeating: 0, count: count)
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            let easedT = pow(t, 0.58)
            let freq = freqStart + (freqEnd - freqStart) * easedT
            phase += 2.0 * Double.pi * freq / sampleRate
            let sample: Double
            switch wave {
            case "triangle":
                sample = 2.0 * abs(2.0 * ((phase / (2.0 * Double.pi)) - floor(phase / (2.0 * Double.pi) + 0.5))) - 1.0
            default:
                sample = sin(phase)
            }
            let attack = min(1.0, Double(i) / (sampleRate * 0.004))
            let env = attack * pow(1.0 - t, 2.0)
            out[i] = Float(sample * env * volume)
        }
        return out
    }

    /// Soft filtered noise burst simulating crisp paper card flicks!
    private func synthCardFlick(duration: Double, volume: Double) -> [Float] {
        let count = Int(sampleRate * duration)
        var out = [Float](repeating: 0, count: count)
        var prev = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            let noise = Double.random(in: -1...1)
            let smooth = prev * 0.62 + noise * 0.38
            prev = smooth
            let env = sin(t * Double.pi) * pow(1.0 - t, 1.3)
            out[i] = Float(smooth * env * volume)
        }
        return out
    }

    func playDrawerOpen() {
        playSamples(synthTone(freqStart: 280, freqEnd: 560, duration: 0.08, volume: 0.16, wave: "sine"))
    }

    func playDrawerClose() {
        playSamples(synthTone(freqStart: 460, freqEnd: 210, duration: 0.07, volume: 0.12, wave: "sine"))
    }

    func playCardHold(held: Bool) {
        let s = held
            ? synthTone(freqStart: 540, freqEnd: 780, duration: 0.055, volume: 0.22, wave: "triangle")
            : synthTone(freqStart: 440, freqEnd: 310, duration: 0.05, volume: 0.18, wave: "triangle")
        playSamples(s)
    }

    func playCardDeal(count: Int = 5) {
        let stepSec = 0.042
        let total = Int(sampleRate * (stepSec * Double(max(count, 1)) + 0.06))
        var out = [Float](repeating: 0, count: total)
        for idx in 0..<count {
            let start = Int(Double(idx) * stepSec * sampleRate)
            let flick = synthCardFlick(duration: 0.048, volume: 0.36)
            for i in 0..<flick.count where start + i < total {
                out[start + i] += flick[i]
            }
        }
        playSamples(out)
    }

    func playChipTick(step: Int) {
        let notes = [440.0, 493.88, 554.37, 659.25, 739.99, 880.0, 987.77, 1108.73]
        let f = notes[min(step, notes.count - 1)]
        playSamples(synthTone(freqStart: f, freqEnd: f * 1.03, duration: 0.085, volume: 0.24, wave: "triangle"))
    }

    func playMultPop(step: Int) {
        let base = 392.0 * pow(1.12246, Double(min(step, 10)))
        let a = synthTone(freqStart: base, freqEnd: base * 1.45, duration: 0.12, volume: 0.26, wave: "triangle")
        let b = synthTone(freqStart: base * 1.5, freqEnd: base * 2.0, duration: 0.10, volume: 0.16, wave: "sine")
        var out = a
        for i in 0..<min(out.count, b.count) { out[i] += b[i] }
        playSamples(out)
    }

    func playCashOut() {
        let notes = [523.25, 659.25, 783.99, 1046.5]
        let total = Int(sampleRate * 0.34)
        var out = [Float](repeating: 0, count: total)
        for (idx, f) in notes.enumerated() {
            let start = Int(Double(idx) * 0.052 * sampleRate)
            let tone = synthTone(freqStart: f, freqEnd: f, duration: 0.15, volume: 0.22, wave: "triangle")
            for i in 0..<tone.count where start + i < total { out[start + i] += tone[i] }
        }
        playSamples(out)
    }

    func playStageClear() {
        let notes = [523.25, 659.25, 783.99, 1046.5, 1318.5]
        let total = Int(sampleRate * 0.50)
        var out = [Float](repeating: 0, count: total)
        for (idx, f) in notes.enumerated() {
            let start = Int(Double(idx) * 0.068 * sampleRate)
            let tone = synthTone(freqStart: f, freqEnd: f * 1.02, duration: 0.20, volume: 0.22, wave: "triangle")
            for i in 0..<tone.count where start + i < total { out[start + i] += tone[i] }
        }
        playSamples(out)
    }

    func playBust() {
        playSamples(synthTone(freqStart: 250, freqEnd: 115, duration: 0.26, volume: 0.25, wave: "triangle"))
    }

    func playPickCharm() {
        let notes = [659.25, 987.77]
        let total = Int(sampleRate * 0.20)
        var out = [Float](repeating: 0, count: total)
        for (idx, f) in notes.enumerated() {
            let start = Int(Double(idx) * 0.05 * sampleRate)
            let tone = synthTone(freqStart: f, freqEnd: f * 1.04, duration: 0.12, volume: 0.22, wave: "triangle")
            for i in 0..<tone.count where start + i < total { out[start + i] += tone[i] }
        }
        playSamples(out)
    }

    func playSlotTick() {
        playSamples(synthTone(freqStart: 640, freqEnd: 520, duration: 0.025, volume: 0.13, wave: "triangle"))
    }

    func playSlotStop(index: Int) {
        let f = [320.0, 380.0, 460.0][min(index, 2)]
        playSamples(synthTone(freqStart: f, freqEnd: f * 0.65, duration: 0.065, volume: 0.26, wave: "triangle"))
    }

    func playPegBounce(intensity: Double = 1.0) {
        let f = Double.random(in: 540...860)
        playSamples(synthTone(freqStart: f, freqEnd: f * 0.72, duration: 0.035, volume: 0.15 * min(1.0, intensity), wave: "sine"))
    }

    func playCrashBoom() {
        let total = Int(sampleRate * 0.36)
        var out = [Float](repeating: 0, count: total)
        let bass = synthTone(freqStart: 180, freqEnd: 46, duration: 0.34, volume: 0.35, wave: "triangle")
        let noise = synthCardFlick(duration: 0.26, volume: 0.55)
        for i in 0..<min(total, bass.count) { out[i] += bass[i] }
        for i in 0..<min(total, noise.count) { out[i] += noise[i] }
        playSamples(out)
    }

    func playUnlockFanfare() {
        let notes = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98]
        let total = Int(sampleRate * 0.58)
        var out = [Float](repeating: 0, count: total)
        for (idx, f) in notes.enumerated() {
            let start = Int(Double(idx) * 0.062 * sampleRate)
            let tone = synthTone(freqStart: f, freqEnd: f * 1.02, duration: 0.22, volume: 0.24, wave: "triangle")
            for i in 0..<tone.count where start + i < total { out[start + i] += tone[i] }
        }
        playSamples(out)
    }

    func playPumpInflate(level: Int) {
        let base = 220.0 * pow(1.13, Double(min(level, 12)))
        playSamples(synthTone(freqStart: base, freqEnd: base * 1.32, duration: 0.095, volume: 0.24, wave: "sine"))
    }

    func playBalloonPop() {
        let total = Int(sampleRate * 0.16)
        var out = [Float](repeating: 0, count: total)
        let snap = synthCardFlick(duration: 0.11, volume: 0.90)
        let thump = synthTone(freqStart: 280, freqEnd: 52, duration: 0.14, volume: 0.34, wave: "triangle")
        for i in 0..<min(total, snap.count) { out[i] += snap[i] }
        for i in 0..<min(total, thump.count) { out[i] += thump[i] }
        playSamples(out)
    }
}
