import SwiftUI

/// L'animal, dessiné avec des formes simples. Toutes les mesures sont des parts de `size`.
struct PetView: View {
    var look: PetLook
    var mood: PetMood
    var size: CGFloat

    private let ink = Color(red: 0.24, green: 0.10, blue: 0.20)
    private var skin: Color { look.skinColor }
    private var accent: Color { look.accentColor }

    private var tilt: Double {
        switch mood {
        case .playing: return -12
        case .bored: return 6
        default: return 0
        }
    }

    var body: some View {
        ZStack {
            back
            head
            cheek(-1)
            cheek(1)
            if look.species == .chat { whiskers(-1); whiskers(1) }
            eye(-1)
            eye(1)
            mouth
            accessory
            extra
        }
        .offset(y: wearsOnTop ? size * 0.07 : 0)
        .frame(width: size, height: size * 0.86)
        .rotationEffect(.degrees(tilt))
        .accessibilityElement()
        .accessibilityLabel(look.species.title + ". " + mood.text)
    }

    private var wearsOnTop: Bool { look.accessory == .chapeau || look.accessory == .couronne }

    // MARK: Corps

    @ViewBuilder
    private var back: some View {
        switch look.species {
        case .axolotl:
            gills(-1)
            gills(1)
        case .chat:
            ear(-1)
            ear(1)
        case .dragon:
            wing(-1)
            wing(1)
            horn(-1)
            horn(1)
        case .fantome:
            EmptyView()
        }
    }

    @ViewBuilder
    private var head: some View {
        if look.species == .fantome {
            GhostShape().fill(skin).frame(width: size * 0.64, height: size * 0.70).offset(y: size * 0.06)
        } else {
            Ellipse().fill(skin).frame(width: size * 0.72, height: size * 0.56)
        }
    }

    private func gills(_ side: CGFloat) -> some View {
        ForEach(0..<3, id: \.self) { i in
            Capsule()
                .fill(accent)
                .frame(width: size * 0.30, height: size * 0.10)
                .rotationEffect(.degrees(Double(side) * Double(i - 1) * 28))
                .offset(x: side * size * (i == 1 ? 0.35 : 0.31), y: CGFloat(i - 1) * size * 0.17)
        }
    }

    private func ear(_ side: CGFloat) -> some View {
        ZStack {
            Triangle().fill(skin).frame(width: size * 0.26, height: size * 0.28)
            Triangle().fill(accent).frame(width: size * 0.13, height: size * 0.15).offset(y: size * 0.03)
        }
        .rotationEffect(.degrees(Double(side) * 20))
        .offset(x: side * size * 0.23, y: -size * 0.24)
    }

    private func horn(_ side: CGFloat) -> some View {
        Triangle()
            .fill(Color(red: 1.0, green: 0.90, blue: 0.66))
            .frame(width: size * 0.12, height: size * 0.22)
            .rotationEffect(.degrees(Double(side) * 18))
            .offset(x: side * size * 0.19, y: -size * 0.28)
    }

    private func wing(_ side: CGFloat) -> some View {
        Triangle()
            .fill(accent)
            .frame(width: size * 0.34, height: size * 0.28)
            .rotationEffect(.degrees(Double(side) * 62))
            .offset(x: side * size * 0.36, y: -size * 0.02)
    }

    private func whiskers(_ side: CGFloat) -> some View {
        ForEach(0..<2, id: \.self) { i in
            Capsule()
                .fill(ink.opacity(0.6))
                .frame(width: size * 0.17, height: max(1, size * 0.014))
                .rotationEffect(.degrees(Double(side) * (i == 0 ? -8 : 8)))
                .offset(x: side * size * 0.38, y: size * (i == 0 ? 0.06 : 0.12))
        }
    }

    // MARK: Visage

    private func cheek(_ side: CGFloat) -> some View {
        Ellipse()
            .fill(accent.opacity(0.45))
            .frame(width: size * 0.11, height: size * 0.07)
            .offset(x: side * size * 0.23, y: size * 0.07)
    }

    private func eye(_ side: CGFloat) -> some View {
        Group {
            switch mood {
            case .asleep:
                Curve(bend: 1).stroke(ink, style: line).frame(width: size * 0.11, height: size * 0.05)
            case .playing, .eating:
                Curve(bend: -1).stroke(ink, style: line).frame(width: size * 0.11, height: size * 0.06)
            default:
                Circle().fill(ink).frame(width: size * 0.10, height: size * 0.10)
            }
        }
        .offset(x: side * size * 0.17, y: -size * 0.05)
    }

