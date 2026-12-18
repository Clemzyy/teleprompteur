import AVFoundation
import UIKit

/// Gère la caméra, le micro et l'enregistrement vidéo (le texte du prompteur n'est jamais filmé :
/// on enregistre directement le flux de la caméra, pas l'écran).
final class CameraManager: NSObject, ObservableObject {
    struct Config: Equatable {
        var front: Bool
        var quality: VideoQuality
        var mirrorVideo: Bool
        var hevc: Bool
    }

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "teleprompteur.camera")
    private let movieOutput = AVCaptureMovieFileOutput()
    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var audioAllowed = false

    @Published private(set) var isRecording = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var qualityLabel = ""

    /// Appelé sur le fil principal à la fin d'un enregistrement (URL du fichier temporaire, ou nil si raté).
    var onRecordingFinished: ((URL?, Error?) -> Void)?

    // MARK: - Démarrage

    func start(config: Config) {
        Task {
            let videoOK = await AVCaptureDevice.requestAccess(for: .video)
            let audioOK = await AVCaptureDevice.requestAccess(for: .audio)
            guard videoOK else {
                self.report("Accès à la caméra refusé. Autorise-le dans Réglages > Prompteur.")
                return
            }
            if !audioOK {
                self.report("Accès au micro refusé : la vidéo sera muette. Autorise-le dans Réglages > Prompteur.")
            }
            self.sessionQueue.async {
                self.audioAllowed = audioOK
                self.apply(config)
                if !self.session.isRunning { self.session.startRunning() }
            }
        }
    }

    func stop() {
        sessionQueue.async {
            if self.movieOutput.isRecording { self.movieOutput.stopRecording() }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func reconfigure(_ config: Config) {
        sessionQueue.async {
            guard !self.movieOutput.isRecording else { return }
            self.apply(config)
        }
    }

    // MARK: - Configuration (sur sessionQueue)

    private func apply(_ config: Config) {
        session.beginConfiguration()

        if let old = videoInput {
            session.removeInput(old)
            videoInput = nil
        }
        let position: AVCaptureDevice.Position = config.front ? .front : .back
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            report("Caméra indisponible.")
            return
        }
        session.addInput(input)
        videoInput = input

        if audioInput == nil, audioAllowed,
           let mic = AVCaptureDevice.default(for: .audio),
           let micInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(micInput) {
            session.addInput(micInput)
            audioInput = micInput
        }

        if !session.outputs.contains(movieOutput), session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }

        var label = "1080p"
        if config.quality == .uhd4K, session.canSetSessionPreset(.hd4K3840x2160) {
            session.sessionPreset = .hd4K3840x2160
            label = "4K"
        } else if session.canSetSessionPreset(.hd1920x1080) {
            session.sessionPreset = .hd1920x1080
            label = config.quality == .uhd4K ? "1080p (4K indisponible)" : "1080p"
        } else {
            session.sessionPreset = .high
            label = "HD"
        }

        if let connection = movieOutput.connection(with: .video) {
            Self.setPortrait(connection)
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = config.front && config.mirrorVideo
            }
            if connection.isVideoStabilizationSupported {
                connection.preferredVideoStabilizationMode = .auto
            }
            let codec: AVVideoCodecType = config.hevc ? .hevc : .h264
            if movieOutput.availableVideoCodecTypes.contains(codec) {
                movieOutput.setOutputSettings([AVVideoCodecKey: codec], for: connection)
            }
        }

        session.commitConfiguration()
        lockFrameRate(device, fps: 30)

        DispatchQueue.main.async {
            self.qualityLabel = "\(label) · 30 i/s"
        }
    }

    private func lockFrameRate(_ device: AVCaptureDevice, fps: Int32) {
        let supported = device.activeFormat.videoSupportedFrameRateRanges.contains {
            $0.minFrameRate <= Double(fps) && Double(fps) <= $0.maxFrameRate
        }
        guard supported, (try? device.lockForConfiguration()) != nil else { return }
        let duration = CMTime(value: 1, timescale: fps)
        device.activeVideoMinFrameDuration = duration
        device.activeVideoMaxFrameDuration = duration
        device.unlockForConfiguration()
    }

    static func setPortrait(_ connection: AVCaptureConnection) {
        if #available(iOS 17.0, *) {
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        } else if connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
    }

    // MARK: - Enregistrement

    func startRecording() {
        sessionQueue.async {
            guard self.session.isRunning, !self.movieOutput.isRecording else { return }
            if let connection = self.movieOutput.connection(with: .video) {
                Self.setPortrait(connection)
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("prompteur-\(UUID().uuidString).mov")
            self.movieOutput.startRecording(to: url, recordingDelegate: self)
        }
    }

    func stopRecording() {
        sessionQueue.async {
            if self.movieOutput.isRecording { self.movieOutput.stopRecording() }
        }
    }

    private func report(_ message: String) {
        DispatchQueue.main.async { self.errorMessage = message }
    }

    func clearError() {
        errorMessage = nil
    }
}

extension CameraManager: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        DispatchQueue.main.async { self.isRecording = true }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        var success = true
        if let error = error as NSError? {
            // Une "erreur" peut arriver alors que le fichier est quand même bon (ex. : disque presque plein).
            success = (error.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool) ?? false
        }
        DispatchQueue.main.async {
            self.isRecording = false
            self.onRecordingFinished?(success ? outputFileURL : nil, success ? nil : error)
        }
    }
}
