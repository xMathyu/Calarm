//
//  PushupsChallengeGame.swift
//  Calarm
//

import AVFoundation
import CoreMotion
import SwiftUI
import UIKit

/// Flexiones. Lo normal es con la cámara: el teléfono de pie en el suelo,
/// delante de la persona, y Vision cuenta cada flexión (ver `PushupCamera`). Sin
/// cámara (no hay, no hay permiso, no abre o la persona prefiere no usarla) se
/// cuenta con la pantalla: el teléfono en el suelo, boca arriba, y la cara
/// bajando hasta él (ver `PushupsSensorGame`). Las flexiones de un modo valen en
/// el otro.
///
/// El permiso se pide al elegir el reto y al probarlo, no con la alarma sonando:
/// entonces se cuenta con la pantalla y un botón deja pedirlo.
struct PushupsChallengeGame: View {
    let difficulty: WakeChallenge.Difficulty
    let isPractice: Bool
    let onSolved: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var camera = PushupCameraModel()
    @State private var sensor = PushupSensor()
    @State private var cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var withoutCamera = false
    @State private var reps = 0
    @State private var done = false

    private static let hasCamera = PoseCamera.isAvailable

    private var required: Int {
        switch difficulty {
        case .easy: 5
        case .medium: 10
        case .hard: 15
        }
    }

    private var usesCamera: Bool {
        Self.hasCamera && cameraStatus == .authorized && !camera.failed && !withoutCamera
    }

    var body: some View {
        Group {
            if usesCamera {
                PushupsCameraGame(model: camera, reps: reps, required: required) {
                    withoutCamera = true
                }
                .onAppear(perform: camera.start)
                .onDisappear(perform: camera.stop)
            } else if sensor.isAvailable {
                PushupsSensorGame(sensor: sensor, reps: reps, required: required) {
                    cameraOptions
                }
                .onAppear(perform: sensor.start)
                .onDisappear(perform: sensor.stop)
            } else {
                // Sin acelerómetro no se sabe si el teléfono está en el suelo:
                // «Sacudir», que a su vez ofrece «Continuar» si tampoco puede.
                ShakeChallengeGame(difficulty: difficulty, onSolved: onSolved)
            }
        }
        .onChange(of: camera.reps) { old, new in if new > old { counted() } }
        .onChange(of: sensor.reps) { old, new in if new > old { counted() } }
        .task {
            if isPractice, Self.hasCamera, cameraStatus == .notDetermined {
                await requestCamera()
            }
        }
        // Por si se dio el permiso en Ajustes y se vuelve.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { cameraStatus = AVCaptureDevice.authorizationStatus(for: .video) }
        }
    }

    /// Debajo del juego sin cámara: por qué no se usa y cómo volver a ella.
    @ViewBuilder
    private var cameraOptions: some View {
        if Self.hasCamera {
            if camera.failed {
                note("La cámara no está disponible ahora mismo.")
            } else if cameraStatus == .denied || cameraStatus == .restricted {
                note("Para contar con la cámara, permite el acceso a la cámara en Ajustes.")
                Button("Abrir Ajustes") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .frame(minHeight: 44)
            } else {
                Button("Contar con la cámara") {
                    if cameraStatus == .authorized {
                        withoutCamera = false
                    } else {
                        Task { await requestCamera() }
                    }
                }
                .frame(minHeight: 44)
            }
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
    }

    // MARK: - Lógica

    private func requestCamera() async {
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        cameraStatus = granted ? .authorized : .denied
        if granted { withoutCamera = false }
    }

    private func counted() {
        guard !done else { return }
        reps += 1
        if reps >= required {
            done = true
            camera.stop()
            sensor.stop()
            onSolved()
        } else {
            Haptics.soft()
        }
    }
}

// MARK: - Con la cámara

/// La vista previa con hombros, codos y muñecas encima, y en grande lo que toca
/// («Baja», «Sube») y la cuenta: el teléfono está a un metro, en el suelo.
private struct PushupsCameraGame: View {
    let model: PushupCameraModel
    let reps: Int
    let required: Int
    let onWithoutCamera: () -> Void

    @State private var lost = false

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            Text(caption)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(inPosition ? Color.secondary : Color.accentColor)
                .multilineTextAlignment(.center)
                .frame(minHeight: 40)
                .contentTransition(.opacity)
                .animation(DS.Motion.quick, value: caption)
                .accessibilityAddTraits(.updatesFrequently)

