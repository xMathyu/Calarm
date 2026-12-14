//
//  PushupCamera.swift
//  Calarm
//

import AVFoundation
import CoreMedia
import CoreVideo
import SwiftUI
import UIKit
import Vision

// Flexiones con la cámara: el teléfono de pie en el suelo, delante de la persona,
// y el modelo de postura de Vision dando hombros y muñecas en cada fotograma.
// Todo en el teléfono: no se graba ni se envía nada. Las cifras son las de
// Android (`CameraPushupCounter`), que las prueba con un vídeo real.

// MARK: - Conteo

/// Hombros y muñecas de un fotograma, en la imagen ya derecha: `y` de 0 (arriba)
/// a 1 (abajo). `nil` = ese punto no se ve con confianza.
nonisolated struct PushupJoints: Equatable, Sendable {
    var leftShoulderY: Double?
    var rightShoulderY: Double?
    var leftWristY: Double?
    var rightWristY: Double?
}

/// Lo que se mide es cuánto están los hombros por encima de las manos en la
/// imagen. Arriba, con los brazos estirados, es lo máximo (la referencia `top`,
/// que se aprende sola); abajo, los hombros casi llegan a las manos. Así da igual
/// la distancia a la cámara, si se mira de frente o de lado y cómo se doblen los
/// codos. Baja por debajo del 55 % de la referencia y sube por encima del 80 %:
/// la flexión cuenta al subir.
///
/// No cuenta si las manos se movieron durante la bajada (más del 30 % de la
/// referencia): con las manos apoyadas en el suelo no se mueven, y así no vale
/// subir y bajar los brazos delante de la cámara sentado en la cama. Si una mano
/// deja de verse un momento se usa dónde estaba, y si la persona entera deja de
/// verse (abajo la cara puede taparlo todo) el conteo sigue donde iba.
nonisolated struct CameraPushupCounter {
    nonisolated enum Phase: Sendable {
        /// Nadie a la vista (o nadie en mucho rato).
        case searching
        /// Se ve a alguien, pero no en posición: demasiado lejos o sin los brazos estirados.
        case getReady
        /// Arriba, con los brazos estirados: toca bajar.
        case up
        /// Abajo: toca subir.
        case down
    }

    private(set) var reps = 0
    private(set) var phase: Phase = .searching
    /// Si en el último segundo se vio a alguien (hombros y manos).
    private(set) var isVisible = false

    private var smoothed: Double?
    private var lastTime: TimeInterval?
    private var top = 0.0
    private var lastSeen = -TimeInterval.infinity
    private var wristMemory: [Double?] = [nil, nil]
    private var wristSeen: [TimeInterval] = [-.infinity, -.infinity]
    private var wristRef: Double?
    private var validDown = false
    private var lastRep = -TimeInterval.infinity

    static let tau = 0.08
    static let topDecay = 5.0
    static let minTop = 0.06
    static let downRatio = 0.55
    static let upRatio = 0.8
    static let wristTolerance = 0.3
    static let wristMemorySeconds = 3.0
    static let minInterval = 0.6
    static let lostAfter = 1.0
    static let forgetAfter = 5.0

    /// `joints` nil si no se detectó a nadie. Devuelve si contó una flexión.
    mutating func process(_ joints: PushupJoints?, at time: TimeInterval) -> Bool {
        guard let joints, let measured = measure(joints, at: time) else {
            isVisible = time - lastSeen <= Self.lostAfter
            if time - lastSeen > Self.forgetAfter { phase = .searching }
            return false
        }
        let distance = measured.distance
        let wristY = measured.wristY
        isVisible = true
        lastSeen = time

        let dt = lastTime.map { min(max(time - $0, 0), 0.5) } ?? 0
        lastTime = time
        let s: Double
        if let previous = smoothed, dt > 0 {
            s = previous + (1 - exp(-dt / Self.tau)) * (distance - previous)
        } else {
            s = distance
        }
        smoothed = s

        // La referencia sube al momento y baja despacio (no estando abajo), por si
        // la persona se acerca o se aleja, o un fotograma raro la infló.
        if s > top {
            top = s
        } else if phase != .down {
            top += (1 - exp(-dt / Self.topDecay)) * (s - top)
        }
        if top < Self.minTop {
            phase = .getReady
            return false
        }

        switch phase {
        case .searching, .getReady:
            if s >= Self.upRatio * top {
                phase = .up
                wristRef = wristY
            } else {
                phase = .getReady
            }
        case .up:
            wristRef = wristRef.map { $0 + 0.3 * (wristY - $0) } ?? wristY
            if s < Self.downRatio * top {
                phase = .down
                validDown = true
            }
        case .down:
            if let ref = wristRef, abs(wristY - ref) > Self.wristTolerance * top {
                validDown = false
            }
            if s > Self.upRatio * top {
                phase = .up
                wristRef = wristY
                if validDown, time - lastRep >= Self.minInterval {
                    lastRep = time
                    reps += 1
                    return true
                }
            }
        }
        return false
    }

    /// Cuánto están los hombros por encima de las manos (media de los lados que
    /// se ven) y la altura media de las manos. Una mano que no se ve vale donde
    /// estaba hace poco: apoyada en el suelo no se mueve.
    private mutating func measure(_ j: PushupJoints, at time: TimeInterval) -> (distance: Double, wristY: Double)? {
        let shoulders = [j.leftShoulderY, j.rightShoulderY]
        let wrists = [j.leftWristY, j.rightWristY]
        var distance = 0.0
        var wrist = 0.0
        var sides = 0
        for side in 0..<2 {
            if let w = wrists[side] {
                wristMemory[side] = w
                wristSeen[side] = time
            }
            guard let shoulder = shoulders[side] else { continue }
            let remembered = time - wristSeen[side] <= Self.wristMemorySeconds ? wristMemory[side] : nil
            guard let wristY = wrists[side] ?? remembered else { continue }
            distance += wristY - shoulder
            wrist += wristY
            sides += 1
        }
        guard sides > 0 else { return nil }
        return (distance / Double(sides), wrist / Double(sides))
    }
}

