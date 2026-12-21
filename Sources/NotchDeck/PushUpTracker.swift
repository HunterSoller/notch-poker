import AppKit
@preconcurrency import AVFoundation
import SwiftUI
import Vision

enum CameraAuthState: Equatable {
    case idle
    case requesting
    case authorized
    case denied
    case unavailable
}

/// On-device Apple Vision + AVFoundation push-up tracker (100% local, zero video saved or uploaded).
/// Uses hybrid detection:
///   1) Elbow angle (shoulder-elbow-wrist) when arms are clearly in frame
///   2) Calibrated vertical shoulder/nose drop fallback when facing the MacBook webcam head-on
@MainActor
final class PushUpTracker: NSObject, ObservableObject {
    @Published var authState: CameraAuthState = .idle
    @Published var repCount: Int = 0
    @Published var formCue: String = "Get in plank view"
    @Published var isDown: Bool = false
    @Published var bodyDetected: Bool = false
    @Published var depthProgress: CGFloat = 0 // 0 = up, 1 = full depth
    @Published var joints: [CGPoint] = []     // normalized mirrored display points (0..1, top-left origin)
    @Published var isRunning: Bool = false

    let session = AVCaptureSession()
    private let videoQueue = DispatchQueue(label: "com.notchcasino.vision", qos: .userInteractive)
    private let sequenceHandler = VNSequenceRequestHandler()
    private var sessionConfigured = false
    private var frameCounter = 0

    // Detection state (mutated on main actor)
    private var smoothedAngle: CGFloat = 170
    private var baselineUpY: CGFloat? = nil
    private var smoothedY: CGFloat? = nil
    private var lastRepTime: CFTimeInterval = 0
    private var repStateDown = false

    func start() async {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            authState = .authorized
            beginCapture()
        case .notDetermined:
            authState = .requesting
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted {
                authState = .authorized
                beginCapture()
            } else {
                authState = .denied
            }
        case .denied, .restricted:
            authState = .denied
        @unknown default:
            authState = .unavailable
        }
    }

    func stop() {
        let capSession = session
        videoQueue.async {
            if capSession.isRunning {
                capSession.stopRunning()
            }
        }
        isRunning = false
        bodyDetected = false
        joints = []
    }

    func resetReps() {
        repCount = 0
        repStateDown = false
        isDown = false
        depthProgress = 0
        baselineUpY = nil
        smoothedY = nil
        formCue = "Get in plank view"
    }

    func openSystemCameraSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }

    private func beginCapture() {
        guard !isRunning else { return }
        if !sessionConfigured {
            guard let device = AVCaptureDevice.default(for: .video) else {
                authState = .unavailable
                return
            }
            guard let input = try? AVCaptureDeviceInput(device: device) else {
                authState = .unavailable
                return
            }

            session.beginConfiguration()
            session.sessionPreset = .medium
            if session.canAddInput(input) {
                session.addInput(input)
            }

            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            output.setSampleBufferDelegate(self, queue: videoQueue)
            if session.canAddOutput(output) {
                session.addOutput(output)
            }
            session.commitConfiguration()
            sessionConfigured = true
        }

        let capSession = session
        videoQueue.async {
            if !capSession.isRunning {
                capSession.startRunning()
            }
        }
        isRunning = true
    }

    private struct PoseReading {
        let elbowAngle: CGFloat?
        let torsoY: CGFloat?
        let displayPoints: [CGPoint]
    }

    private func processReading(_ reading: PoseReading?) {
        guard let reading else {
            bodyDetected = false
            joints = []
            formCue = "Step back into frame"
            return
        }

        bodyDetected = true
        joints = reading.displayPoints
        let now = CACurrentMediaTime()

        // Prefer precise elbow-angle tracking when arm joints are clearly visible
        if let rawAngle = reading.elbowAngle {
            smoothedAngle = smoothedAngle * 0.55 + rawAngle * 0.45
            let depth = max(0, min(1, (158 - smoothedAngle) / (158 - 98)))
            depthProgress = depth

            if !repStateDown {
                if smoothedAngle <= 104 {
                    repStateDown = true
                    isDown = true
                    formCue = "PUSH UP!"
                    SoundEngine.shared.playSlotTick()
                } else {
                    formCue = smoothedAngle < 130 ? "GO LOWER!" : "Drop down"
                }
            } else {
                if smoothedAngle >= 148 && (now - lastRepTime) >= 0.48 {
                    completeRep(now: now)
                } else {
                    formCue = "PUSH UP!"
                }
            }
            return
        }

        // Front-facing MacBook webcam fallback: track vertical shoulder/nose drop
        if let rawY = reading.torsoY {
            let curY = (smoothedY ?? rawY) * 0.55 + rawY * 0.45
            smoothedY = curY

            if baselineUpY == nil {
                baselineUpY = curY
            } else if !repStateDown && curY > baselineUpY! {
                // Gently adapt upward as user resets posture
                baselineUpY = baselineUpY! * 0.75 + curY * 0.25
            }

            let topY = baselineUpY ?? curY
            let drop = topY - curY
            depthProgress = max(0, min(1, drop / 0.135))

            if !repStateDown {
                if drop >= 0.13 {
                    repStateDown = true
                    isDown = true
                    formCue = "PUSH UP!"
                    SoundEngine.shared.playSlotTick()
                } else {
                    formCue = drop >= 0.06 ? "GO LOWER!" : "Drop down"
                }
            } else {
                if drop <= 0.05 && (now - lastRepTime) >= 0.48 {
                    completeRep(now: now)
                } else {
                    formCue = "PUSH UP!"
                }
            }
        }
    }

    private func completeRep(now: CFTimeInterval) {
        repStateDown = false
        isDown = false
        lastRepTime = now
        repCount += 1
        formCue = repCount >= 10 ? "BONUS REP! 🔥" : "NICE! \(repCount)/10"
        SoundEngine.shared.playChipTick(step: min(7, repCount))
        if repCount == 10 || repCount == 15 || repCount == 20 {
            SoundEngine.shared.playStageClear()
        }
    }

    nonisolated private static func angleDegrees(a: CGPoint, b: CGPoint, c: CGPoint) -> CGFloat {
        let r = atan2(c.y - b.y, c.x - b.x) - atan2(a.y - b.y, a.x - b.x)
        var d = abs(r * 180.0 / .pi)
        if d > 180 { d = 360 - d }
        return d
    }
}