            ZStack {
                Color.black
                PoseCameraPreview(model: model)
                PoseOverlay(model: model)
                VStack {
                    if let cue {
                        Text(cue)
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(model.phase == .down ? Color.accentColor : Color.white)
                            .padding(.horizontal, DS.Spacing.xl)
                            .padding(.vertical, DS.Spacing.xs)
                            .background(.black.opacity(0.55), in: Capsule())
                            .transition(.opacity)
                    }
                    Spacer(minLength: 0)
                    BigCount(reps: reps, required: required)
                }
                .padding(.vertical, DS.Spacing.lg)
                .animation(DS.Motion.quick, value: cue)
            }
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(lost
                 ? "¿No te ve? Enciende la luz o cuenta sin la cámara."
                 : "La cámara solo cuenta: no se graba nada y nada sale del teléfono.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Contar sin la cámara", action: onWithoutCamera)
                .frame(minHeight: 44)
        }
        // Mucho rato sin ver a nadie: casi siempre es que está oscuro.
        .task(id: model.phase) {
            lost = false
            guard model.phase == .searching else { return }
            try? await Task.sleep(for: .seconds(10))
            if !Task.isCancelled { lost = true }
        }
    }

    private var inPosition: Bool {
        model.phase == .up || model.phase == .down
    }

    private var caption: String {
        switch model.phase {
        case .searching: appLocalized("Apoya el teléfono de pie en el suelo, a un metro, mirando hacia ti.")
        case .getReady: appLocalized("Ponte en posición de flexión, con los brazos estirados y los hombros y las manos a la vista.")
        case .up: appLocalized("Baja el pecho hacia el suelo.")
        case .down: appLocalized("¡Ahora sube!")
        }
    }

    private var cue: String? {
        switch model.phase {
        case .up: appLocalized("Baja")
        case .down: appLocalized("Sube")
        case .searching, .getReady: nil
        }
    }
}

/// La cuenta en grande, legible a un metro.
private struct BigCount: View {
    let reps: Int
    let required: Int

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: DS.Spacing.sm) {
            Text(appLocalized("\(reps) / \(required)"))
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text("flexiones")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, DS.Spacing.xl)
        .padding(.vertical, DS.Spacing.xs)
        .background(.black.opacity(0.55), in: Capsule())
        .animation(DS.Motion.snappy, value: reps)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Sin cámara

/// Flexiones con el teléfono en el suelo, boca arriba, bajo la cara. Cada bajada
/// se nota con el sensor de proximidad (la cara lo tapa y el sistema apaga la
/// pantalla) o con un toque de la nariz o la barbilla en la pantalla, y la
/// flexión cuenta al subir. Solo cuentan con el teléfono plano: en la mano no
/// vale. Las cifras son las de Android (`PushupCounter`, `FaceUpTracker`).
///
/// iOS no garantiza que el sensor de proximidad responda con el teléfono boca
/// arriba (hay quien dice que solo lo hace en vertical), así que los toques
/// valen siempre. Sin sensor (el iPad) solo hay toques.
private struct PushupsSensorGame<Options: View>: View {
    let sensor: PushupSensor
    let reps: Int
    let required: Int
    @ViewBuilder let options: () -> Options

    @GestureState private var pressing = false

    private var progress: Double {
        min(1, Double(reps) / Double(required))
    }

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            game
            options()
        }
    }

    private var game: some View {
        VStack(spacing: DS.Spacing.lg) {
            Text(caption)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(sensor.isFlat ? Color.secondary : Color.accentColor)
                .multilineTextAlignment(.center)
                .frame(minHeight: 40)
                .contentTransition(.opacity)
                .animation(DS.Motion.quick, value: caption)

            ZStack {
                PushupsRing(progress: progress)
                VStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "figure.core.training")
                        .font(.system(size: 44, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                        .symbolEffect(.bounce, value: reps)
                    Text(appLocalized("\(reps) / \(required)"))
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(DS.Motion.snappy, value: reps)
                    Text("flexiones")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 180, height: 180)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(appLocalized("\(reps) / \(required)")))

            Text(sensor.hasProximity
                 ? "Si no cuenta, toca la pantalla con la nariz o la barbilla."
                 : "Toca la pantalla con la nariz o la barbilla en cada flexión.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        // Toda esta zona vale para tocar con la nariz o la barbilla (los botones
        // de abajo, no: un toque ahí no es una flexión).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($pressing) { _, state, _ in state = true }
        )
        // `@GestureState` vuelve a `false` también si el toque se cancela, por
        // ejemplo cuando la cara tapa el sensor y el sistema apaga la pantalla.
        .onChange(of: pressing) { _, isPressing in sensor.setTouching(isPressing) }
    }

    private var caption: String {
        if !sensor.isFlat {
            return appLocalized("Deja el teléfono en el suelo, boca arriba, bajo tu cara.")
        }
        if sensor.isDown {
            return appLocalized("¡Ahora sube!")
        }
        return appLocalized("Baja hasta casi tocar la pantalla con la cara.")
    }
}

/// Anillo de progreso alrededor del contador.
private struct PushupsRing: View {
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

/// Junta las tres señales: el acelerómetro (si el teléfono está plano), el
/// sensor de proximidad y los toques. Todo llega al hilo principal.
@MainActor @Observable
final class PushupSensor {
    private(set) var reps = 0
    private(set) var isFlat = false
    private(set) var isDown = false
    /// Si el sensor de proximidad se pudo encender (el iPad no tiene).
    private(set) var hasProximity = false

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var counter = PushupCounter()
    @ObservationIgnored private var faceUp = FaceUpTracker()
    @ObservationIgnored private var proximityObserver: (any NSObjectProtocol)?
    @ObservationIgnored private var running = false