// MARK: - Cámara y Vision

/// Un fotograma ya analizado. Los puntos están en la imagen derecha (según cómo
/// esté el teléfono, no la pantalla) y espejada como la vista previa de la
/// cámara frontal: de 0 a 1, `y` hacia abajo.
nonisolated struct PoseFrame: Sendable {
    /// Hombros y muñecas para `CameraPushupCounter`; nil si no se vio a nadie.
    var joints: PushupJoints?
    /// Hombro izquierdo y derecho, codos y muñecas (en ese orden) para el dibujo; nil = no se ve.
    var points: [CGPoint?]
    /// Ancho entre alto de la imagen analizada.
    var aspect: CGFloat
    /// Si la imagen está girada como la pantalla; si no, el dibujo no casaría con la vista previa.
    var alignedWithScreen: Bool
    /// Segundos, del reloj de la cámara.
    var time: TimeInterval
}

/// La cámara frontal y el modelo de postura de Vision, fuera del hilo principal:
/// la sesión se configura y arranca en su cola (`startRunning` bloquea) y cada
/// fotograma se analiza en otra. Los resultados llegan al hilo principal.
nonisolated final class PoseCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.mathyusolutions.calarmi.pose.session")
    private let videoQueue = DispatchQueue(label: "com.mathyusolutions.calarmi.pose.video")
    private let output = AVCaptureVideoDataOutput()

    // Solo en `sessionQueue`.
    private var configured = false
    private var captureAngle: CGFloat?

    // Solo en `videoQueue`.
    private let request = VNDetectHumanBodyPoseRequest()
    private var lastTime = -TimeInterval.infinity
    private var alignedWithScreen = true
    private var onFrame: (@MainActor @Sendable (PoseFrame) -> Void)?

    /// Unos 20 por segundo bastan.
    private static let minFrameInterval: TimeInterval = 0.05
    private static let minConfidence: Float = 0.3
    private static let jointNames: [VNHumanBodyPoseObservation.JointName] = [
        .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist,
    ]

    /// Si este dispositivo tiene cámara frontal (el simulador no).
    static var isAvailable: Bool { frontCamera != nil }

    static var frontCamera: AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
    }

    /// `onFailure` si la cámara no se puede abrir: el juego pasa a contar sin ella.
    func start(
        onFrame: @escaping @MainActor @Sendable (PoseFrame) -> Void,
        onFailure: @escaping @MainActor @Sendable () -> Void
    ) {
        videoQueue.async { self.onFrame = onFrame }
        sessionQueue.async {
            if !self.configured {
                guard self.configure() else {
                    DispatchQueue.main.async { MainActor.assumeIsolated { onFailure() } }
                    return
                }
                self.configured = true
            }
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        videoQueue.async { self.onFrame = nil }
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    /// Cuánto girar la imagen para que quede derecha según la gravedad (el
    /// teléfono puede estar apoyado de lado aunque la pantalla no gire).
    func setRotation(_ angle: CGFloat, alignedWithScreen aligned: Bool) {
        sessionQueue.async {
            self.captureAngle = angle
            self.applyRotation()
        }
        videoQueue.async { self.alignedWithScreen = aligned }
    }

    private func configure() -> Bool {
        guard let device = Self.frontCamera, let input = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        // 640×480 sobra: el modelo mira mucho menos.
        if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: videoQueue)
        guard session.canAddOutput(output) else { return false }
        session.addOutput(output)
        // Espejada como la vista previa, para que el dibujo case con ella.
        if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
        applyRotation()
        return true
    }

    private func applyRotation() {
        guard let angle = captureAngle, let connection = output.connection(with: .video),
              connection.isVideoRotationAngleSupported(angle) else { return }
        // En la salida de vídeo el giro se aplica a los píxeles: llegan ya derechos.
        connection.videoRotationAngle = angle
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let time = sampleBuffer.presentationTimeStamp.seconds
        guard let onFrame, time - lastTime >= Self.minFrameInterval, let pixels = sampleBuffer.imageBuffer else { return }
        lastTime = time
        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return
        }
        let width = CGFloat(CVPixelBufferGetWidth(pixels))
        let height = CGFloat(max(CVPixelBufferGetHeight(pixels), 1))
        let frame = Self.frame(from: request.results ?? [], aspect: width / height, aligned: alignedWithScreen, time: time)
        DispatchQueue.main.async { MainActor.assumeIsolated { onFrame(frame) } }
    }

    private static func frame(
        from observations: [VNHumanBodyPoseObservation],
        aspect: CGFloat,
        aligned: Bool,
        time: TimeInterval
    ) -> PoseFrame {
        // Con varias personas a la vista, la que mejor se ve.
        var best: [CGPoint?]?
        var bestScore: Float = -1
        for observation in observations {
            guard let recognized = try? observation.recognizedPoints(.all) else { continue }
            var points: [CGPoint?] = []
            var score: Float = 0
            for name in jointNames {
                if let point = recognized[name], point.confidence >= minConfidence {
                    // Vision mide desde abajo; aquí, como en la pantalla, desde arriba.
                    points.append(CGPoint(x: point.location.x, y: 1 - point.location.y))
                    score += point.confidence
                } else {
                    points.append(nil)
                }
            }
            if score > bestScore {
                best = points
                bestScore = score
            }
        }
        guard let points = best else {
            return PoseFrame(
                joints: nil,
                points: Array(repeating: nil, count: jointNames.count),
                aspect: aspect,
                alignedWithScreen: aligned,
                time: time
            )
        }
        let joints = PushupJoints(
            leftShoulderY: points[0].map { Double($0.y) },
            rightShoulderY: points[1].map { Double($0.y) },
            leftWristY: points[4].map { Double($0.y) },
            rightWristY: points[5].map { Double($0.y) }
        )
        return PoseFrame(joints: joints, points: points, aspect: aspect, alignedWithScreen: aligned, time: time)
    }
}

