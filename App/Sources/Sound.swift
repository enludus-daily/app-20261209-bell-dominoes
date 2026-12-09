import AVFoundation
import Foundation

/// 鐘の音色（真鍮は無料、ガラスと木は Pro）
enum Timbre: String, CaseIterable, Codable, Sendable, Identifiable {
    case brass, glass, wood
    var id: String { rawValue }
    var isPro: Bool { self != .brass }

    /// 倍音の (比, 大きさ, 減衰の速さ)
    var partials: [(ratio: Double, amp: Double, decay: Double)] {
        switch self {
        case .brass: [(0.5, 0.35, 1.2), (1.0, 1.0, 1.6), (1.19, 0.45, 2.4), (1.5, 0.30, 2.8), (2.0, 0.40, 3.4), (2.74, 0.18, 4.6)]
        case .glass: [(1.0, 1.0, 2.6), (2.32, 0.40, 4.0), (4.25, 0.20, 6.0), (6.63, 0.10, 8.0)]
        case .wood: [(1.0, 1.0, 6.0), (3.93, 0.35, 12.0), (9.2, 0.12, 20.0)]
        }
    }
}

/// 自前で合成した音（外のファイルなし）。消音スイッチに従い、ほかのアプリの音と混ぜる
@MainActor
final class SoundBank {
    static let shared = SoundBank()

    var enabled = true
    var timbre: Timbre = .brass

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var cache: [String: AVAudioPCMBuffer] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    private var started = false

    private init() {}

    private func startIfNeeded() -> Bool {
        if started { return true }
        guard let format else { return false }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            return false
        }
        for _ in 0..<8 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        engine.mainMixerNode.outputVolume = 0.8
        do {
            try engine.start()
        } catch {
            return false
        }
        started = true
        return true
    }

    private func play(_ buffer: AVAudioPCMBuffer, volume: Float) {
        guard enabled, startIfNeeded(), !players.isEmpty else { return }
        let node = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        node.stop()
        node.volume = volume
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        node.play()
    }

    private func buffer(key: String, seconds: Double, _ sample: (Double) -> Double) -> AVAudioPCMBuffer? {
        if let b = cache[key] { return b }
        guard let format else { return nil }
        let frames = AVAudioFrameCount(seconds * format.sampleRate)
        guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = b.floatChannelData?[0] else { return nil }
        b.frameLength = frames
        let rate = format.sampleRate
        for i in 0..<Int(frames) {
            data[i] = Float(sample(Double(i) / rate))
        }
        cache[key] = b
        return b
    }

    // MARK: - 音

    /// 鐘（音の高さは Melody で決める）
    func bell(_ frequency: Double) {
        let partials = timbre.partials
        let key = "bell-\(timbre.rawValue)-\(Int(frequency))"
        let b = buffer(key: key, seconds: timbre == .wood ? 0.8 : 1.8) { t in
            var v = 0.0
            for p in partials {
                v += p.amp * sin(2 * .pi * frequency * p.ratio * t) * exp(-p.decay * t)
            }
            let attack = min(1, t / 0.004)
            return v * attack * 0.22
        }
        if let b { play(b, volume: 0.8) }
    }

    /// ドミノが倒れる「カチ」
    func clack(heavy: Bool) {
        var seed: UInt64 = heavy ? 7 : 3
        let b = buffer(key: heavy ? "clack-h" : "clack", seconds: 0.08) { t in
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double(Int64(bitPattern: seed >> 11) % 1000) / 1000
            let tone = sin(2 * .pi * (heavy ? 420 : 1650) * t)
            return (noise * 0.5 + tone * 0.6) * exp(-t * (heavy ? 45 : 70)) * 0.5
        }
        if let b { play(b, volume: heavy ? 0.7 : 0.4) }
    }

    /// 花瓶が割れる
    func shatter() {
        var seed: UInt64 = 11
        let b = buffer(key: "shatter", seconds: 0.5) { t in
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double(Int64(bitPattern: seed >> 11) % 1000) / 1000
            let ping = sin(2 * .pi * 3100 * t) * exp(-t * 18) * 0.4
            let crackle = (sin(t * 160).magnitude > 0.7 ? 1.0 : 0.35)
            return (noise * crackle * 0.6 + ping) * exp(-t * 7) * 0.45
        }
        if let b { play(b, volume: 0.75) }
    }

    /// ばね
    func boing() {
        let b = buffer(key: "boing", seconds: 0.35) { t in
            let f = 220 + 380 * t
            return sin(2 * .pi * f * t + 2 * sin(2 * .pi * 18 * t)) * exp(-t * 9) * 0.3
        }
        if let b { play(b, volume: 0.6) }
    }

    /// 玉が転がる
    func roll() {
        var seed: UInt64 = 5
        let b = buffer(key: "roll", seconds: 0.4) { t in
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double(Int64(bitPattern: seed >> 11) % 1000) / 1000
            return noise * 0.18 * sin(.pi * t / 0.4) * (0.6 + 0.4 * sin(2 * .pi * 30 * t))
        }
        if let b { play(b, volume: 0.5) }
    }

    /// 駒を置く「コト」
    func place() {
        let b = buffer(key: "place", seconds: 0.06) { t in
            sin(2 * .pi * 880 * t) * exp(-t * 80) * 0.35
        }
        if let b { play(b, volume: 0.4) }
    }
}
