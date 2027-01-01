import AVFoundation
import SwiftUI

/// Sons fabriqués par l'appli, et vibrations. Le mode silencieux de l'iPhone coupe les sons.
@MainActor
enum Effects {
    private static var players: [AVAudioPlayer] = []
    private static var ready = false

    static var soundOn: Bool { UserDefaults.standard.object(forKey: "soundOn") as? Bool ?? true }

    static func good(combo: Int) {
        play([(440 * pow(2, Double(min(combo, 24)) / 12), 0.09)])
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func bad() {
        play([(150, 0.12), (105, 0.2)])
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    static func bonus() {
        play([(660, 0.07), (880, 0.07), (1175, 0.12)])
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func win() {
        play([(523, 0.1), (659, 0.1), (784, 0.1), (1047, 0.28)])
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func shake() { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }

    private static func play(_ notes: [(hertz: Double, seconds: Double)]) {
        guard soundOn else { return }
        if !ready {
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            ready = true
        }
        players.removeAll { !$0.isPlaying }
        guard players.count < 6, let player = try? AVAudioPlayer(data: wave(notes)) else { return }
        player.volume = 0.35
        player.play()
        players.append(player)
    }

    private static func wave(_ notes: [(hertz: Double, seconds: Double)]) -> Data {
        let rate = 22_050.0
        var samples: [Int16] = []
        for note in notes {
            let count = Int(note.seconds * rate)
            for i in 0..<count {
                let time = Double(i) / rate
                let fade = min(1, Double(i) / 60) * (1 - Double(i) / Double(count))
                let tone = sin(2 * .pi * note.hertz * time) + 0.3 * sin(4 * .pi * note.hertz * time)
                samples.append(Int16(tone / 1.3 * fade * 28_000))
            }
        }
        let bytes = samples.count * 2
        var data = Data()
        func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        data.append(Data("RIFF".utf8)); add(UInt32(36 + bytes)); data.append(Data("WAVEfmt ".utf8))
        add(UInt32(16)); add(UInt16(1)); add(UInt16(1)); add(UInt32(rate)); add(UInt32(rate * 2)); add(UInt16(2)); add(UInt16(16))
        data.append(Data("data".utf8)); add(UInt32(bytes))
        samples.forEach { add($0) }
        return data
    }
}

/// Une pluie de confettis de 3 secondes. Rien ne bouge si « Réduire les animations » est activé.
struct Confetti: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var start = Date()

    private struct Piece {
        let x = Double.random(in: 0...1), delay = Double.random(in: 0...0.6), speed = Double.random(in: 0.5...0.9)
        let spin = Double.random(in: -6...6), sway = Double.random(in: 0...6)
        let color = [Color.pink, .yellow, .mint, .purple, .orange, .cyan].randomElement() ?? .pink
    }
    @State private var pieces = (0..<70).map { _ in Piece() }

    var body: some View {
        if !still {
            TimelineView(.animation) { frame in
                Canvas { context, size in
                    let time = frame.date.timeIntervalSince(start)
                    guard time < 3 else { return }
                    for piece in pieces {
                        let age = time - piece.delay
                        guard age > 0 else { continue }
                        var copy = context
                        copy.opacity = max(0, min(1, 3 - time))
                        copy.translateBy(x: piece.x * size.width + sin(age * 3 + piece.sway) * 16, y: -20 + age * piece.speed * size.height * 0.75)
                        copy.rotate(by: .radians(age * piece.spin))
                        copy.fill(Path(CGRect(x: -5, y: -3, width: 10, height: 6)), with: .color(piece.color))
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// La caisse qui tremble avant de s'ouvrir, dans la couleur de ce qu'elle contient.
struct CrateShake: View {
    var color: Color
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(paused: still)) { frame in
            let time = frame.date.timeIntervalSince(start)
            ZStack {
                Circle().fill(RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 10, endRadius: 150))
                    .frame(width: 300, height: 300)
                    .scaleEffect(still ? 1 : 0.5 + min(1, time / 1.4) * 0.6)
                Text("🎁").font(.system(size: 120))
                    .rotationEffect(.degrees(still ? 0 : sin(time * 32) * 4 * (1 + time)))
            }
        }
        .accessibilityLabel("La caisse s'ouvre")
    }
}