extension PushUpTracker: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        // Process every 2nd frame for smooth, cool M4 Pro performance
        let shouldProcess = true
        guard shouldProcess else { return }

        let request = VNDetectHumanBodyPoseRequest()
        do {
            try VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:]).perform([request])
        } catch {
            return
        }

        guard let obs = request.results?.first else {
            Task { @MainActor [weak self] in self?.processReading(nil) }
            return
        }

        func pt(_ name: VNHumanBodyPoseObservation.JointName) -> VNRecognizedPoint? {
            guard let p = try? obs.recognizedPoint(name), p.confidence > 0.35 else { return nil }
            return p
        }

        func displayPoint(_ p: VNRecognizedPoint) -> CGPoint {
            // Mirror X for natural selfie preview; flip Y from Vision bottom-left to SwiftUI top-left
            CGPoint(x: 1.0 - p.location.x, y: 1.0 - p.location.y)
        }

        var displayPts: [CGPoint] = []
        let ls = pt(.leftShoulder)
        let rs = pt(.rightShoulder)
        let le = pt(.leftElbow)
        let re = pt(.rightElbow)
        let lw = pt(.leftWrist)
        let rw = pt(.rightWrist)
        let nose = pt(.nose)

        for p in [ls, rs, le, re, lw, rw, nose].compactMap({ $0 }) {
            displayPts.append(displayPoint(p))
        }

        // Compute best arm elbow angle if full arm is visible
        var bestAngle: CGFloat? = nil
        var bestConf: Float = 0
        if let s = ls, let e = le, let w = lw {
            let c = min(s.confidence, e.confidence, w.confidence)
            if c > bestConf {
                bestConf = c
                bestAngle = Self.angleDegrees(a: s.location, b: e.location, c: w.location)
            }
        }
        if let s = rs, let e = re, let w = rw {
            let c = min(s.confidence, e.confidence, w.confidence)
            if c > bestConf {
                bestConf = c
                bestAngle = Self.angleDegrees(a: s.location, b: e.location, c: w.location)
            }
        }

        // Compute torso Y height (shoulders average, or nose) for front-facing MacBook angle fallback
        var torsoY: CGFloat? = nil
        if let l = ls, let r = rs {
            torsoY = (l.location.y + r.location.y) / 2.0
        } else if let l = ls {
            torsoY = l.location.y
        } else if let r = rs {
            torsoY = r.location.y
        } else if let n = nose {
            torsoY = n.location.y
        }

        let reading = PoseReading(elbowAngle: bestAngle, torsoY: torsoY, displayPoints: displayPts)
        Task { @MainActor [weak self] in
            self?.processReading(reading)
        }
    }
}

/// Crisp mirrored live preview view inside the MacBook notch drawer.
struct CameraPreviewLayerView: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.connection?.automaticallyAdjustsVideoMirroring = false
        preview.connection?.isVideoMirrored = true
        view.layer = preview
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let layer = nsView.layer as? AVCaptureVideoPreviewLayer {
            layer.session = session
            if let conn = layer.connection, conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = true
            }
        }
    }
}
