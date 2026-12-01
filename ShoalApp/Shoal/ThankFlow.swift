import SwiftUI
import PhotosUI
import AVFoundation
import Speech

// The thank-you flow: take a photo of what arrived, add a voice note, send it to someone.
// On a phone the real camera opens. The simulator has no camera, so it shows a
// viewfinder on a groceries photo (Photos still works for any other picture).

// MARK: - A thank-you

struct ThankNote: Identifiable {
    let id = UUID()
    var title: String
    var body: String?
    var meta: String
    var from: String          // person id
    var to: String? = nil
    var slippers = false      // the seeded slippers photo tile
    var image: UIImage? = nil
    var voice: VoiceClip? = nil
    var photo: String? = nil  // a seeded photo asset
    var hearts = 0
    var task: String? = nil   // what they did, shown as a chip
    var also: [String] = []   // people who added their thanks

    static let seed = [
        ThankNote(title: "", body: "Fred!! These are PERFECT 🥹 My feet are finally warm on the 3am checks. Thank you so so much ❤️",
                  meta: "1h", from: "mom", to: "fred", slippers: true, hearts: 4, task: "Warm slippers for Mom", also: ["bill"]),
        ThankNote(title: "", body: "Nora you're a lifesaver 🙏 Didn't even have to ask twice. He slept the whole night 💙",
                  meta: "2h", from: "mom", to: "nora", hearts: 2, task: "Pick up Dad's refill · Today", also: ["you", "bill", "sam"]),
        ThankNote(title: "", body: "You got the good pears!! 🍐 Dad already ate two 😂 Thank you for doing the run <3",
                  meta: "Yesterday", from: "you", to: "bill", photo: "photo-groceries", hearts: 3, task: "Weekly grocery run · Mon", also: ["mom"]),
        ThankNote(title: "", meta: "Yesterday", from: "mom", to: "sam",
                  voice: VoiceClip(url: nil, secs: 9, levels: (0..<40).map { i in 0.25 + 0.6 * abs(sin(Double(i) * 0.7)) },
                                   transcript: "Sam, honey, thank you for staying on the phone with him. I actually got some sleep. Love you!"), hearts: 5, task: "Evening call with Dad · Mon"),
        ThankNote(title: "", body: "Chair's in and it's solid 💪 Dad said it's \u{201C}fine\u{201D}, which means he loves it 😄 Thank you Nora!!",
                  meta: "Mon", from: "bill", to: "nora", hearts: 2, task: "Find a shower chair · Sun", also: ["mom"]),
        ThankNote(title: "", body: "Leo!! Grandpa keeps asking when you're coming back to finish the book 📖 Thank you for reading to him, sweetheart 💛",
                  meta: "Sun", from: "you", to: "leo", hearts: 6, task: "Keep Dad company · Sun", also: ["mom", "bill"]),
    ]
}

struct VoiceClip: Equatable {
    var url: URL?             // nil when the mic wasn't available and the clip is pretend
    var secs: Double
    var levels: [CGFloat]
    var transcript: String?

    func bars(_ n: Int) -> [CGFloat] {
        guard !levels.isEmpty else { return Array(repeating: 0.2, count: n) }
        return (0..<n).map { i in
            let a = i * levels.count / n, b = max(a + 1, (i + 1) * levels.count / n)
            let s = levels[a..<min(b, levels.count)]
            return s.reduce(0, +) / CGFloat(max(1, s.count))
        }
    }
}

func clock(_ s: Double) -> String { let t = Int(s.rounded()); return "\(t / 60):" + String(format: "%02d", t % 60) }

// MARK: - Recording

@MainActor @Observable
final class VoiceRecorder {
    var on = false
    var secs: Double = 0
    var levels: [CGFloat] = []
    var clip: VoiceClip?
    let cap = 60.0

    @ObservationIgnored private var rec: AVAudioRecorder?
    @ObservationIgnored private var url: URL?
    @ObservationIgnored private var loop: Task<Void, Never>?