/// La cámara de las flexiones vista desde la interfaz: arranca y para la
/// sesión, mantiene la pantalla encendida, endereza la imagen según cómo esté el
/// teléfono y lleva la cuenta.
@MainActor @Observable
final class PushupCameraModel {
    private(set) var reps = 0
    private(set) var phase: CameraPushupCounter.Phase = .searching
    private(set) var frame: PoseFrame?
    /// La cámara no se pudo abrir o no dio ni un fotograma en unos segundos.
    private(set) var failed = false

    @ObservationIgnored private var camera: PoseCamera?
    @ObservationIgnored private var counter = CameraPushupCounter()
    @ObservationIgnored private var running = false
    @ObservationIgnored private var hasFrames = false
    @ObservationIgnored private var coordinator: AVCaptureDevice.RotationCoordinator?
    @ObservationIgnored private weak var previewLayer: AVCaptureVideoPreviewLayer?
    @ObservationIgnored private var appliedPreviewAngle: CGFloat?
    @ObservationIgnored private var appliedCaptureAngle: CGFloat?
    @ObservationIgnored private var appliedAlignment: Bool?

    /// Si la cámara no da ni un fotograma en este tiempo (otra app la tiene, el
    /// sistema la bloquea…), se cuenta sin ella.
    private static let startTimeout: Duration = .seconds(8)