    private var mouth: some View {
        Group {
            switch mood {
            case .eating:
                Ellipse().fill(ink).frame(width: size * 0.12, height: size * 0.10)
            case .hungry, .bored:
                Curve(bend: -1).stroke(ink, style: line).frame(width: size * 0.13, height: size * 0.04)
            case .asleep:
                Capsule().fill(ink).frame(width: size * 0.07, height: size * 0.03)
            default:
                Curve(bend: 1).stroke(ink, style: line).frame(width: size * 0.18, height: size * 0.06)
            }
        }
        .offset(y: size * 0.10)
    }

    // MARK: Accessoires

    @ViewBuilder
    private var accessory: some View {
        switch look.accessory {
        case .aucun:
            EmptyView()
        case .chapeau:
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: size * 0.03).fill(ink)
                    Rectangle().fill(accent).frame(height: size * 0.05)
                }
                .frame(width: size * 0.26, height: size * 0.20)
                Capsule().fill(ink).frame(width: size * 0.44, height: size * 0.06)
            }
            .offset(y: -size * 0.34)
        case .couronne:
            CrownShape()
                .fill(Color(red: 1.0, green: 0.78, blue: 0.20))
                .frame(width: size * 0.34, height: size * 0.19)
                .offset(y: -size * 0.33)
        case .lunettes:
            ZStack {
                lens(-1)
                lens(1)
                Capsule().fill(ink).frame(width: size * 0.10, height: max(1.2, size * 0.03))
            }
            .offset(y: -size * 0.05)
        case .echarpe:
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.03)
                    .fill(Color(red: 0.80, green: 0.16, blue: 0.20))
                    .frame(width: size * 0.12, height: size * 0.20)
                    .offset(x: size * 0.15, y: size * 0.09)
                Capsule()
                    .fill(Color(red: 0.90, green: 0.22, blue: 0.25))
                    .frame(width: size * 0.54, height: size * 0.12)
            }
            .offset(y: size * 0.25)
        }
    }

    private func lens(_ side: CGFloat) -> some View {
        Circle()
            .stroke(ink, lineWidth: max(1.2, size * 0.03))
            .background(Circle().fill(.white.opacity(0.35)))
            .frame(width: size * 0.22, height: size * 0.22)
            .offset(x: side * size * 0.17)
    }

    @ViewBuilder
    private var extra: some View {
        // Trop petit pour être lisible dans l'île repliée.
        if size > 40 {
            switch mood {
            case .eating:
                Text(look.species == .dragon ? "🌶️" : look.species == .chat ? "🐟" : look.species == .fantome ? "🍬" : "🦐")
                    .font(.system(size: size * 0.18)).offset(x: size * 0.17, y: size * 0.2)
            case .asleep:
                Text("z").font(.system(size: size * 0.2, weight: .bold, design: .rounded))
                    .foregroundStyle(accent).offset(x: size * 0.40, y: -size * 0.32)
            default:
                EmptyView()
            }
        }
    }

    private var line: StrokeStyle {
        StrokeStyle(lineWidth: max(1.2, size * 0.028), lineCap: .round)
    }
}

/// Un trait courbé : vers le bas si `bend` vaut 1, vers le haut si -1.
struct Curve: Shape {
    var bend: CGFloat

    func path(in rect: CGRect) -> Path {
        let edge = bend > 0 ? rect.minY : rect.maxY
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: edge))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: edge),
            control: CGPoint(x: rect.midX, y: edge + bend * rect.height * 2)
        )
        return path
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct CrownShape: Shape {
    func path(in rect: CGRect) -> Path {
        let points: [(CGFloat, CGFloat)] = [(0, 0.15), (0.27, 0.6), (0.5, 0), (0.73, 0.6), (1, 0.15), (0.92, 1), (0.08, 1)]
        var path = Path()
        path.addLines(points.map { CGPoint(x: rect.minX + $0.0 * rect.width, y: rect.minY + $0.1 * rect.height) })
        path.closeSubpath()
        return path
    }
}

/// Un dôme, avec trois vagues en bas.
struct GhostShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2, wave = rect.width / 3, foot = rect.maxY - rect.height * 0.08
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: foot))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(center: CGPoint(x: rect.midX, y: rect.minY + radius), radius: radius,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: foot))
        for i in 0..<3 {
            let start = rect.maxX - CGFloat(i) * wave
            path.addQuadCurve(to: CGPoint(x: start - wave, y: foot),
                              control: CGPoint(x: start - wave / 2, y: foot + (i == 1 ? -1 : 1) * rect.height * 0.16))
        }
        path.closeSubpath()
        return path
    }
}