    func start() {
        levels = []; secs = 0; clip = nil; rec = nil; url = nil
        on = true
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(80))
                self?.tick()
            }
        }
        // The waveform starts at once; the real mic joins when permission is there.
        if AVAudioApplication.shared.recordPermission == .granted { begin() }
        else {
            Task { [weak self] in
                if await AVAudioApplication.requestRecordPermission(), let self, self.on, self.secs < 2 { self.begin() }
            }
        }
    }

    private func begin() {
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try s.setActive(true)
            let u = FileManager.default.temporaryDirectory.appendingPathComponent("thanks-\(UUID().uuidString).m4a")
            let r = try AVAudioRecorder(url: u, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ])
            r.isMeteringEnabled = true
            if r.record() { rec = r; url = u }
        } catch {}
    }

    private func tick() {
        guard on else { return }
        secs += 0.08
        let lv: CGFloat
        if let r = rec {
            r.updateMeters()
            lv = CGFloat(max(0.08, min(1, (r.averagePower(forChannel: 0) + 50) / 45)))
        } else {
            lv = .random(in: 0.15...0.85)
        }
        withAnimation(.linear(duration: 0.08)) { levels.append(lv) }
        if secs >= cap { stop() }
    }

    func stop() {
        guard on else { return }
        loop?.cancel(); loop = nil
        rec?.stop(); rec = nil
        on = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        let u = url
        clip = VoiceClip(url: u, secs: max(1, secs), levels: levels)
        if let u {
            Task { [weak self] in
                if let t = await Self.transcribe(u), !t.isEmpty, self?.clip?.url == u {
                    withAnimation(.snappy) { self?.clip?.transcript = t }
                }
            }
        }
    }

    func discard() { if on { stop() }; withAnimation(.snappy) { clip = nil; levels = [] } }

    // Runs off the main actor because the speech callbacks come in on their own thread.
    nonisolated private static func transcribe(_ u: URL) async -> String? {
        let ok = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
        guard ok, let r = SFSpeechRecognizer(locale: Locale(identifier: "en-US")), r.isAvailable else { return nil }
        let req = SFSpeechURLRecognitionRequest(url: u)
        req.shouldReportPartialResults = false
        let once = Once()
        let text: String? = await withCheckedContinuation { c in
            r.recognitionTask(with: req) { res, err in
                if let res, res.isFinal { once.run { c.resume(returning: res.bestTranscription.formattedString) } }
                else if err != nil { once.run { c.resume(returning: nil) } }
            }
        }
        _ = r
        return text
    }
}

private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func run(_ f: () -> Void) {
        lock.lock(); defer { lock.unlock() }
        guard !done else { return }
        done = true; f()
    }
}

// MARK: - Playback

@MainActor @Observable
final class ClipPlayer {
    var playing = false
    var progress: Double = 0
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var loop: Task<Void, Never>?

    func toggle(_ c: VoiceClip) {
        if playing { stop(); return }
        player = nil
        if let u = c.url {
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            try? AVAudioSession.sharedInstance().setActive(true)
            if let p = try? AVAudioPlayer(contentsOf: u) { p.play(); player = p }
        }
        playing = true; progress = 0
        let start = Date.now
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(40))
                guard let self else { return }
                if let p = self.player {
                    self.progress = p.duration > 0 ? p.currentTime / p.duration : 1
                    if !p.isPlaying { self.progress = 1; self.stop(); return }
                } else {
                    self.progress = min(1, Date.now.timeIntervalSince(start) / c.secs)
                    if self.progress >= 1 { self.stop(); return }
                }
            }
        }
    }

    func stop() {
        loop?.cancel(); loop = nil
        player?.stop(); player = nil
        playing = false
        withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
    }
}

