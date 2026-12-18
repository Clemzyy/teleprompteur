import SwiftUI

private struct TextHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Écran de tournage : caméra en plein écran + texte qui défile en haut, juste sous l'objectif.
struct PrompterView: View {
    let script: Script

    @EnvironmentObject private var settings: PrompterSettings
    @EnvironmentObject private var store: ScriptStore
    @Environment(\.dismiss) private var dismiss

    @StateObject private var camera = CameraManager()
    @StateObject private var scroller = ScrollEngine()

    @State private var countdownValue: Int?
    @State private var countdownTask: Task<Void, Never>?
    @State private var recordingStart: Date?
    @State private var dragStartOffset: CGFloat?
    @State private var toast: String?
    @State private var isSaving = false
    @State private var showSettings = false

    var body: some View {
        GeometryReader { geo in
            let topInset = geo.safeAreaInsets.top
            let fullHeight = geo.size.height + topInset + geo.safeAreaInsets.bottom
            ZStack(alignment: .top) {
                Color.black

                CameraPreview(session: camera.session, onShutter: recordTapped)
                    .contentShape(Rectangle())
                    .onTapGesture { scroller.toggle() }

                VStack(spacing: 0) {
                    prompterZone(width: geo.size.width, height: fullHeight * settings.zoneHeight, topInset: topInset)
                    Spacer(minLength: 0)
                    controls
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 12))
                }

                if let value = countdownValue {
                    Text("\(value)")
                        .font(.system(size: 160, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(radius: 12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                }

                if let message = toast ?? camera.errorMessage {
                    Text(message)
                        .font(.callout.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)
                        .padding(14)
                        .background(Color.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal, 24)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .onTapGesture {
                            toast = nil
                            camera.clearError()
                        }
                }

                if isSaving {
                    ProgressView("Enregistrement de la vidéo…")
                        .tint(.white)
                        .foregroundColor(.white)
                        .padding(20)
                        .background(Color.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .ignoresSafeArea()
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear(perform: appear)
        .onDisappear(perform: disappear)
        .onChange(of: settings.speed) { newValue in
            scroller.speed = CGFloat(newValue)
        }
        .onChange(of: settings.cameraConfig) { newValue in
            camera.reconfigure(newValue)
        }
        .onChange(of: camera.isRecording) { recording in
            if recording {
                recordingStart = Date()
                if settings.autoScroll { scroller.start() }
            } else {
                recordingStart = nil
                scroller.pause()
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(settings)
                .environmentObject(store)
        }
    }

    // MARK: - Zone de texte

    private func prompterZone(width: CGFloat, height: CGFloat, topInset: CGFloat) -> some View {
        let textTop = topInset + 6
        let columnWidth = settings.narrowColumn ? width * CGFloat(settings.columnWidth) : width
        let sidePadding: CGFloat = settings.narrowColumn ? 6 : CGFloat(settings.margin)
        let arrowLeading = max(2, (width - columnWidth) / 2 - 14)
        return ZStack(alignment: .topLeading) {
            Color.black.opacity(settings.backgroundOpacity)

            Text(script.text)
                .font(.system(size: settings.fontSize, weight: .semibold))
                .lineSpacing(settings.fontSize * 0.25)
                .multilineTextAlignment(settings.centerText ? .center : .leading)
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.6), radius: 2)
                .padding(.horizontal, sidePadding)
                .frame(width: columnWidth, alignment: settings.centerText ? .top : .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: TextHeightKey.self, value: proxy.size.height)
                    }
                )
                .frame(width: width, alignment: .top)
                .padding(.top, textTop)
                .offset(y: -scroller.offset)
                .scaleEffect(x: settings.mirrorText ? -1 : 1, y: 1)

            // Repère de lecture : la ligne à lire est juste à côté de la flèche.
            Image(systemName: "arrowtriangle.right.fill")
                .font(.system(size: 12))
                .foregroundColor(.yellow.opacity(0.85))
                .padding(.leading, arrowLeading)
                .padding(.top, textTop + settings.fontSize * 0.45)
                .allowsHitTesting(false)
        }
        .frame(width: width, height: height, alignment: .top)
        .clipped()
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 0.8),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .contentShape(Rectangle())
        .onTapGesture { scroller.toggle() }
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    if dragStartOffset == nil { dragStartOffset = scroller.offset }
                    scroller.setOffset((dragStartOffset ?? 0) - value.translation.height)
                }
                .onEnded { _ in dragStartOffset = nil }
        )
        .onPreferenceChange(TextHeightKey.self) { textHeight in
            // On s'arrête quand la dernière ligne arrive sous la caméra.
            scroller.maxOffset = max(0, textHeight - settings.fontSize * 1.5)
        }
    }

    // MARK: - Boutons

    private var controls: some View {
        VStack(spacing: 14) {
            if let start = recordingStart {
                TimelineView(.periodic(from: start, by: 0.5)) { context in
                    Label(Self.format(context.date.timeIntervalSince(start)), systemImage: "record.circle")
                        .font(.headline.monospacedDigit())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.85), in: Capsule())
                }
            } else if !camera.qualityLabel.isEmpty {
                Text(camera.qualityLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.4), in: Capsule())
            }

            if !camera.micName.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "mic.fill")
                    Text(camera.micName).lineLimit(1)
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.25))
                        Capsule()
                            .fill(camera.micLevel > 0.9 ? Color.red : Color.green)
                            .frame(width: 44 * CGFloat(camera.micLevel))
                    }
                    .frame(width: 44, height: 6)
                }
                .font(.caption.weight(.semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.4), in: Capsule())
                .accessibilityElement(children: .combine)
            }

            HStack(spacing: 10) {
                pill(systemImage: "tortoise.fill") { settings.speed = max(5, settings.speed - 5) }
                Text("\(Int(settings.speed))")
                    .font(.headline.monospacedDigit())
                    .foregroundColor(.white)
                    .frame(minWidth: 34)
                pill(systemImage: "hare.fill") { settings.speed = min(250, settings.speed + 5) }

                Divider().frame(height: 26).overlay(Color.white.opacity(0.4))

                pill(systemImage: "textformat.size.smaller") { settings.fontSize = max(16, settings.fontSize - 2) }
                pill(systemImage: "textformat.size.larger") { settings.fontSize = min(90, settings.fontSize + 2) }

                Divider().frame(height: 26).overlay(Color.white.opacity(0.4))

                pill(systemImage: "backward.end.fill") { scroller.rewind() }
                pill(systemImage: scroller.isRunning ? "pause.fill" : "play.fill") { scroller.toggle() }
            }

            HStack {
                if camera.isRecording || countdownValue != nil {
                    Color.clear.frame(width: 52, height: 52)
                } else {
                    roundButton(systemImage: "xmark") { dismiss() }
                }
                Spacer()
                recordButton
                Spacer()
                if camera.isRecording || countdownValue != nil {
                    Color.clear.frame(width: 52, height: 52)
                } else {
                    Menu {
                        Button {
                            settings.useFrontCamera.toggle()
                        } label: {
                            Label(settings.useFrontCamera ? "Caméra arrière" : "Caméra avant",
                                  systemImage: "arrow.triangle.2.circlepath.camera")
                        }
                        Button {
                            showSettings = true
                        } label: {
                            Label("Réglages", systemImage: "gearshape")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.title2.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(width: 52, height: 52)
                            .background(Color.black.opacity(0.45), in: Circle())
                    }
                }
            }
            .padding(.horizontal, 28)
        }
    }

    private var recordButton: some View {
        Button(action: recordTapped) {
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: 5)
                    .frame(width: 78, height: 78)
                if camera.isRecording {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.red)
                        .frame(width: 32, height: 32)
                } else {
                    Circle()
                        .fill(countdownValue == nil ? Color.red : Color.gray)
                        .frame(width: 64, height: 64)
                }
            }
        }
        .accessibilityLabel(camera.isRecording ? "Arrêter l'enregistrement" : "Enregistrer")
    }

    private func pill(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 40, height: 36)
                .background(Color.black.opacity(0.45), in: Capsule())
        }
    }

    private func roundButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title2.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 52, height: 52)
                .background(Color.black.opacity(0.45), in: Circle())
        }
    }

    // MARK: - Actions

    private func appear() {
        UIApplication.shared.isIdleTimerDisabled = true
        scroller.speed = CGFloat(settings.speed)
        camera.onRecordingFinished = { url, error in
            handleFinished(url: url, error: error)
        }
        camera.start(config: settings.cameraConfig)
    }

    private func disappear() {
        countdownTask?.cancel()
        scroller.pause()
        camera.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func recordTapped() {
        if camera.isRecording {
            camera.stopRecording()
            return
        }
        if countdownTask != nil {
            // Deuxième appui pendant le compte à rebours : on annule.
            countdownTask?.cancel()
            countdownTask = nil
            countdownValue = nil
            return
        }
        let seconds = settings.countdown
        scroller.pause()
        countdownTask = Task { @MainActor in
            for value in stride(from: seconds, to: 0, by: -1) {
                countdownValue = value
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
            }
            countdownValue = nil
            countdownTask = nil
            camera.startRecording()
        }
    }

    private func handleFinished(url: URL?, error: Error?) {
        guard let url else {
            showToast("L'enregistrement a échoué. \(error?.localizedDescription ?? "")")
            return
        }
        isSaving = true
        let toPhotos = settings.saveToPhotos
        let toFiles = settings.saveToFiles
        let bookmark = settings.exportEnabled ? settings.exportBookmark : nil
        Task { @MainActor in
            let outcome = await VideoSaver.store(recording: url, toPhotos: toPhotos, toFiles: toFiles,
                                                 exportBookmark: bookmark)
            if let refreshed = outcome.refreshedBookmark {
                settings.exportBookmark = refreshed
            }
            isSaving = false
            showToast(outcome.message)
        }
    }

    private func showToast(_ message: String) {
        toast = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if toast == message { toast = nil }
        }
    }

    static func format(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