    // `@State` vuelve a crear el modelo cada vez que se recompone la vista padre
    // (y se queda con el primero): la sesión de cámara se crea solo al usarla.
    private func ensureCamera() -> PoseCamera {
        if let camera { return camera }
        let created = PoseCamera()
        camera = created
        return created
    }

    func start() {
        guard !running, !failed else { return }
        running = true
        UIApplication.shared.isIdleTimerDisabled = true
        ensureCamera().start(
            onFrame: { [weak self] frame in self?.handle(frame) },
            onFailure: { [weak self] in self?.fail() }
        )
        Task { [weak self] in
            try? await Task.sleep(for: Self.startTimeout)
            guard let self, self.running, !self.hasFrames else { return }
            self.fail()
        }
    }

    func stop() {
        guard running else { return }
        running = false
        UIApplication.shared.isIdleTimerDisabled = false
        camera?.stop()
    }

    /// La capa de la vista previa: se le da la sesión y, con ella, se sabe cómo
    /// girar la vista previa (según la pantalla) y la imagen (según la gravedad).
    func attach(_ layer: AVCaptureVideoPreviewLayer) {
        layer.session = ensureCamera().session
        layer.videoGravity = .resizeAspectFill
        previewLayer = layer
        // Una capa nueva (al volver de contar sin cámara): hay que girarla otra vez.
        appliedPreviewAngle = nil
        appliedCaptureAngle = nil
        appliedAlignment = nil
        if let device = PoseCamera.frontCamera {
            coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: layer)
        }
        updateRotation()
    }

    private func handle(_ frame: PoseFrame) {
        guard running else { return }
        hasFrames = true
        // El giro se repasa con cada fotograma: si el teléfono se tumba, se nota enseguida.
        updateRotation()
        self.frame = frame
        if counter.process(frame.joints, at: frame.time) {
            reps = counter.reps
        }
        if phase != counter.phase { phase = counter.phase }
    }

    private func fail() {
        stop()
        failed = true
    }

    private func updateRotation() {
        guard let coordinator else { return }
        let preview = coordinator.videoRotationAngleForHorizonLevelPreview
        let capture = coordinator.videoRotationAngleForHorizonLevelCapture
        // La conexión de la vista previa aparece cuando la sesión ya tiene la cámara.
        if preview != appliedPreviewAngle, let connection = previewLayer?.connection,
           connection.isVideoRotationAngleSupported(preview) {
            connection.videoRotationAngle = preview
            appliedPreviewAngle = preview
        }
        let aligned = preview == capture
        if capture != appliedCaptureAngle || aligned != appliedAlignment {
            ensureCamera().setRotation(capture, alignedWithScreen: aligned)
            appliedCaptureAngle = capture
            appliedAlignment = aligned
        }
    }
}

// MARK: - Vistas

/// La vista previa de la cámara frontal.
struct PoseCameraPreview: UIViewRepresentable {
    let model: PushupCameraModel

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        model.attach(view.previewLayer)
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }
    }
}

/// Hombros, codos y muñecas encima de la vista previa: así se ve que la cámara
/// encontró a la persona.
struct PoseOverlay: View {
    let model: PushupCameraModel

    var body: some View {
        let frame = model.frame
        Canvas { context, size in
            guard let frame, frame.alignedWithScreen, frame.aspect > 0 else { return }
            // Como la vista previa (`resizeAspectFill`): la imagen cubre la vista y se recorta lo que sobra.
            let scale = max(size.width / frame.aspect, size.height)
            let left = (size.width - frame.aspect * scale) / 2
            let top = (size.height - scale) / 2
            func at(_ index: Int) -> CGPoint? {
                frame.points[index].map { CGPoint(x: left + $0.x * frame.aspect * scale, y: top + $0.y * scale) }
            }
            // Hombro–hombro y, a cada lado, hombro–codo y codo–muñeca.
            let bones = [(0, 1), (0, 2), (2, 4), (1, 3), (3, 5)]
            for (a, b) in bones {
                guard let p = at(a), let q = at(b) else { continue }
                var path = Path()
                path.move(to: p)
                path.addLine(to: q)
                context.stroke(path, with: .color(.black.opacity(0.35)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                context.stroke(path, with: .color(.accentColor), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            }
            for index in frame.points.indices {
                guard let p = at(index) else { continue }
                context.fill(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), with: .color(.accentColor))
                context.fill(Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)), with: .color(.white))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