struct Waveform: View {
    var bars: [CGFloat]
    var progress: Double = 1
    var on: Color = .shoalBlue
    var off: Color = Color.shoalBlue.opacity(0.28)
    var body: some View {
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(Array(bars.enumerated()), id: \.offset) { i, b in
                Capsule()
                    .fill(Double(i) / Double(max(1, bars.count)) < progress ? on : off)
                    .frame(width: 3, height: max(4, b * 30))
            }
        }
        .frame(height: 32)
    }
}

struct VoicePill: View {
    var clip: VoiceClip
    var showTranscript = true
    @State private var player = ClipPlayer()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Button { player.toggle(clip) } label: {
                    Image(systemName: player.playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 40, height: 40).background(Color.shoalBlue, in: .circle)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(Pressable())
                .accessibilityLabel(player.playing ? "Pause voice note" : "Play voice note")
                Waveform(bars: clip.bars(28), progress: player.playing ? player.progress : 1)
                Spacer(minLength: 0)
                Text(clock(player.playing ? clip.secs * player.progress : clip.secs))
                    .font(.app(13.5, .semibold)).monospacedDigit().foregroundStyle(Color.muted)
            }
            .padding(.leading, 6).padding(.trailing, 14).padding(.vertical, 6)
            .background(Color.shoalBlue.opacity(0.08), in: .capsule)
            if showTranscript, let t = clip.transcript {
                Text("“\(t)”").font(.app(14.5)).italic().foregroundStyle(Color.muted)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6)
                    .transition(.opacity)
            }
        }
        .onDisappear { player.stop() }
    }
}

// A photo cropped to fill a fixed-height frame without widening its parent.
struct PhotoFill: View {
    var image: Image
    var height: CGFloat
    var radius: CGFloat = 16
    var body: some View {
        Color.clear.frame(maxWidth: .infinity).frame(height: height)
            .overlay { image.resizable().scaledToFill() }
            .clipShape(.rect(cornerRadius: radius))
    }
}

// MARK: - Camera

struct CameraPicker: UIViewControllerRepresentable {
    var done: (UIImage?) -> Void
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.delegate = context.coordinator
        return c
    }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) }
    }
}

// MARK: - The flow

