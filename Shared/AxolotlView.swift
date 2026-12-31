import SwiftUI

/// Un axolotl dessiné avec des formes simples. Tout dépend de `size`.
struct AxolotlView: View {
    var mood: PetMood
    var size: CGFloat

    private let skin = Color(red: 1.0, green: 0.71, blue: 0.79)
    private let gill = Color(red: 0.93, green: 0.33, blue: 0.49)
    private let ink = Color(red: 0.24, green: 0.10, blue: 0.20)

    private var tilt: Double {
        switch mood {
        case .playing: return -12
        case .bored: return 6
        default: return 0
        }
    }

    var body: some View {
        ZStack {
            gills(side: -1)
            gills(side: 1)
            Ellipse()
                .fill(skin)
                .frame(width: size * 0.72, height: size * 0.56)
            cheek(-1)
            cheek(1)
            eye(-1)
            eye(1)
            mouth
            extra
        }
        .frame(width: size, height: size * 0.8)
        .rotationEffect(.degrees(tilt))
        .accessibilityElement()
        .accessibilityLabel("Axolotl. " + mood.text)
    }

    private func gills(side: CGFloat) -> some View {
        ForEach(0..<3, id: \.self) { i in
            Capsule()
                .fill(gill)
                .frame(width: size * 0.30, height: size * 0.10)
                .rotationEffect(.degrees(Double(side) * Double(i - 1) * 28))
                .offset(x: side * size * (i == 1 ? 0.35 : 0.31), y: CGFloat(i - 1) * size * 0.17)
        }
    }

    private func cheek(_ side: CGFloat) -> some View {
        Ellipse()
            .fill(gill.opacity(0.45))
            .frame(width: size * 0.11, height: size * 0.07)
            .offset(x: side * size * 0.24, y: size * 0.07)
    }

    @ViewBuilder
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

    @ViewBuilder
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

    @ViewBuilder
    private var extra: some View {
        // Trop petit pour être lisible dans l'île repliée.
        if size > 40 {
            switch mood {
            case .eating:
                Text("🦐").font(.system(size: size * 0.18)).offset(x: size * 0.16, y: size * 0.2)
            case .asleep:
                Text("z").font(.system(size: size * 0.2, weight: .bold, design: .rounded))
                    .foregroundStyle(gill).offset(x: size * 0.34, y: -size * 0.32)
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
