import AVFoundation
import CoreHaptics
import SwiftUI

/// What the hand and the ear get, on the same frame as the picture. Every sound is made here, in code.
/// An actor, because both engines wait for system services and no tap may wait with them.
actor Feel {
    nonisolated enum Event: CaseIterable {
        case detent, roll, press, land, key, slab, slide, dock, over, sand, type
    }

    static let shared = Feel()

    /// `-sound NO` or the setting of the same name turns every sound off. Haptics follow the system switch.
    private var soundIsOn: Bool { UserDefaults.standard.object(forKey: "sound") as? Bool ?? true }

    private var audio: AVAudioEngine?
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Event: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var haptics: CHHapticEngine?
    private static let isFelt = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    /// Wakes both engines, so the first set answers as fast as the twentieth.
    nonisolated func prepare() {
        Task(priority: .userInitiated) { await wake() }
    }

    nonisolated func play(_ event: Event, strength: Double = 1) {
        Task(priority: .userInitiated) { await perform(event, strength: Float(strength)) }
    }

    private func wake() {
        if soundIsOn { startAudio() }
        startHaptics()
    }

    private func startHaptics() {
        guard Self.isFelt, haptics == nil else { return }
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = true
            engine.resetHandler = { [weak self] in Task { await self?.forgetHaptics() } }
            try engine.start()
            haptics = engine
        } catch {
            haptics = nil
        }
    }

    private func forgetHaptics() { haptics = nil }

    private func perform(_ event: Event, strength: Float) {
        // The hand first. It notices a late tap sooner than the ear notices a late click.
        playHaptic(event, strength: strength)
        playSound(event, volume: strength)
    }

    // MARK: sound

    private func startAudio() {
        let engine = audio ?? makeAudio()
        guard let engine, !engine.isRunning else { return }
        do {
            // Ambient mixes with the owner's music and keeps quiet when the switch says so.
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            try engine.start()
        } catch {
            // Without sound the app still works, and the next event tries again.
            engine.stop()
        }
    }

    private func makeAudio() -> AVAudioEngine? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else { return nil }
        for event in Event.allCases { buffers[event] = Self.render(event, format: format) }
        let engine = AVAudioEngine()
        // It lets go of the speaker between sets.
        engine.isAutoShutdownEnabled = true
        for _ in 0..<8 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        audio = engine
        return engine
    }

    private func playSound(_ event: Event, volume: Float) {
        guard soundIsOn else { return }
        startAudio()
        guard audio?.isRunning == true, let buffer = buffers[event] else { return }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    private static func render(_ event: Event, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let voice = voice(event)
        let count = Int(voice.seconds * format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        var random = SeededRandom(state: 11)
        var low = 0.0
        for index in 0..<count {
            let t = Double(index) / format.sampleRate
            var value = 0.0
            for part in voice.partials { value += part.gain * sin(2 * .pi * part.hertz * t) * exp(-t / part.decay) }
            let noise = random.unit() * 2 - 1
            low += (noise - low) * voice.grit
            value += low * voice.noise * exp(-t / voice.noiseDecay)
            // Half a millisecond in and five out, so nothing clicks that should not.
            let ends = min(t / 0.0005, 1) * min((voice.seconds - t) / 0.005, 1)
            samples[index] = Float(tanh(value * ends) * 0.8)
        }
        return buffer
    }

    private struct Voice {
        var seconds: Double
        var partials: [(hertz: Double, gain: Double, decay: Double)] = []
        var noise = 0.0
        var noiseDecay = 0.004
        /// How bright the noise is, 0 to 1.
        var grit = 0.6
    }

    private static func voice(_ event: Event) -> Voice {
        switch event {
        case .detent: Voice(seconds: 0.03, partials: [(2350, 0.30, 0.004), (5200, 0.12, 0.002)], noise: 0.5, noiseDecay: 0.0014, grit: 0.8)
        case .roll: Voice(seconds: 0.03, partials: [(1150, 0.22, 0.005)], noise: 0.4, noiseDecay: 0.002, grit: 0.35)
        case .press: Voice(seconds: 0.14, partials: [(74, 0.9, 0.035), (148, 0.3, 0.018)], noise: 0.35, noiseDecay: 0.003, grit: 0.3)
        case .land: Voice(seconds: 0.42, partials: [(58, 1.0, 0.060), (411, 0.16, 0.090), (1073, 0.09, 0.055), (1732, 0.05, 0.035)], noise: 0.6, noiseDecay: 0.012, grit: 0.25)
        case .key: Voice(seconds: 0.06, partials: [(310, 0.35, 0.010)], noise: 0.35, noiseDecay: 0.003, grit: 0.45)
        case .slab: Voice(seconds: 0.30, partials: [(196, 0.35, 0.040), (623, 0.20, 0.070), (1490, 0.10, 0.045)], noise: 0.45, noiseDecay: 0.006, grit: 0.4)
        case .slide: Voice(seconds: 0.22, partials: [(120, 0.12, 0.080)], noise: 0.35, noiseDecay: 0.070, grit: 0.12)
        case .dock: Voice(seconds: 0.20, partials: [(92, 0.7, 0.030), (740, 0.14, 0.030)], noise: 0.4, noiseDecay: 0.005, grit: 0.4)
        case .over: Voice(seconds: 0.90, partials: [(220, 0.40, 0.220), (554, 0.22, 0.180), (1318, 0.08, 0.090)], noise: 0.3, noiseDecay: 0.004, grit: 0.5)
        case .sand: Voice(seconds: 0.70, noise: 0.35, noiseDecay: 0.260, grit: 0.5)
        case .type: Voice(seconds: 0.05, partials: [(880, 0.20, 0.004), (2600, 0.12, 0.003)], noise: 0.55, noiseDecay: 0.003, grit: 0.7)
        }
    }

    // MARK: touch

    private func playHaptic(_ event: Event, strength: Float) {
        startHaptics()
        guard let haptics else { return }
        do {
            let player = try haptics.makePlayer(with: CHHapticPattern(events: Self.taps(event, strength: strength), parameters: []))
            try haptics.start()
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            self.haptics = nil
        }
    }

    private static func taps(_ event: Event, strength: Float) -> [CHHapticEvent] {
        func tap(_ intensity: Float, _ sharpness: Float, at time: Double = 0, for duration: Double = 0) -> CHHapticEvent {
            CHHapticEvent(eventType: duration > 0 ? .hapticContinuous : .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: min(intensity * strength, 1)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
            ], relativeTime: time, duration: duration)
        }
        return switch event {
        case .detent: [tap(0.55, 0.85)]
        case .roll, .type: [tap(0.35, 0.6)]
        case .press: [tap(0.7, 0.35)]
        case .land: [tap(1, 0.2), tap(0.45, 0.05, at: 0.01, for: 0.12)]
        case .key: [tap(0.5, 0.5)]
        case .slab: [tap(0.8, 0.45)]
        case .slide: [tap(0.2, 0.1, for: 0.15)]
        case .dock: [tap(0.85, 0.4)]
        case .over: [tap(1, 0.5), tap(0.8, 0.3, at: 0.16)]
        case .sand: [tap(0.25, 0.7, for: 0.4)]
        }
    }
}
