import Foundation
import SwiftUI

enum VideoQuality: String, CaseIterable, Identifiable {
    case hd1080 = "1080p"
    case uhd4K = "4K"
    var id: String { rawValue }
}

/// Réglages de l'app, gardés dans UserDefaults.
final class PrompterSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var sourceURL: String { didSet { defaults.set(sourceURL, forKey: "sourceURL") } }
    @Published var speed: Double { didSet { defaults.set(speed, forKey: "speed") } }
    @Published var fontSize: Double { didSet { defaults.set(fontSize, forKey: "fontSize") } }
    @Published var margin: Double { didSet { defaults.set(margin, forKey: "margin") } }
    @Published var zoneHeight: Double { didSet { defaults.set(zoneHeight, forKey: "zoneHeight") } }
    @Published var backgroundOpacity: Double { didSet { defaults.set(backgroundOpacity, forKey: "backgroundOpacity") } }
    @Published var mirrorText: Bool { didSet { defaults.set(mirrorText, forKey: "mirrorText") } }
    @Published var centerText: Bool { didSet { defaults.set(centerText, forKey: "centerText") } }
    @Published var narrowColumn: Bool { didSet { defaults.set(narrowColumn, forKey: "narrowColumn") } }
    @Published var columnWidth: Double { didSet { defaults.set(columnWidth, forKey: "columnWidth") } }
    @Published var autoScroll: Bool { didSet { defaults.set(autoScroll, forKey: "autoScroll") } }
    @Published var countdown: Int { didSet { defaults.set(countdown, forKey: "countdown") } }
    @Published var quality: VideoQuality { didSet { defaults.set(quality.rawValue, forKey: "quality") } }
    @Published var useFrontCamera: Bool { didSet { defaults.set(useFrontCamera, forKey: "useFrontCamera") } }
    @Published var mirrorVideo: Bool { didSet { defaults.set(mirrorVideo, forKey: "mirrorVideo") } }
    @Published var useHEVC: Bool { didSet { defaults.set(useHEVC, forKey: "useHEVC") } }
    @Published var saveToPhotos: Bool { didSet { defaults.set(saveToPhotos, forKey: "saveToPhotos") } }
    @Published var saveToFiles: Bool { didSet { defaults.set(saveToFiles, forKey: "saveToFiles") } }
    @Published var exportEnabled: Bool { didSet { defaults.set(exportEnabled, forKey: "exportEnabled") } }
    @Published var exportFolderName: String { didSet { defaults.set(exportFolderName, forKey: "exportFolderName") } }
    @Published var exportBookmark: Data? { didSet { defaults.set(exportBookmark, forKey: "exportBookmark") } }

    init() {
        let d = UserDefaults.standard
        d.register(defaults: [
            "sourceURL": "",
            "speed": 45.0,
            "fontSize": 34.0,
            "margin": 24.0,
            "zoneHeight": 0.40,
            "backgroundOpacity": 0.55,
            "mirrorText": false,
            "centerText": false,
            "narrowColumn": true,
            "columnWidth": 0.65,
            "autoScroll": true,
            "countdown": 3,
            "quality": VideoQuality.hd1080.rawValue,
            "useFrontCamera": true,
            "mirrorVideo": false,
            "useHEVC": true,
            "saveToPhotos": true,
            "saveToFiles": true,
            "exportEnabled": true,
            "exportFolderName": "",
        ])
        sourceURL = d.string(forKey: "sourceURL") ?? ""
        speed = d.double(forKey: "speed")
        fontSize = d.double(forKey: "fontSize")
        margin = d.double(forKey: "margin")
        zoneHeight = d.double(forKey: "zoneHeight")
        backgroundOpacity = d.double(forKey: "backgroundOpacity")
        mirrorText = d.bool(forKey: "mirrorText")
        centerText = d.bool(forKey: "centerText")
        narrowColumn = d.bool(forKey: "narrowColumn")
        columnWidth = d.double(forKey: "columnWidth")
        autoScroll = d.bool(forKey: "autoScroll")
        countdown = d.integer(forKey: "countdown")
        quality = VideoQuality(rawValue: d.string(forKey: "quality") ?? "") ?? .hd1080
        useFrontCamera = d.bool(forKey: "useFrontCamera")
        mirrorVideo = d.bool(forKey: "mirrorVideo")
        useHEVC = d.bool(forKey: "useHEVC")
        saveToPhotos = d.bool(forKey: "saveToPhotos")
        saveToFiles = d.bool(forKey: "saveToFiles")
        exportEnabled = d.bool(forKey: "exportEnabled")
        exportFolderName = d.string(forKey: "exportFolderName") ?? ""
        exportBookmark = d.data(forKey: "exportBookmark")
    }

    var cameraConfig: CameraManager.Config {
        CameraManager.Config(front: useFrontCamera, quality: quality, mirrorVideo: mirrorVideo, hevc: useHEVC)
    }
}
