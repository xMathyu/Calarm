//
//  ExerciseGlyph.swift
//  Calarm
//

import SwiftUI

/// SF Symbols no tiene figuras de flexión ni de sentadilla: se dibujan aquí, en
/// una cuadrícula de 24 × 24 con trazos redondeados, como sus figuras. Toman el
/// color de `foregroundStyle` y ocupan el cuadrado que se les dé. Android dibuja
/// las mismas (`ExerciseIcons`).
struct ExerciseGlyph: View {
    enum Pose {
        /// Arriba, con los brazos estirados, sobre el suelo.
        case pushup
        /// Abajo, con los muslos horizontales y los brazos al frente.
        case squat
    }

    let pose: Pose

    var body: some View {
        let figure = Self.figure(for: pose)
        Canvas { context, size in
            let scale = min(size.width, size.height) / 24
            context.translateBy(x: (size.width - 24 * scale) / 2, y: (size.height - 24 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            let stroke = StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
            for line in figure.lines {
                var path = Path()
                path.addLines(line)
                context.stroke(path, with: .foreground, style: stroke)
            }
            if let floor = figure.floor {
                var path = Path()
                path.addLines([CGPoint(x: 1.5, y: floor), CGPoint(x: 22.5, y: floor)])
                context.stroke(path, with: .foreground, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            }
            let r: CGFloat = 2.3
            let head = CGRect(x: figure.head.x - r, y: figure.head.y - r, width: 2 * r, height: 2 * r)
            context.fill(Path(ellipseIn: head), with: .foreground)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private static func figure(for pose: Pose) -> (lines: [[CGPoint]], head: CGPoint, floor: CGFloat?) {
        switch pose {
        case .pushup:
            return (
                lines: [
                    [CGPoint(x: 2.6, y: 18), CGPoint(x: 16.6, y: 10)],    // pies → hombros
                    [CGPoint(x: 16.6, y: 10), CGPoint(x: 17, y: 18.2)],   // brazo
                ],
                head: CGPoint(x: 19.6, y: 7.9),
                floor: 21.2
            )
        case .squat:
            return (
                lines: [
                    // Hombros → cadera → rodilla → tobillo → punta del pie.
                    [
                        CGPoint(x: 10.2, y: 8.4), CGPoint(x: 7.4, y: 14.2), CGPoint(x: 14.2, y: 14.2),
                        CGPoint(x: 13.6, y: 20.4), CGPoint(x: 16.4, y: 20.4),
                    ],
                    [CGPoint(x: 10.6, y: 9.4), CGPoint(x: 18.8, y: 9.4)],  // brazos
                ],
                head: CGPoint(x: 11.2, y: 4.5),
                floor: nil
            )
        }
    }
}

/// El ícono de un tipo de reto en las listas: su SF Symbol o, para las
/// flexiones y las sentadillas, su figura.
struct ChallengeKindIcon: View {
    let kind: WakeChallenge.Kind?

    /// Lo que mide un símbolo con la fuente `.title3`; crece con el tamaño del texto.
    @ScaledMetric(relativeTo: .title3) private var glyphSize: CGFloat = 24

    var body: some View {
        switch kind {
        case .pushups:
            ExerciseGlyph(pose: .pushup).frame(width: glyphSize, height: glyphSize)
        case .squats:
            ExerciseGlyph(pose: .squat).frame(width: glyphSize, height: glyphSize)
        default:
            Image(systemName: kind?.systemImage ?? "bell.slash")
        }
    }
}

extension View {
    /// Un saltito cada vez que cambia `value`, como `.symbolEffect(.bounce)` en
    /// los SF Symbols (que no vale para `ExerciseGlyph`).
    func glyphBounce(on value: some Equatable) -> some View {
        phaseAnimator([CGFloat(1), 1.18], trigger: value) { content, scale in
            content.scaleEffect(scale)
        } animation: { _ in
            .snappy(duration: 0.18)
        }
    }
}