struct ThankFlow: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    enum Step { case camera, compose, sent }

    @State private var step = Step.camera
    @State private var photo: UIImage?
    private let still = UIImage(named: "photo-groceries")
    @State private var who: String
    @State private var text = ""
    @State private var rec = VoiceRecorder()
    @State private var pick: PhotosPickerItem?
    @State private var flash = false
    @State private var sentNote: ThankNote?
    @FocusState private var typing: Bool

    init(to: String = "nora") { _who = State(initialValue: to) }

    private var hasCamera: Bool {
        #if targetEnvironment(simulator)
        false   // the simulator's camera is a flat gray picture
        #else
        UIImagePickerController.isSourceTypeAvailable(.camera)
        #endif
    }

    var body: some View {
        ZStack {
            switch step {
            case .camera:
                if hasCamera {
                    CameraPicker { img in
                        if let img { photo = img }
                        if photo == nil { dismiss() } else { withAnimation(.snappy) { step = .compose } }
                    }
                    .ignoresSafeArea()
                } else {
                    viewfinder.transition(.opacity)
                }
            case .compose: compose.transition(.move(edge: .trailing).combined(with: .opacity))
            case .sent: sent.transition(.opacity)
            }
        }
        .animation(.snappy, value: step)
        .onDisappear { rec.discard() }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let d = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: d) {
                    photo = img; step = .compose
                }
                pick = nil
            }
        }
    }

    // MARK: Camera (simulator)

    private var viewfinder: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { if photo == nil { dismiss() } else { step = .compose } } label: {
                        Image(systemName: "xmark").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Close camera")
                    Spacer()
                    Image(systemName: "bolt.slash.fill").font(.system(size: 17)).frame(width: 44, height: 44)
                }
                .foregroundStyle(.white).padding(.horizontal, 12)

                Color.clear
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .overlay { if let still { Image(uiImage: still).resizable().scaledToFill() } }
                    .clipped()
                    .overlay { grid }
                    .overlay { Color.white.opacity(flash ? 1 : 0) }
                .padding(.top, 6)

                Spacer(minLength: 10)
                Text("PHOTO").font(.system(size: 13, weight: .semibold)).tracking(1).foregroundStyle(Color(hex: 0xffd60a))
                HStack {
                    PhotosPicker(selection: $pick, matching: .images) {
                        Image(systemName: "photo.on.rectangle").font(.system(size: 18)).foregroundStyle(.white)
                            .frame(width: 46, height: 46).background(Color.white.opacity(0.16), in: .rect(cornerRadius: 10))
                    }
                    .accessibilityLabel("Choose from Photos")
                    Spacer()
                    Button(action: shoot) {
                        ZStack {
                            Circle().strokeBorder(.white, lineWidth: 4).frame(width: 78, height: 78)
                            Circle().fill(.white).frame(width: 64, height: 64)
                        }
                    }
                    .buttonStyle(Pressable())
                    .accessibilityLabel("Take photo")
                    Spacer()
                    Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 18)).foregroundStyle(.white)
                        .frame(width: 46, height: 46).background(Color.white.opacity(0.16), in: .circle)
                }
                .padding(.horizontal, 32).padding(.top, 14).padding(.bottom, 24)
            }
        }
    }

    private var grid: some View {
        GeometryReader { g in
            Path { p in
                for i in 1...2 {
                    let x = g.size.width * CGFloat(i) / 3, y = g.size.height * CGFloat(i) / 3
                    p.move(to: .init(x: x, y: 0)); p.addLine(to: .init(x: x, y: g.size.height))
                    p.move(to: .init(x: 0, y: y)); p.addLine(to: .init(x: g.size.width, y: y))
                }
            }
            .stroke(.white.opacity(0.3), lineWidth: 0.5)
        }
    }

    private func shoot() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.easeOut(duration: 0.08)) { flash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.easeOut(duration: 0.3)) { flash = false }
            photo = still
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { step = .compose }
        }
    }

    // MARK: Compose

    private var people: [Person] {
        let order: [Tier] = [.trusted, .main, .kid]
        return store.people.filter { $0.id != "you" }
            .sorted { (order.firstIndex(of: $0.tier) ?? 9) < (order.firstIndex(of: $1.tier) ?? 9) }
    }

    private var compose: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Button { rec.discard(); dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.ink)
                            .frame(width: 40, height: 40).background(.white.opacity(0.7), in: .circle)
                    }
                    .accessibilityLabel("Cancel")
                    Spacer()
                }
                Text("Say thank you").font(.title(32)).foregroundStyle(Color.navy)

                if let photo {
                    PhotoFill(image: Image(uiImage: photo), height: 300, radius: 20)
                        .overlay(alignment: .topTrailing) {
                            Button { rec.stop(); step = .camera } label: {
                                Label("Retake", systemImage: "camera.fill").font(.app(13, .semibold)).foregroundStyle(Color.ink)
                                    .padding(.horizontal, 12).frame(height: 32).background(.white.opacity(0.9), in: .capsule)
                            }
                            .padding(10)
                        }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("To").font(.app(14, .semibold)).foregroundStyle(Color.muted)
                    ScrollView(.horizontal) {
                        HStack(spacing: 14) {
                            ForEach(people) { p in
                                Button { withAnimation(.snappy) { who = p.id } } label: {
                                    VStack(spacing: 6) {
                                        Avatar(p: p, size: 52)
                                            .overlay(Circle().strokeBorder(Color.shoalBlue, lineWidth: who == p.id ? 3 : 0).padding(-3))
                                        Text(p.name).font(.app(13, who == p.id ? .semibold : .regular)).foregroundStyle(Color.ink)
                                    }
                                }
                            }
                        }
                        .padding(6)
                    }
                    .scrollIndicators(.hidden)
                }

                voice

                TextField("Add a few words", text: $text, axis: .vertical)
                    .font(.app(16)).lineLimit(2...5).focused($typing).padding(14)
                    .background(.white.opacity(0.75), in: .rect(cornerRadius: 14))

                Button("Send to \(store.name(who))", action: send)
                    .buttonStyle(PrimaryButton())
                    .disabled(rec.on)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppBackground().ignoresSafeArea())
    }

    @ViewBuilder private var voice: some View {
        if let c = rec.clip {
            HStack(spacing: 10) {
                VoicePill(clip: c)
                Button { rec.discard() } label: {
                    Image(systemName: "trash").font(.system(size: 16)).foregroundStyle(Color.muted).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Delete voice note")
            }
            .transition(.scale(scale: 0.95).combined(with: .opacity))
        } else if rec.on {
            HStack(spacing: 14) {
                Button { withAnimation(.snappy) { rec.stop() } } label: {
                    RoundedRectangle(cornerRadius: 4).fill(.white).frame(width: 16, height: 16)
                        .frame(width: 52, height: 52).background(Color(hex: 0xe0453a), in: .circle)
                }
                .buttonStyle(Pressable())
                .accessibilityLabel("Stop recording")
                Waveform(bars: Array(rec.levels.suffix(30)), on: Color(hex: 0xe0453a))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text(clock(rec.secs)).font(.app(15, .semibold)).monospacedDigit().foregroundStyle(Color.ink)
            }
            .glassCard(padding: 12)
            .transition(.opacity)
        } else {
            Button { withAnimation(.snappy) { rec.start() } } label: {
                HStack(spacing: 14) {
                    Image(systemName: "mic.fill").font(.system(size: 20)).foregroundStyle(.white)
                        .frame(width: 52, height: 52).background(Color.shoalBlue, in: .circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Add a voice note").font(.app(16, .semibold)).foregroundStyle(Color.ink)
                        Text("Up to a minute").font(.meta).foregroundStyle(Color.muted)
                    }
                    Spacer()
                }
                .glassCard(padding: 12)
            }
            .buttonStyle(Pressable())
        }
    }

    private func send() {
        typing = false
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let n = ThankNote(title: "", body: t.isEmpty ? nil : t, meta: "Now",
                          from: "you", to: who, image: photo, voice: rec.clip)
        withAnimation(.snappy) { store.thankNotes.insert(n, at: 0) }
        sentNote = n
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        step = .sent
    }

    // MARK: Sent

    private var sent: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack(alignment: .bottomTrailing) {
                if let photo {
                    Color.clear.frame(width: 200, height: 240).overlay { Image(uiImage: photo).resizable().scaledToFill() }.clipShape(.rect(cornerRadius: 14))
                        .padding(8).background(.white, in: .rect(cornerRadius: 18))
                        .shadow(color: Color.navy.opacity(0.15), radius: 14, y: 8)
                        .rotationEffect(.degrees(-4))
                }
                Avatar(p: store.person(who), size: 56)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                    .offset(x: 18, y: 14)
            }
            .padding(.bottom, 14)
            Text("Sent to \(store.name(who))").font(.title(30)).foregroundStyle(Color.navy)
            if let v = sentNote?.voice {
                Label("Voice note · \(clock(v.secs))", systemImage: "waveform").font(.app(15)).foregroundStyle(Color.muted)
            }
            Spacer()
            VStack(spacing: 6) {
                if who == "nora" {
                    Button("See it as Nora") {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { store.role = .trusted }
                    }
                    .buttonStyle(PrimaryButton())
                }
                Button("Done") { dismiss() }
                    .font(.app(16, .semibold)).foregroundStyle(Color.shoalBlue).frame(maxWidth: .infinity).frame(height: 48)
            }
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity)
        .background(AppBackground().ignoresSafeArea())
    }
}
