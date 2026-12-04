import AVFoundation

/// Small synthesizer for the buddy's sounds. Every sound is generated in code
/// (no audio files), then cached.
final class SoundEngine {
    enum Cue: CaseIterable {
        case mew, ding, chime, bonk, whoosh, pop, clicks, hammer, pencil, boop, purr, sip, lullaby, pipPip, bloop, page
    }

    enum Mode: String, CaseIterable, Identifiable {
        case off, keyMoments, everything
        var id: String { rawValue }
        var title: String {
            switch self {
            case .off: "Off"
            case .keyMoments: "Key Moments"
            case .everything: "Every Action"
            }
        }
    }

    enum Level: String, CaseIterable, Identifiable {
        case quiet, normal, loud
        var id: String { rawValue }
        var title: String { rawValue.capitalized }
        var volume: Float {
            switch self {
            case .quiet: 0.3
            case .normal: 0.6
            case .loud: 1.0
            }
        }
    }

    private let sampleRate = 44_100.0
    private let engine = AVAudioEngine()
    private let format: AVAudioFormat
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var cache: [Cue: AVAudioPCMBuffer] = [:]

    var volume: Float = 0.6 {
        didSet { engine.mainMixerNode.outputVolume = volume }
    }

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        for _ in 0..<5 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        engine.mainMixerNode.outputVolume = volume
    }

    /// Plays a cue, optionally after a short delay.
    func play(_ cue: Cue, after delay: Double = 0) {
        guard delay <= 0 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { self.play(cue) }
            return
        }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        let buffer = cache[cue] ?? make(cue)
        cache[cue] = buffer
        let p = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        p.stop()
        p.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        p.play()
    }

    /// Developer helper: writes every cue as a .caf file.
    func export(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for cue in Cue.allCases {
            let buf = make(cue)
            if let file = try? AVAudioFile(forWriting: folder.appendingPathComponent("\(cue).caf"), settings: format.settings) {
                try? file.write(from: buf)
            }
        }
    }

    // MARK: - Synthesis

    private func render(_ duration: Double, _ sample: (Double) -> Double) -> AVAudioPCMBuffer {
        let frames = AVAudioFrameCount(duration * sampleRate)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buf.frameLength = frames
        let out = buf.floatChannelData![0]
        let fade = Int(0.01 * sampleRate)
        for i in 0..<Int(frames) {
            var v = sample(Double(i) / sampleRate)
            if i > Int(frames) - fade { v *= Double(Int(frames) - i) / Double(fade) } // no click at the end
            out[i] = Float(max(-1, min(1, v)))
        }
        return buf
    }

    /// A soft bell note starting at `start` seconds.
    private func bell(_ t: Double, _ f: Double, at start: Double, decay: Double = 5, gain: Double = 0.3) -> Double {
        let x = t - start
        guard x >= 0 else { return 0 }
        let env = min(1, x / 0.004) * exp(-x * decay)
        return gain * env * (sin(2 * .pi * f * x) + 0.35 * sin(2 * .pi * 2 * f * x) + 0.1 * sin(2 * .pi * 3.01 * f * x))
    }

    private func noise() -> Double { Double.random(in: -1...1) }

    private func make(_ cue: Cue) -> AVAudioPCMBuffer {
        switch cue {
        case .ding:
            return render(0.8) { t in self.bell(t, 988, at: 0, decay: 6, gain: 0.25) + self.bell(t, 1319, at: 0.09, decay: 5, gain: 0.25) }

        case .chime: // happy arpeggio C-E-G-C + sparkle
            let notes: [(Double, Double)] = [(523.3, 0), (659.3, 0.09), (784.0, 0.18), (1046.5, 0.27), (2093, 0.42)]
            return render(1.4) { t in
                notes.reduce(0) { $0 + self.bell(t, $1.0, at: $1.1, decay: 4, gain: $1.0 > 2000 ? 0.08 : 0.2) }
            }

        case .lullaby:
            return render(1.6) { t in
                self.bell(t, 784, at: 0, decay: 3, gain: 0.16) + self.bell(t, 659.3, at: 0.32, decay: 3, gain: 0.16)
                    + self.bell(t, 523.3, at: 0.64, decay: 2.5, gain: 0.18)
            }

        case .pipPip:
            return render(0.35) { t in self.bell(t, 1568, at: 0, decay: 18, gain: 0.18) + self.bell(t, 2093, at: 0.1, decay: 18, gain: 0.18) }

        case .bonk: // cartoon "bwomp" falling down
            var phase = 0.0
            return render(0.5) { t in
                let f = 360 * exp(-t * 4) + 80
                phase += 2 * .pi * f / self.sampleRate
                let tri = 2 / Double.pi * asin(sin(phase))
                let thump = t < 0.03 ? self.noise() * (1 - t / 0.03) * 0.3 : 0
                return 0.4 * tri * exp(-t * 6) + thump
            }

        case .pop:
            var phase = 0.0
            return render(0.12) { t in
                phase += 2 * .pi * (500 + 6000 * t) / self.sampleRate
                return 0.35 * sin(phase) * exp(-t * 35)
            }

        case .bloop:
            var phase = 0.0
            return render(0.2) { t in
                phase += 2 * .pi * (300 + 1500 * t) / self.sampleRate
                return 0.3 * sin(phase) * min(1, t / 0.01) * exp(-t * 14)
            }

        case .boop: // "boop-boop?" rising
            return render(0.5) { t in
                let first = t < 0.2 ? sin(2 * .pi * 660 * t) * sin(.pi * t / 0.2) : 0
                let x = t - 0.22
                let second = (x > 0 && x < 0.24) ? sin(2 * .pi * (880 + 200 * x) * x) * sin(.pi * x / 0.24) : 0
                return 0.28 * (first + second)
            }

        case .clicks: // soft keyboard taps
            let hits = [0.0, 0.08, 0.17, 0.24, 0.33]
            var last = 0.0
            return render(0.42) { t in
                var v = 0.0
                for h in hits where t >= h { v += self.noise() * exp(-(t - h) * 450) }
                let hp = v - last // crude high-pass for a crisp click
                last = v
                return 0.22 * hp
            }

        case .hammer: // two "tok"s
            return render(0.45) { t in
                [0.0, 0.22].reduce(0) { acc, h in
                    let x = t - h
                    guard x >= 0 else { return acc }
                    return acc + 0.3 * sin(2 * .pi * 920 * x) * exp(-x * 40) + 0.12 * self.noise() * exp(-x * 120)
                }
            }

        case .pencil: // two quick scratches
            var lp = 0.0
            return render(0.4) { t in
                let stroke = (t < 0.14 ? sin(.pi * t / 0.14) : 0) + ((t > 0.2 && t < 0.34) ? sin(.pi * (t - 0.2) / 0.14) : 0)
                lp += 0.35 * (self.noise() - lp)
                return 0.18 * (self.noise() - lp) * stroke
            }

        case .page: // soft paper swish
            var lp = 0.0
            return render(0.25) { t in
                lp += 0.12 * (self.noise() - lp)
                return 0.5 * lp * sin(.pi * t / 0.25)
            }

        case .whoosh: // rising air (paper plane)
            var lp = 0.0
            return render(0.5) { t in
                let cutoff = 0.02 + 0.25 * (t / 0.5)
                lp += cutoff * (self.noise() - lp)
                return 0.55 * lp * sin(.pi * t / 0.5)
            }

        case .sip: // little slurp
            var lp = 0.0
            return render(0.35) { t in
                let cutoff = 0.05 + 0.2 * (t / 0.35)
                lp += cutoff * (self.noise() - lp)
                let wobble = 0.6 + 0.4 * sin(2 * .pi * 18 * t)
                return 0.45 * lp * wobble * sin(.pi * t / 0.35)
            }

        case .purr: // low rumble with a ~24 Hz flutter
            var lp = 0.0
            return render(1.6) { t in
                lp += 0.03 * (self.noise() - lp)
                let flutter = pow(0.5 + 0.5 * sin(2 * .pi * 24 * t), 2)
                let fade = min(1, t / 0.3) * min(1, (1.6 - t) / 0.4)
                let tone = 0.15 * sin(2 * .pi * 48 * t)
                return 2.4 * (lp + tone * 0.2) * flutter * fade
            }

        case .mew: // synthetic kitten "mew": rising-then-falling pitch, vowel moving ee -> ow
            var phase = 0.0
            let dur = 0.5
            return render(dur) { t in
                let f0 = (t < 0.12 ? 560 + 300 * (t / 0.12) : 860 - 360 * ((t - 0.12) / (dur - 0.12)))
                    * (1 + 0.02 * sin(2 * .pi * 7 * t))
                phase += 2 * .pi * f0 / self.sampleRate
                let formant = 1700 - 900 * (t / dur)
                var v = 0.0, norm = 0.0
                for k in 1...8 {
                    let a = exp(-pow((Double(k) * f0 - formant) / 650, 2)) + 0.12 / Double(k)
                    v += a * sin(Double(k) * phase)
                    norm += a
                }
                let env = min(1, t / 0.05) * min(1, (dur - t) / 0.15)
                return 0.26 * env * (v / norm) + 0.01 * self.noise() * env
            }
        }
    }
}

// MARK: - Which sounds go with which activity

extension SoundEngine {
    /// Sounds for entering an activity.
    func playEntering(_ a: Activity) {
        switch a {
        case .listening: play(.ding); play(.mew, after: 0.25)
        case .thinking: play(.pop)
        case .reading: play(.page)
        case .researching: play(.page); play(.pop, after: 0.15)
        case .coding, .working: play(.clicks)
        case .running, .testing: play(.bloop)
        case .building: play(.hammer)
        case .planning: play(.pencil)
        case .delegating: play(.whoosh)
        case .asking: play(.boop); play(.mew, after: 0.45)
        case .explaining: play(.pop)
        case .done: play(.chime); play(.mew, after: 0.55)
        case .oops: play(.bonk)
        case .idle: play(.purr)
        case .sleeping: play(.lullaby)
        }
    }

    /// Activities that make a sound in "Key Moments" mode.
    static func isKeyMoment(_ a: Activity) -> Bool {
        switch a {
        case .listening, .asking, .done, .oops, .idle, .sleeping, .delegating: true
        default: false
        }
    }
}