    var isAvailable: Bool { manager.isAccelerometerAvailable }

    func start() {
        guard !running, manager.isAccelerometerAvailable else { return }
        running = true
        manager.accelerometerUpdateInterval = 1.0 / 50.0
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            let a = data.acceleration
            let time = data.timestamp
            // La cola es la principal, así que ya estamos en el hilo principal.
            MainActor.assumeIsolated {
                self?.process(x: a.x, y: a.y, z: a.z, at: time)
            }
        }

        let device = UIDevice.current
        device.isProximityMonitoringEnabled = true
        // Si el dispositivo no tiene sensor, la propiedad se queda en `false`.
        hasProximity = device.isProximityMonitoringEnabled
        guard hasProximity else { return }
        proximityObserver = NotificationCenter.default.addObserver(
            forName: UIDevice.proximityStateDidChangeNotification,
            object: device,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.setNear(UIDevice.current.proximityState)
            }
        }
    }

    func stop() {
        guard running else { return }
        running = false
        manager.stopAccelerometerUpdates()
        if let observer = proximityObserver {
            NotificationCenter.default.removeObserver(observer)
            proximityObserver = nil
        }
        // Encendido apagaría la pantalla en cuanto algo tape el sensor, también
        // fuera del reto.
        UIDevice.current.isProximityMonitoringEnabled = false
    }

    func setTouching(_ touching: Bool) {
        guard running else { return }
        apply(counter.setTouching(touching, flat: isFlat, at: Self.now))
    }

    private func setNear(_ near: Bool) {
        apply(counter.setNear(near, flat: isFlat, at: Self.now))
    }

    private func apply(_ counted: Bool) {
        if isDown != counter.isDown { isDown = counter.isDown }
        if counted { reps = counter.reps }
    }

    private func process(x: Double, y: Double, z: Double, at time: TimeInterval) {
        let flat = faceUp.process(x: x, y: y, z: z, at: time)
        if flat != isFlat { isFlat = flat }
    }

    /// Proximidad y toques llegan por caminos distintos: el mismo reloj para los dos.
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
}

/// Bajar es que la cara tape el sensor de proximidad o que la nariz o la
/// barbilla toquen la pantalla (lo que pase primero; si pasan las dos cosas es
/// una sola bajada), y la flexión cuenta al volver a subir. Solo vale si al
/// bajar el teléfono estaba plano, y entre dos tienen que pasar 0,6 s.
private struct PushupCounter {
    private(set) var reps = 0
    /// Si ahora mismo se está abajo (cerca del sensor o tocando la pantalla).
    private(set) var isDown = false

    private var near = false
    private var touching = false
    private var validDown = false
    private var lastRep = -TimeInterval.infinity

    static let minInterval: TimeInterval = 0.6

    /// Devuelve si contó una flexión.
    mutating func setNear(_ value: Bool, flat: Bool, at time: TimeInterval) -> Bool {
        near = value
        return update(flat: flat, at: time)
    }

    mutating func setTouching(_ value: Bool, flat: Bool, at time: TimeInterval) -> Bool {
        touching = value
        return update(flat: flat, at: time)
    }

    private mutating func update(flat: Bool, at time: TimeInterval) -> Bool {
        let down = near || touching
        guard down != isDown else { return false }
        isDown = down
        if down {
            validDown = flat
            return false
        }
        guard validDown, time - lastRep >= Self.minInterval else { return false }
        lastRep = time
        reps += 1
        return true
    }
}

/// Si el teléfono está plano y boca arriba (z = −1 g). Se suaviza el
/// acelerómetro para quedarse con la gravedad, y con histéresis para que no
/// parpadee: pasa a plano con menos de 30° de inclinación y deja de estarlo con
/// más de 40°.
private struct FaceUpTracker {
    private(set) var isFlat = false

    private var gx = 0.0
    private var gy = 0.0
    private var gz = 0.0
    private var lastTime: TimeInterval?

    static let tau = 0.25
    static let cosEnter = 0.866 // 30°
    static let cosLeave = 0.766 // 40°

    mutating func process(x: Double, y: Double, z: Double, at time: TimeInterval) -> Bool {
        if let last = lastTime {
            let alpha = 1 - exp(-min(max(time - last, 0), 0.1) / Self.tau)
            gx += alpha * (x - gx)
            gy += alpha * (y - gy)
            gz += alpha * (z - gz)
        } else {
            gx = x
            gy = y
            gz = z
        }
        lastTime = time
        let norm = (gx * gx + gy * gy + gz * gz).squareRoot()
        // Coseno del ángulo entre la pantalla y el techo.
        let up = norm < 0.5 ? 0 : -gz / norm
        isFlat = up > (isFlat ? Self.cosLeave : Self.cosEnter)
        return isFlat
    }
}
