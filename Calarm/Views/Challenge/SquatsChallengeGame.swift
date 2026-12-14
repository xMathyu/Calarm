//
//  SquatsChallengeGame.swift
//  Calarm
//

import CoreMotion
import SwiftUI

/// Sentadillas con el teléfono en la mano, delante del pecho. El acelerómetro
/// nota cada bajada y subida (ver `SquatDetector`); caminar o sacudir el
/// teléfono no cuentan. Sin acelerómetro (el simulador) el reto pasa a ser
/// «Sacudir», que a su vez ofrece «Continuar».
struct SquatsChallengeGame: View {
    let difficulty: WakeChallenge.Difficulty
    let onSolved: () -> Void

    @State private var sensor = SquatMotionSensor()
    @State private var done = false

    private var required: Int {
        switch difficulty {
        case .easy: 10
        case .medium: 15
        case .hard: 25
        }
    }

    private var progress: Double {
        min(1, Double(sensor.squats) / Double(required))
    }

    var body: some View {
        if sensor.isAvailable {
            game
        } else {
            ShakeChallengeGame(difficulty: difficulty, onSolved: onSolved)
        }
    }

    // MARK: - Partes

    private var game: some View {
        VStack(spacing: DS.Spacing.lg) {
            Text("Sujeta el teléfono delante del pecho y haz sentadillas.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            ZStack {
                SquatsRing(progress: progress)
                VStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "figure.strengthtraining.functional")
                        .font(.system(size: 44, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                        .symbolEffect(.bounce, value: sensor.squats)
                    Text(appLocalized("\(sensor.squats) / \(required)"))
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(DS.Motion.snappy, value: sensor.squats)
                    Text("sentadillas")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 180, height: 180)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(appLocalized("\(sensor.squats) / \(required)")))

            Text("Baja hasta que los muslos queden paralelos al suelo y vuelve a subir.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .onAppear(perform: sensor.start)
        .onDisappear(perform: sensor.stop)
        .onChange(of: sensor.squats) { _, count in handle(count) }
    }

    // MARK: - Lógica

    private func handle(_ count: Int) {
        guard !done, count > 0 else { return }
        if count >= required {
            finish()
        } else {
            Haptics.soft()
        }
    }

    private func finish() {
        guard !done else { return }
        done = true
        sensor.stop()
        onSolved()
    }
}

/// Anillo de progreso alrededor del contador.
private struct SquatsRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.accentColor.opacity(0.15), lineWidth: 12)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(DS.Motion.smooth, value: progress)
        }
    }
}

/// Cuenta sentadillas con el acelerómetro a 50 Hz.
@MainActor @Observable
private final class SquatMotionSensor {
    private(set) var squats = 0

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var detector = SquatDetector()

    var isAvailable: Bool { manager.isAccelerometerAvailable }

    func start() {
        guard manager.isAccelerometerAvailable, !manager.isAccelerometerActive else { return }
        manager.accelerometerUpdateInterval = 1.0 / 50.0
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            let a = data.acceleration
            let magnitude = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()
            let time = data.timestamp
            // La cola es la principal, así que ya estamos en el hilo principal.
            MainActor.assumeIsolated {
                self?.process(magnitude: magnitude, at: time)
            }
        }
    }

    func stop() {
        manager.stopAccelerometerUpdates()
    }

    private func process(magnitude: Double, at time: TimeInterval) {
        if detector.process(magnitude: magnitude, at: time) {
            squats = detector.squats
        }
    }
}

/// Las mismas reglas que `SquatDetector` en Android, con sus pruebas.
///
/// Usa el módulo de la aceleración (en g), que no depende de cómo se sujete el
/// teléfono. Al empezar a bajar el módulo cae por debajo de 1 g; al frenar abajo
/// y empujar para subir pasa de 1 g un buen rato (el «fondo»); al llegar arriba
/// vuelve a caer. Se suaviza con una constante de tiempo de 0,15 s.
///
/// Una sentadilla cuenta al terminar el fondo si: antes hubo una bajada (menos
/// de 0,95 g), el fondo pasó de 1,06 g, estuvo por encima de 1,02 g al menos
/// 0,35 s (un paso o una sacudida duran mucho menos), ninguna lectura pasó de
/// 2,5 g y pasaron 0,9 s desde la anterior. El fondo termina al caer por debajo
/// de 0,95 g o tras 0,5 s quieto cerca de 1 g (una pausa abajo, o una subida
/// tan suave que no frena).
private struct SquatDetector {
    private enum State {
        /// Esperando una bajada: así coger el teléfono no cuenta.
        case unarmed
        /// Hubo una bajada: el próximo fondo puede contar.
        case armed
        /// Por encima de 1 g: frenando abajo y empujando para subir.
        case bottom
    }

    private(set) var squats = 0

    private var state = State.unarmed
    private var smoothed = 1.0
    private var lastTime: TimeInterval?
    private var rawMax = 0.0
    private var bottomStart: TimeInterval = 0
    private var lastAboveMid: TimeInterval = 0
    private var peak = 0.0
    private var quietSince: TimeInterval?
    private var lastSquat = -TimeInterval.infinity

    static let tau = 0.15
    static let high = 1.06
    static let mid = 1.02
    static let low = 0.95
    static let minBottom: TimeInterval = 0.35
    static let quiet: TimeInterval = 0.5
    static let minInterval: TimeInterval = 0.9
    static let maxRaw = 2.5

    /// Devuelve si contó una sentadilla.
    mutating func process(magnitude: Double, at time: TimeInterval) -> Bool {
        if let last = lastTime {
            let alpha = 1 - exp(-min(max(time - last, 0), 0.1) / Self.tau)
            smoothed += alpha * (magnitude - smoothed)
        } else {
            smoothed = magnitude
        }
        lastTime = time
        let s = smoothed

        switch state {
        case .unarmed:
            if s < Self.low {
                state = .armed
                rawMax = magnitude
            }
        case .armed:
            rawMax = max(rawMax, magnitude)
            if s > Self.mid {
                state = .bottom
                bottomStart = time
                lastAboveMid = time
                peak = s
                quietSince = nil
            }
        case .bottom:
            rawMax = max(rawMax, magnitude)
            peak = max(peak, s)
            if s >= Self.mid {
                lastAboveMid = time
                quietSince = nil
            } else if s < Self.low {
                return endBottom(at: time, byDip: true)
            } else if let since = quietSince {
                if time - since >= Self.quiet {
                    return endBottom(at: time, byDip: false)
                }
            } else {
                quietSince = time
            }
        }
        return false
    }

    private mutating func endBottom(at time: TimeInterval, byDip: Bool) -> Bool {
        let counts = peak >= Self.high
            && lastAboveMid - bottomStart >= Self.minBottom
            && rawMax <= Self.maxRaw
            && time - lastSquat >= Self.minInterval
        // Si terminó en una caída, esa caída ya es la bajada de la siguiente. Si
        // terminó quieto y contó, hay que esperar otra bajada: si no, la subida
        // tras una pausa abajo contaría como otra sentadilla.
        state = counts && !byDip ? .unarmed : .armed
        rawMax = 0
        guard counts else { return false }
        lastSquat = time
        squats += 1
        return true
    }
}
