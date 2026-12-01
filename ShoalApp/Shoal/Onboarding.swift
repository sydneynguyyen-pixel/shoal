import SwiftUI
import MessageUI

// First open: logo splash → sign in (phone, Google, Facebook) → text code → intro to Shoal →
// welcome → about them → who's helping → stone colors. Then Home, with a checklist for the rest.
struct FirstOpenView: View {
    @Environment(Store.self) private var store

    var body: some View {
        ZStack {
            AppBackground()
            Group {
                switch store.first {
                case .splash: SplashView()
                case .signin: SignInView()
                case .verify: VerifyView()
                case .intro: IntroView()
                case .welcome: WelcomeView()
                case .about: AboutView()
                case .people: InvitePeopleView()
                case .tasks: OnboardTasksView()
                case .calendar: OnboardCalendarView()
                case .kit: KitSetupView()
                case .plan: OnboardPlanView()
                case .colors: ColorsStepView()
                case .pebble: PebbleSetupView()
                }
            }
            .id(store.first)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
        }
        .overlay(alignment: .top) {
            if let t = store.toast { ToastView(text: t).padding(.top, 4) }
        }
    }
}

extension Store {
    func step(_ s: FirstStage) { withAnimation(.smooth(duration: 0.4)) { first = s } }
    func signedIn(_ msg: String) { step(.intro); say(msg) }
    // Done with onboarding: the app, with the setup checklist on Home.
    func finishOnboarding(_ msg: String) {
        if lovedName.trimmingCharacters(in: .whitespaces) != LOVED {
            LOVED = lovedName.trimmingCharacters(in: .whitespaces)
        }
        setup = []
        tab = 0
        withAnimation(.smooth(duration: 0.45)) { onboarded = true }
        say(msg)
    }
    func skipToApp() {
        LOVED = "Dad"; lovedName = "Dad"
        loadDemo()
        tab = 0
        if kit == nil { kit = true }   // the sample family shows the physical kit too, as on the web
        withAnimation(.smooth(duration: 0.45)) { onboarded = true }
        say("Skipped onboarding")
    }
}

// MARK: - Splash

struct SplashView: View {
    @Environment(Store.self) private var store
    @State private var word = false
    var body: some View {
        VStack(spacing: 14) {
            ShoalMark(s: 104, assemble: true)
            Text("shoal").font(.title(52)).tracking(-0.02 * 52).foregroundStyle(Color(hex: 0x0F4C93))
                .opacity(word ? 1 : 0).offset(y: word ? 0 : 8)
            Text("Share caregiving with your family").font(.body15).foregroundStyle(Color.navy.opacity(0.7))
                .opacity(word ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                RadialGradient(colors: [.white, Color(hex: 0xf3f8ff), Color(hex: 0xe6f0ff)], center: .center, startRadius: 0, endRadius: 520)
                BrandRings(layout: .splash).opacity(word ? 0.55 : 0)
            }
            .ignoresSafeArea()
        }
        .contentShape(.rect)
        .onTapGesture { store.step(.signin) }
        .task {
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.easeOut(duration: 0.6)) { word = true }
            try? await Task.sleep(for: .seconds(2.5))
            if store.first == .splash { store.step(.signin) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Brand rings

// Soft, blurred rings in the brand blues with a cream glow, drifting slowly behind the splash and sign-in.
struct BrandRings: View {
    enum Layout { case splash, signin }
    var layout: Layout
    @State private var drift = false

    var body: some View {
        let big = layout == .splash
        ZStack(alignment: .topLeading) {
            cream(big ? 296 : 240).offset(x: big ? -60 : 70, y: big ? 40 : 120)
            // Web sizes: 292 box, r111, 38 wide; 252, r93, 34; 212, r75, 30. Sign-in uses smaller boxes.
            ring(292, 111, 38, to: big ? 292 : 230, 0x418EF3, 0.9).offset(x: big ? 170 : 210, y: big ? -40 : -30).modifier(Drift(on: drift, d: 7, x: 8, y: -10))
            ring(252, 93, 34, to: big ? 252 : 190, 0x0F4C93, 0.75).offset(x: big ? -90 : -70, y: big ? 470 : 120).modifier(Drift(on: drift, d: 8, x: -8, y: 8))
            ring(212, 75, 30, to: big ? 212 : 150, 0x82DAFF, 0.9).offset(x: big ? 230 : 290, y: big ? 600 : 150).modifier(Drift(on: drift, d: 6, x: 6, y: 10))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { drift = true }
        .accessibilityHidden(true)
    }

    private func ring(_ box0: CGFloat, _ r: CGFloat, _ w: CGFloat, to box: CGFloat, _ hex: UInt32, _ o: Double) -> some View {
        let k = box / box0
        return Circle().stroke(Color(hex: hex, o), lineWidth: w * k)
            .frame(width: r * 2 * k, height: r * 2 * k)
            .blur(radius: 8)
            .frame(width: box, height: box)
    }

    private func cream(_ box: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(stops: [.init(color: Color(hex: 0xF1EBCF, 0.9), location: 0), .init(color: Color(hex: 0xF1EBCF, 0), location: 0.68)],
                                 center: .center, startRadius: 0, endRadius: box / 2))
            .frame(width: box, height: box).blur(radius: 9)
    }

    private struct Drift: ViewModifier {
        var on: Bool; var d: Double; var x: CGFloat; var y: CGFloat
        func body(content: Content) -> some View {
            content.offset(x: on ? x : 0, y: on ? y : 0)
                .animation(.easeInOut(duration: d).repeatForever(autoreverses: true), value: on)
        }
    }
}

// MARK: - Sign in

func fmtPhone(_ d: String) -> String {
    let c = Array(d)
    if c.count < 4 { return d }
    if c.count < 7 { return "(\(String(c[0..<3]))) \(String(c[3...]))" }
    return "(\(String(c[0..<3]))) \(String(c[3..<6]))-\(String(c[6...]))"
}

/// A phone field that formats as you type, "(408) 555-1234". It edits the text itself on every keystroke,
/// so fast typing never loses digits the way reformatting a SwiftUI TextField after the fact can.
struct PhoneField: UIViewRepresentable {
    @Binding var digits: String
    @Binding var focused: Bool

    func makeUIView(context: Context) -> UITextField {
        let t = UITextField()
        t.placeholder = "(555) 123-4567"
        t.keyboardType = .numberPad
        t.textContentType = .telephoneNumber
        t.font = .systemFont(ofSize: 17)
        t.textColor = UIColor(Color.ink)
        t.delegate = context.coordinator
        t.setContentHuggingPriority(.defaultLow, for: .horizontal)
        t.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        t.text = fmtPhone(digits)
        // The number pad has no return key, so give it a Done button to put the keyboard away.
        let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        bar.items = [UIBarButtonItem(systemItem: .flexibleSpace),
                     UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak t] _ in t?.resignFirstResponder() })]
        bar.sizeToFit()
        t.inputAccessoryView = bar
        return t
    }

    func updateUIView(_ t: UITextField, context: Context) {
        context.coordinator.parent = self
        if t.text != fmtPhone(digits) { t.text = fmtPhone(digits) }
        if !focused, t.isFirstResponder { DispatchQueue.main.async { t.resignFirstResponder() } }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: PhoneField
        init(_ p: PhoneField) { parent = p }

        func textField(_ t: UITextField, shouldChangeCharactersIn range: NSRange, replacementString s: String) -> Bool {
            let old = t.text ?? ""
            guard let r = Range(range, in: old) else { return false }
            var head = old[..<r.lowerBound].filter(\.isNumber)
            let tail = old[r.upperBound...].filter(\.isNumber)
            // Backspacing over "(", ")", " " or "-" removes the digit before it.
            if s.isEmpty, range.length > 0, old[r].allSatisfy({ !$0.isNumber }), !head.isEmpty { head.removeLast() }
            var d = head + s.filter(\.isNumber) + tail
            if d.count == 11, d.hasPrefix("1") { d.removeFirst() }
            d = String(d.prefix(10))
            let caretDigits = min(d.count, head.count + s.filter(\.isNumber).count)
            let f = fmtPhone(d)
            t.text = f
            // Put the caret after the same number of digits it was after.
            var seen = 0, off = 0
            for ch in f { if seen == caretDigits { break }; if ch.isNumber { seen += 1 }; off += 1 }
            if let pos = t.position(from: t.beginningOfDocument, offset: off) { t.selectedTextRange = t.textRange(from: pos, to: pos) }
            parent.digits = d
            return false
        }
        func textFieldDidBeginEditing(_ t: UITextField) { parent.focused = true }
        func textFieldDidEndEditing(_ t: UITextField) { parent.focused = false }
    }
}

struct SignInView: View {
    @Environment(Store.self) private var store
    @State private var via: String?
    @State private var focus = false

    var body: some View {
        let ready = store.phone.count == 10
        GeometryReader { g in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Spacer(minLength: 30)
                Lockup(size: 48).frame(maxWidth: .infinity).padding(.bottom, 28)
                Text("Sign in to get started").font(.title(30)).foregroundStyle(Color.navy)
                Text("We'll text you a code. No password.").font(.body15).foregroundStyle(Color.muted)
                HStack(spacing: 10) {
                    Text("🇺🇸 +1").font(.app(16, .medium)).foregroundStyle(Color.ink)
                    Divider().frame(height: 22)
                    PhoneField(digits: Bindable(store).phone, focused: $focus)
                        .frame(height: 54).accessibilityLabel("Phone number")
                }
                .padding(.horizontal, 16).frame(height: 54)
                .background(.white, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(focus ? Color.shoalBlue : Color(hex: 0xdde1e6), lineWidth: focus ? 1.5 : 1))
                Button("Text me a code") { focus = false; store.step(.verify) }
                    .buttonStyle(PrimaryButton(enabled: ready)).disabled(!ready)
                Spacer(minLength: 30)
                HStack { line; Text("or").font(.meta).foregroundStyle(Color.muted); line }.padding(.vertical, 4)
                social("Google") {
                    Text("G").font(.app(17, .bold)).foregroundStyle(LinearGradient(colors: [Color(hex: 0xEA4335), Color(hex: 0xFBBC05), Color(hex: 0x34A853), Color(hex: 0x4285F4)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                social("Facebook") {
                    Text("f").font(.app(15, .bold)).foregroundStyle(.white).frame(width: 20, height: 20).background(Color(hex: 0x1877F2), in: .circle)
                }
                Text("By continuing, you agree to the Terms and Privacy Policy.")
                    .font(.app(12)).foregroundStyle(Color.muted).padding(.top, 6)
                Button("Skip sign-in (testing) →") { store.signedIn("Skipped sign-in") }
                    .font(.app(13, .semibold)).foregroundStyle(Color.muted).frame(maxWidth: .infinity).padding(.top, 4)
            }
            .padding(.horizontal, 24).padding(.bottom, 16)
            .frame(minHeight: g.size.height)
        }
        .scrollDismissesKeyboard(.interactively)
        }
        .background(alignment: .top) {
            BrandRings(layout: .signin)
                .frame(height: 262 + 60).opacity(0.5)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.55), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    private var line: some View { Rectangle().fill(Color(hex: 0xdde1e6)).frame(height: 1) }

    private func social<I: View>(_ name: String, @ViewBuilder icon: () -> I) -> some View {
        Button {
            via = name
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                if store.first == .signin { store.signedIn("Signed in with \(name)") }
            }
        } label: {
            HStack(spacing: 10) {
                if via == name { ProgressView().controlSize(.small); Text("Connecting…") } else { icon(); Text("Continue with \(name)") }
            }
            .font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(.white, in: .capsule).overlay(Capsule().strokeBorder(Color(hex: 0xdde1e6)))
        }
        .buttonStyle(Pressable())
        .disabled(via != nil)
    }
}

// MARK: - Text code

struct VerifyView: View {
    @Environment(Store.self) private var store
    @State private var code = ""
    @State private var sentAt = Date.now
    @State private var sms = false
    @State private var checking = false
    @FocusState private var focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { store.step(.signin) } label: { Label("Back", systemImage: "chevron.left").font(.app(16, .medium)) }
                .padding(.top, 8)
            Eyebrow(text: "Verify your number").padding(.top, 14)
            Text("Enter the 6-digit code").font(.title(30)).foregroundStyle(Color.navy)
            HStack(spacing: 4) {
                Text("Sent to +1 \(fmtPhone(store.phone)).").foregroundStyle(Color.muted)
                Button("Change number") { store.step(.signin) }.fontWeight(.semibold)
            }
            .font(.body15)
            ZStack {
                TextField("", text: $code)
                    .keyboardType(.numberPad).textContentType(.oneTimeCode).focused($focus)
                    .foregroundStyle(.clear).tint(.clear).accessibilityLabel("6-digit code")
                    .onChange(of: code) {
                        code = String(code.filter(\.isNumber).prefix(6))
                        if code.count == 6 { entered() }
                    }
                    .disabled(checking)
                HStack(spacing: 8) {
                    ForEach(0..<6, id: \.self) { i in
                        let ch = Array(code)
                        Text(i < ch.count ? String(ch[i]) : "")
                            .font(.title(24)).tracking(-0.02 * 24).foregroundStyle(Color.navy)
                            .frame(maxWidth: .infinity).frame(height: 56)
                            .background(.white, in: .rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(checking ? Color(hex: 0x3a9a5b) : i == ch.count && focus ? Color.shoalBlue : Color(hex: 0xdde1e6), lineWidth: i == ch.count || checking ? 1.5 : 1))
                    }
                }
                .allowsHitTesting(false)
            }
            .contentShape(.rect)
            .onTapGesture { focus = true }
            .padding(.top, 6)
            Group {
                if checking {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Checking the code…") }
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        let left = max(0, 30 - Int(ctx.date.timeIntervalSince(sentAt)))
                        if left > 0 {
                            Text("No text yet? You can resend in 0:\(String(format: "%02d", left))")
                        } else {
                            HStack(spacing: 4) {
                                Text("No text yet?")
                                Button("Resend code") { resend() }.fontWeight(.semibold)
                            }
                        }
                    }
                }
            }
            .font(.meta).foregroundStyle(Color.muted)
            Text("Prototype: any 6 digits work, or tap the text that comes in.").font(.app(12)).foregroundStyle(Color.muted)
                .frame(maxWidth: .infinity).padding(.top, 10)
            Spacer()
        }
        .padding(.horizontal, 24)
        .overlay(alignment: .top) {
            if sms {
                Button { code = "482913" } label: {
                    HStack(alignment: .top, spacing: 10) {
                        ShoalMark(s: 22).padding(6).background(.white, in: .rect(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack { Text("Messages").font(.app(13, .semibold)); Spacer(); Text("now").font(.app(12)).foregroundStyle(.secondary) }
                            Text("Your Shoal code is 482913. Don't share it with anyone.").font(.app(14)).multilineTextAlignment(.leading)
                        }
                    }
                    .foregroundStyle(Color.ink)
                    .padding(12)
                    .background(.regularMaterial, in: .rect(cornerRadius: 22))
                    .shadow(color: .black.opacity(0.15), radius: 14, y: 8)
                    .padding(.horizontal, 10)
                }
                .buttonStyle(Pressable())
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityLabel("Text message with your code")
            }
        }
        .onAppear { focus = true }
        .task(id: sentAt) { await textArrives() }
    }

    private func textArrives() async {
        try? await Task.sleep(for: .seconds(1.4))
        guard !checking else { return }
        withAnimation(.spring(duration: 0.5)) { sms = true }
        try? await Task.sleep(for: .seconds(7))
        withAnimation(.easeIn(duration: 0.3)) { sms = false }
    }

    private func resend() {
        withAnimation { sms = false }
        sentAt = .now
        store.say("New code sent")
    }

    private func entered() {
        guard !checking else { return }
        focus = false
        withAnimation { sms = false; checking = true }
        Task {
            try? await Task.sleep(for: .seconds(1.1))
            if store.first == .verify { store.signedIn("Number verified") }
        }
    }
}

// MARK: - Intro

struct IntroView: View {
    @Environment(Store.self) private var store
    @State private var i = 0
    private let n = 5

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Lockup(size: 24)
                Spacer()
                if i < n - 1 { Button("Skip") { store.step(.welcome) }.font(.app(14, .medium)).foregroundStyle(Color.muted) }
            }
            .frame(height: 44).padding(.horizontal, 24)
            TabView(selection: $i) {
                slide(0, "Welcome to Shoal", "Share caregiving with your family",
                      "One shared list for caring for someone.") { circle }
                slide(1, "Tasks", "Each task is a stone",
                      "Every task gets a stone. Its color shows where it stands.") { stones }
                slide(2, "Your family", "Each person has a jar",
                      "Your jar holds your tasks. See who has room.") { jars }
                slide(3, "At home", "Real stones light up at home",
                      "Real stones glow at home, so anyone can check without a phone.") { hold }
                slide(4, "Privacy and security", "Your family's info stays private",
                      "Used only to run your plan. Never sold.") { privacy }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            VStack(spacing: 18) {
                HStack(spacing: 8) {
                    ForEach(0..<n, id: \.self) { k in
                        Button { withAnimation { i = k } } label: {
                            Capsule().fill(k == i ? Color.shoalBlue : Color(hex: 0xc8d3e0)).frame(width: k == i ? 22 : 7, height: 7)
                        }
                        .buttonStyle(.plain).accessibilityLabel("Slide \(k + 1)")
                    }
                }
                Button(i == n - 1 ? "Set up your family's plan" : "Next") {
                    if i < n - 1 { withAnimation { i += 1 } } else { store.step(.welcome) }
                }
                .buttonStyle(PrimaryButton())
            }
            .padding(.horizontal, 24).padding(.bottom, 16)
        }
    }

    private func slide<V: View>(_ k: Int, _ eyebrow: String, _ title: String, _ sub: String, @ViewBuilder visual: () -> V) -> some View {
        VStack(spacing: 10) {
            visual().frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(title).font(.title(32)).foregroundStyle(Color.navy).fixedSize(horizontal: false, vertical: true)
            Text(sub).font(.body15).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center).padding(.bottom, 24)
        .padding(.horizontal, 24)
        .tag(k)
    }

    // The family around the mark, each avatar floating on its own beat.
    private var circle: some View {
        ZStack {
            ShoalMark(s: 72)
                .shadow(color: Color(hex: 0x0F4C93, 0.18), radius: 8, y: 6)
                .phaseAnimator([false, true]) { v, up in v.offset(y: up ? -8 : 0).rotationEffect(.degrees(up ? 6 : 0)) }
                    animation: { _ in .easeInOut(duration: 2.5) }
            orb(0x2f7fe0, "You", 0).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.top, 30)
            orb(0xe58a4e, "Sister", 1).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(.top, 10)
            orb(0x3fa56b, "Brother", 2).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(.trailing, 10)
            orb(0x9a6ad6, "Neighbor", 3).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(.leading, 16).padding(.bottom, 10)
        }
        .frame(width: 280, height: 280)
    }

    // A drawn, colored person (no real photos before anyone has joined).
    private func orb(_ hue: UInt32, _ name: String, _ k: Int) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(LinearGradient(colors: [Color(hex: hue, 0.35), Color(hex: hue, 0.6)], startPoint: .top, endPoint: .bottom))
                Circle().fill(Color(hex: hue)).frame(width: 22, height: 22).offset(y: -8)
                Ellipse().fill(Color(hex: hue)).frame(width: 44, height: 30).offset(y: 22)
            }
            .frame(width: 58, height: 58).clipShape(.circle)
                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                .shadow(color: Color(hex: 0x21262e, 0.1), radius: 10, y: 6)
            Text(name).font(.app(12.5, .semibold)).foregroundStyle(Color.ink)
                .padding(.horizontal, 9).padding(.vertical, 2)
                .background(.white.opacity(0.9), in: .rect(cornerRadius: 10))
                .shadow(color: Color(hex: 0x21262e, 0.06), radius: 4, y: 2)
        }
        .modifier(Floaty(phase: k))
    }

    // Four stones scattered down the slide, each with a small tag under it.
    private var stones: some View {
        GeometryReader { g in
            let rows: [(StoneState, String, CGFloat, CGFloat, Bool)] = [
                (.urgent, "Refill prescription · urgent", 12, 26, false), (.progress, "Drive to PT · Bill is doing it", 4, 92, true),
                (.open, "Weekly groceries · open", 30, 196, false), (.done, "Call hospice · done", 34, 262, true),
            ]
            ZStack(alignment: .topLeading) {
                ForEach(Array(rows.enumerated()), id: \.offset) { k, r in
                    VStack(spacing: 14) {
                        Stone(state: r.0, w: .large, base: 74)
                        HStack(spacing: 6) {
                            dot(r.0)
                            Text(r.1).font(.app(11.5, .semibold)).foregroundStyle(Color.ink).fixedSize()
                        }
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.white.opacity(0.9), in: .rect(cornerRadius: 12))
                        .shadow(color: Color(hex: 0x21262e, 0.06), radius: 4, y: 2)
                    }
                    .modifier(Floaty(phase: k))
                    .frame(width: g.size.width - r.2, alignment: r.4 ? .trailing : .leading)
                    .offset(x: r.4 ? 0 : r.2, y: r.3)
                }
            }
        }
    }

    private func dot(_ st: StoneState) -> some View {
        let c: Color = st == .done ? Color(hex: 0xd2d2d2) : st == .open ? .white : Color(hex: store.colors.hue(st).mid)
        return Circle().fill(c).frame(width: 7, height: 7)
            .overlay(Circle().strokeBorder(st == .open ? Color(hex: 0xc9ced6) : .clear, lineWidth: 1))
    }

    private var jars: some View {
        VStack(spacing: -4) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array([("You", ["done", "done*", "progress", "open*", "urgent"]),
                               ("Nora", ["done", "done", "done*", "progress*", "progress", "open"]),
                               ("Bill", ["done*", "progress", "open"])].enumerated()), id: \.offset) { _, j in
                    VStack(spacing: 6) {
                        SampleJar(states: j.1, width: 90)
                        Text(j.0).font(.app(13, .semibold)).foregroundStyle(Color.ink)
                    }
                }
            }
        }
    }

    private var hold: some View {
        // One kit jar on the counter; its stones change colour as the family works through the week.
        let frames: [[String]] = [
            ["open", "open", "open*", "urgent", "open"],
            ["progress", "open", "open*", "urgent", "progress"],
            ["done", "progress", "progress*", "progress", "progress"],
            ["done", "done", "done*", "done", "progress"],
        ]
        return SampleJar(states: frames[0], width: 190)
            .phaseAnimator([0, 1, 2, 3]) { _, k in SampleJar(states: frames[k], width: 190) } animation: { _ in .easeInOut(duration: 0.9).delay(1.1) }
    }

    private var privacy: some View {
        let rows = [("Only people you invite can see your plan", "Not other users, and not advertisers."),
                    ("Calendars only show when you're busy", "Shoal never sees what your events are."),
                    ("Sign-in uses a code sent to your phone", "No password to guess or steal."),
                    ("You can delete your data anytime", "Your account and plan are removed for good.")]
        return VStack(spacing: 18) {
            Image(systemName: "lock.fill").font(.system(size: 26)).foregroundStyle(Color.shoalBlue)
                .frame(width: 76, height: 76)
                .background(LinearGradient(colors: [Color(hex: 0xd5eaff), Color(hex: 0xa9d2ff)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .circle)
                .background(Circle().fill(Color(hex: 0xc1dfff, 0.35)).padding(-10))
                .background(Circle().fill(Color(hex: 0xc1dfff, 0.18)).padding(-22))
                .modifier(Floaty(phase: 0, d: 2.5))
                .padding(.top, 22)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { k, r in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "checkmark").font(.app(11, .bold)).foregroundStyle(.white)
                            .frame(width: 22, height: 22).background(Color.shoalBlue, in: .circle)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(r.0).font(.app(14, .semibold)).foregroundStyle(Color.ink)
                            Text(r.1).font(.app(12.5)).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) { if k > 0 { Rectangle().fill(Color(hex: 0xe6e9ee)).frame(height: 1).padding(.leading, 34) } }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4)
            .glassCard(padding: 0)
        }
    }
}

// Gentle up-and-down float, offset per item so they don't move in step.
struct Floaty: ViewModifier {
    var phase: Int
    var d: Double = 3
    @State private var up = false
    func body(content: Content) -> some View {
        content.offset(y: up ? -6 : 0)
            .task {
                try? await Task.sleep(for: .seconds(Double(phase) * 0.75))
                withAnimation(.easeInOut(duration: d).repeatForever(autoreverses: true)) { up = true }
            }
    }
}

// MARK: - Welcome

struct WelcomeView: View {
    @Environment(Store.self) private var store
    @State private var shown = false
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)
            ZStack {
                Circle().fill(RadialGradient(colors: [Color.shoalBlue.opacity(0.16), .clear], center: .center, startRadius: 10, endRadius: 190))
                    .frame(width: 380, height: 380)
                HStack(alignment: .bottom, spacing: 12) {
                    ForEach(Array([["done", "done", "open", "progress", "urgent"],
                                   ["done", "open", "open", "progress", "progress", "open"],
                                   ["done", "open", "progress"],
                                   ["done", "open"]].enumerated()), id: \.offset) { i, s in
                        SampleJar(states: s, width: 72)
                            .offset(y: shown ? 0 : 24).opacity(shown ? 1 : 0)
                            .animation(.spring(duration: 0.6).delay(Double(i) * 0.08), value: shown)
                    }
                }
            }
            .frame(height: 260)
            .accessibilityHidden(true)
            VStack(spacing: 10) {
                Text("Let's set up Shoal").font(.title(36)).foregroundStyle(Color.navy)
                Text("The heavy part is now. Every day after is lighter.").font(.body15).foregroundStyle(Color.muted)
            }
            .multilineTextAlignment(.center).padding(.top, 8)
            Spacer(minLength: 20)

            VStack(spacing: 12) {
                Button { store.loadFresh(); store.step(.about) } label: {
                    Text("Get started").font(.app(17, .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 56).background(Color.shoalBlue, in: .capsule)
                }
                .buttonStyle(Pressable())

                Button("Skip onboarding (testing) →") { store.skipToApp() }
                    .font(.app(12, .semibold)).foregroundStyle(Color.muted.opacity(0.8))
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .onAppear { shown = true }
    }
}

// MARK: - Pebble sets it up
// Three questions (or a pasted care plan) → Pebble drafts tasks, the split and stone sizes → one "Looks right?" screen.
struct PebbleSetupView: View {
    @Environment(Store.self) private var store
    @State private var stage = 0          // 0 questions, 1 drafting, 2 review
    @State private var paste = false
    @State private var plan = ""
    @State private var helpers = "Mom, Bill, Sam"
    @State private var shown = 0
    @State private var kit = true
    @FocusState private var focus: Bool

    private let drafting = ["Reading what you told me", "Making the tasks", "Splitting by who has room", "Sizing the stones"]

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 0) {
            HStack {
                Button { if stage == 0 { store.step(.welcome) } else { withAnimation(.snappy) { stage = 0; shown = 0 } } } label: {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).frame(width: 40, height: 40)
                }
                .accessibilityLabel("Back")
                Spacer()
            }
            .padding(.horizontal, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch stage {
                    case 0: questions
                    case 1: draftingView
                    default: review
                    }
                }
                .padding(.horizontal, 22).padding(.bottom, 20)
                .id(stage)
                .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
            .scrollDismissesKeyboard(.interactively)
            footer.padding(.horizontal, 22).padding(.bottom, 12)
        }
    }

    private func bubble(_ t: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image("pebble_think_01").resizable().scaledToFit().frame(width: 40, height: 40)
            Text(t).font(.app(15)).foregroundStyle(Color.ink)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(.white.opacity(0.85), in: .rect(cornerRadius: 18))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var questions: some View {
        @Bindable var store = store
        Text("Tell Pebble a little").font(.title(30)).foregroundStyle(Color.navy)
        if paste {
            bubble("Paste the care plan from hospice. I'll pull out the tasks.")
            TextEditor(text: $plan).font(.app(15)).focused($focus)
                .frame(minHeight: 180).scrollContentBackground(.hidden)
                .glassCard(radius: 18, padding: 12)
                .overlay(alignment: .topLeading) {
                    if plan.isEmpty { Text("Paste here…").font(.app(15)).foregroundStyle(Color.muted).padding(20).allowsHitTesting(false) }
                }
            Button("Answer 3 questions instead") { withAnimation(.snappy) { paste = false } }.font(.app(14.5, .semibold))
        } else {
            question(1, "Who are you caring for?") {
                TextField("Their name", text: $store.lovedName).font(.app(16, .semibold)).focused($focus)
            }
            question(2, "What kind of care does \(store.lovedName.isEmpty ? "they" : store.lovedName) need?") {
                VStack(spacing: 8) {
                    ForEach(CARE_STAGES) { g in
                        let on = store.careStage == g.id
                        Button { withAnimation(.snappy) { store.careStage = g.id } } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(g.t).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                                    Text(g.d).font(.app(13)).foregroundStyle(Color.muted)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22)).foregroundStyle(on ? Color.shoalBlue : Color(hex: 0xc5cfdc))
                            }
                            .padding(.horizontal, 14).padding(.vertical, 11)
                            .background(on ? Color.blueTint : Color.white.opacity(0.6), in: .rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(on ? Color.shoalBlue.opacity(0.5) : .clear, lineWidth: 1.5))
                        }
                        .buttonStyle(Pressable())
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            question(3, "Who's helping?") {
                TextField("Names, with commas", text: $helpers).font(.app(16, .semibold)).focused($focus)
            }
            Button { withAnimation(.snappy) { paste = true } } label: {
                Label("Paste a care plan instead", systemImage: "doc.on.clipboard").font(.app(14.5, .semibold))
            }
        }
    }

    private func question<C: View>(_ n: Int, _ q: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("\(n)").font(.app(12.5, .bold)).foregroundStyle(Color.shoalBlue)
                    .frame(width: 24, height: 24).background(Color.blueTint, in: .circle)
                Text(q).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
            }
            c()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18, padding: 14)
    }

    @ViewBuilder private var draftingView: some View {
        VStack(spacing: 18) {
            Image("pebble_think_01").resizable().scaledToFit().frame(width: 110, height: 110)
                .phaseAnimator([0, -8]) { v, y in v.offset(y: y) } animation: { _ in .easeInOut(duration: 0.8) }
                .padding(.top, 50)
            Text("Pebble is drafting").font(.title(26)).foregroundStyle(Color.navy)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(drafting.enumerated()), id: \.offset) { i, t in
                    HStack(spacing: 10) {
                        Group {
                            if i < shown { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.shoalBlue) }
                            else if i == shown { ProgressView().controlSize(.small) }
                            else { Image(systemName: "circle").foregroundStyle(Color(hex: 0xc5cfdc)) }
                        }
                        .font(.system(size: 18)).frame(width: 22)
                        Text(t).font(.app(15)).foregroundStyle(i <= shown ? Color.ink : Color.muted)
                    }
                }
            }
            .glassCard(padding: 16)
        }
        .frame(maxWidth: .infinity)
        .task {
            for i in 1...drafting.count {
                try? await Task.sleep(for: .seconds(0.7))
                if Task.isCancelled { return }
                withAnimation(.snappy) { shown = i }
            }
            store.loadDemo()
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.snappy) { stage = 2 }
        }
    }

    @ViewBuilder private var review: some View {
        let main = store.mainPeople
        let open = store.active
        Text("Looks right?").font(.title(30)).foregroundStyle(Color.navy)
        bubble("\(open.count) tasks for \(store.lovedName.isEmpty ? "Dad" : store.lovedName), split by who has room. Change anything later.")
        VStack(spacing: 0) {
            ForEach(main) { p in
                if p.id != main.first?.id { RowSep() }
                let ts = open.filter { $0.who == p.id }
                HStack(spacing: 12) {
                    Avatar(p: p, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                        Text("\(plural(ts.count, "task")) · \(store.load(p.id))h a week").font(.meta).foregroundStyle(Color.muted)
                    }
                    Spacer()
                    HStack(spacing: -4) { ForEach(ts.prefix(6)) { t in t.stone(base: 15) } }
                }
                .padding(.vertical, 9)
            }
        }
        .glassCard(padding: 12)
        HStack(spacing: 8) {
            let jarred = open.filter { t in main.contains { $0.id == t.who } }
            ForEach(Weight.allCases.reversed().filter { w in jarred.contains { $0.w == w } }) { w in
                let n = jarred.filter { $0.w == w }.count
                VStack(spacing: 4) {
                    Stone(state: .open, w: w, base: 20).frame(height: 24)
                    Text("\(n) \(w.label.lowercased())").font(.app(13, .semibold)).foregroundStyle(Color.ink)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(.white.opacity(0.7), in: .rect(cornerRadius: 16))
            }
        }
    }

    @ViewBuilder private var footer: some View {
        switch stage {
        case 0:
            let ok = paste ? !plan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : !store.lovedName.trimmingCharacters(in: .whitespaces).isEmpty
            Button("Draft my plan") { focus = false; withAnimation(.snappy) { stage = 1 } }
                .buttonStyle(PrimaryButton(enabled: ok)).disabled(!ok)
        case 1:
            EmptyView()
        default:
            VStack(spacing: 6) {
                Button("Looks right") { finish() }.buttonStyle(PrimaryButton())
                Button("I'll adjust it") { finish(adjust: true) }.font(.app(15, .semibold)).frame(height: 36)
            }
        }
    }

    private func finish(adjust: Bool = false) {
        let name = store.lovedName.trimmingCharacters(in: .whitespaces)
        LOVED = name.isEmpty ? "Dad" : name
        store.setup = nil
        store.kit = kit
        store.tab = adjust ? 1 : 0
        if kit && !adjust {
            store.kitBack = .pebble; store.step(.kit)
        } else {
            withAnimation(.smooth(duration: 0.45)) { store.onboarded = true }
        }
    }
}

// Wrapping row of choice chips.
struct ChoiceChips: View {
    var items: [(String, String)]
    var on: String?
    var pick: (String) -> Void
    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.0) { id, t in
                Button { pick(id) } label: {
                    Text(t).font(.app(14, .semibold)).foregroundStyle(on == id ? .white : Color.ink)
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(on == id ? Color.shoalBlue : .white.opacity(0.85), in: .capsule)
                        .overlay(Capsule().strokeBorder(Color(hex: 0x13315d, on == id ? 0 : 0.1)))
                }
                .buttonStyle(Pressable())
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 300
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing; row = max(row, s.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > b.maxX, x > b.minX { x = b.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; row = max(row, s.height)
        }
    }
}

struct StepRow: View {
    var n: Int; var t: String; var d: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(.app(13, .bold)).foregroundStyle(Color.shoalBlue)
                .frame(width: 26, height: 26).background(Color.blueTint, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.app(15, .semibold)).foregroundStyle(Color.ink)
                Text(d).font(.meta).foregroundStyle(Color.muted)
            }
        }
    }
}

// MARK: - Onboarding steps

// Back, three short progress bars, and the step's own content with a footer button and Back under it.
struct OnboardStep<Content: View>: View {
    @Environment(Store.self) private var store
    var n: Int
    var back: FirstStage
    var cta = "Next"
    var enabled = true
    var skip: (() -> Void)? = nil
    var next: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { store.step(back) } label: {
                    Image(systemName: "arrow.left").font(.system(size: 18, weight: .medium)).foregroundStyle(Color.ink).frame(width: 40, height: 40)
                }
                .accessibilityLabel("Back")
                StepProgress(value: Double(n) / 5).frame(width: 120)
                    .accessibilityElement().accessibilityLabel("Step \(n) of 5")
                Spacer()
                if let skip {
                    Button("Skip", action: skip).font(.app(14, .medium)).foregroundStyle(Color.muted).frame(height: 40).padding(.horizontal, 6)
                }
            }
            .padding(.horizontal, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) { content }
                    .padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            VStack(spacing: 0) {
                Button(cta, action: next).buttonStyle(PrimaryButton(enabled: enabled)).disabled(!enabled)
                Button("Back") { store.step(back) }.font(.app(14, .medium)).foregroundStyle(Color.muted).frame(height: 44)
            }
            .padding(.horizontal, 24).padding(.bottom, 4)
        }
    }
}

struct StepEyebrow: View {
    var text: String; var n: Int
    var body: some View { Eyebrow(text: "Step \(n) of 5", color: .blueLabel) }
}

struct Choice: View {
    var t: String
    var d: String? = nil
    var on: Bool
    var multi = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                    if let d { Text(d).font(.meta).foregroundStyle(Color.muted).multilineTextAlignment(.leading) }
                }
                Spacer()
                Image(systemName: on ? (multi ? "checkmark.square.fill" : "checkmark.circle.fill") : (multi ? "square" : "circle"))
                    .font(.app(22)).foregroundStyle(on ? Color.shoalBlue : Color(hex: 0xc3cad4))
            }
            .glassCard(radius: 18, padding: 14)
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(on ? Color.shoalBlue.opacity(0.6) : .clear, lineWidth: 1.5))
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct CareStage: Identifiable { let id: String; let t: String; let d: String; let s: String }
let CARE_STAGES = [
    CareStage(id: "start", t: "Just diagnosed", d: "Help is new for everyone", s: "families just starting out"),
    CareStage(id: "daily", t: "Needs regular help", d: "Rides, meals, meds, check-ins", s: "day-to-day care"),
    CareStage(id: "final", t: "In hospice", d: "Comfort care in the final months", s: "hospice and the final months"),
]
let CONDITIONS = [("dementia", "Dementia or memory loss"), ("cancer", "Cancer"), ("aging", "Getting older and frail"), ("other", "Something else")]

struct AboutView: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        let ok = !store.lovedName.trimmingCharacters(in: .whitespaces).isEmpty
        OnboardStep(n: 1, back: .welcome, enabled: ok, next: { store.step(.people) }) {
            StepEyebrow(text: "", n: 1)
            Text("Who are you caring for?").font(.title(30)).foregroundStyle(Color.navy)
            TextField("Their name", text: $store.lovedName).font(.app(18, .semibold)).foregroundStyle(Color.ink)
                .onChange(of: store.lovedName) { if store.lovedName.count > 20 { store.lovedName = String(store.lovedName.prefix(20)) } }
                .padding(.horizontal, 4)
                .glassCard(radius: 18, padding: 14)
            SectionH(text: "What kind of care do they need?").padding(.top, 10)
            ForEach(CARE_STAGES) { g in
                Choice(t: g.t, d: g.d, on: store.careStage == g.id) { withAnimation(.snappy) { store.careStage = g.id } }
            }
        }
    }
}

struct InvitePeopleView: View {
    @Environment(Store.self) private var store
    @State private var inviting: Tier?
    @State private var pending: Person?

    var body: some View {
        let helpers = store.people.filter { $0.tier == .main }
        let suggested = DEMO_PEOPLE.filter { d in d.tier == .main && d.id != "you" && !store.people.contains { $0.id == d.id } }
        OnboardStep(n: 2, back: .about, next: { store.step(.tasks) }) {
            StepEyebrow(text: "", n: 2)
            Text("Who's helping?").font(.title(30)).foregroundStyle(Color.navy)
            Text("Roughly how many hours a week each can give.").font(.body15).foregroundStyle(Color.muted)
            VStack(spacing: 0) {
                ForEach(helpers) { p in
                    row(p)
                    if p.id != helpers.last?.id { Divider() }
                }
            }
            .glassCard(radius: 20, padding: 14)
            if !suggested.isEmpty {
                Label("From your contacts", systemImage: "person.crop.circle").font(.app(13, .semibold)).foregroundStyle(Color.muted).padding(.top, 4)
                HStack(spacing: 8) {
                    ForEach(suggested) { d in
                        Button { withAnimation(.snappy) { store.people.append(contact(d)) } } label: {
                            HStack(spacing: 6) {
                                Avatar(p: contact(d), size: 24)
                                Text(d.name).font(.app(14, .semibold)).foregroundStyle(Color.ink)
                                Image(systemName: "plus").font(.system(size: 11, weight: .bold)).foregroundStyle(Color.shoalBlue)
                            }
                            .padding(.leading, 5).padding(.trailing, 12).frame(height: 36)
                            .background(.white.opacity(0.85), in: .capsule)
                        }
                        .buttonStyle(Pressable())
                    }
                }
            }
            Button { inviting = .main } label: {
                Label("Invite someone", systemImage: "plus").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.shoalBlue.opacity(0.4), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])))
            }
            .buttonStyle(Pressable())
            Text("Schedules and details can come later.").font(.app(13)).foregroundStyle(Color.muted).frame(maxWidth: .infinity).padding(.top, 4)
        }
        .sheet(item: $inviting) { t in InviteSheet(tier: t) }
        .sheet(item: $pending) { p in PendingInviteSheet(p: p) }
    }

    // Someone picked from your phone's contacts: name, number and contact photo, no details until they join.
    private func contact(_ d: Person) -> Person {
        var p = d; p.invited = true; p.best = ""; p.know = []; p.reach = "Text"; return p
    }

    @ViewBuilder private func row(_ p: Person) -> some View {
        let waiting = p.id != "you" && p.invited
        HStack(spacing: 12) {
            Button { if waiting { pending = p } } label: {
                HStack(spacing: 12) {
                    Avatar(p: p, size: 40).opacity(waiting ? 0.6 : 1)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(p.name).font(.app(16, .semibold)).foregroundStyle(Color.ink)
                        if p.id != "you" {
                            Text(waiting ? "Invited" : "Joined").font(.meta).foregroundStyle(Color.muted)
                        }
                    }
                }
            }
            .buttonStyle(.plain).allowsHitTesting(waiting)
            Spacer()
            HStack(spacing: 0) {
                Button { hours(p, -1) } label: { Image(systemName: "minus").frame(width: 34, height: 34) }
                    .accessibilityLabel("Fewer hours")
                Text("\(p.cap)h").font(.app(15, .semibold)).monospacedDigit().foregroundStyle(Color.ink).frame(minWidth: 36)
                Button { hours(p, 1) } label: { Image(systemName: "plus").frame(width: 34, height: 34) }
                    .accessibilityLabel("More hours")
            }
            .font(.system(size: 13, weight: .bold)).foregroundStyle(Color.shoalBlue)
            .background(Color.blueTint, in: .capsule)
            .accessibilityElement(children: .contain).accessibilityLabel("\(p.name), \(p.cap) hours a week")
        }
        .padding(.vertical, 8)
    }

    private func hours(_ p: Person, _ d: Int) {
        guard let i = store.people.firstIndex(where: { $0.id == p.id }) else { return }
        withAnimation(.snappy) { store.people[i].cap = min(40, max(1, store.people[i].cap + d)) }
    }
}

// Step 4: calendars, so the split lands on free time. Optional.
struct OnboardCalendarView: View {
    @Environment(Store.self) private var store
    var body: some View {
        OnboardStep(n: 4, back: .tasks, cta: store.calendars.isEmpty ? "Not now" : "Next", next: { store.step(.plan) }) {
            StepEyebrow(text: "", n: 4)
            Text("When are you free?").font(.title(30)).foregroundStyle(Color.navy)
            Text("Connect a calendar so tasks land on open time.").font(.body15).foregroundStyle(Color.muted)
            CalendarList()
        }
    }
}

// Step 3: what needs doing. Starter tasks for the stage, or write your own.
struct OnboardTasksView: View {
    @Environment(Store.self) private var store
    @State private var picked: Set<String> = []
    @State private var own = ""
    @State private var byPebble: Set<String> = []
    @State private var answer: Bool?

    var body: some View {
        let mine = store.setupTasks.compactMap { store.task($0)?.n }.filter { n in !DUTIES.contains { $0.0 == n } }
        OnboardStep(n: 3, back: .people, cta: picked.isEmpty ? "Next" : "Add \(plural(picked.count, "task"))", enabled: !picked.isEmpty, next: save) {
            StepEyebrow(text: "", n: 3)
            Text("What needs doing?").font(.title(30)).foregroundStyle(Color.navy)
            Text("Pick what applies. You can add more anytime.").font(.body15).foregroundStyle(Color.muted)
            PebbleOffer(ask: "Want me to pick the usual ones for \(stageWords(store.careStage))?",
                        done: "I picked \(byPebble.count) for \(stageWords(store.careStage)). Change any.",
                        answer: $answer, yes: suggest, undo: { withAnimation(.snappy) { picked.subtract(byPebble); byPebble = [] } })
            FlowRow(spacing: 8) {
                ForEach(DUTIES.map(\.0) + mine, id: \.self) { n in pill(n) }
            }
            .padding(.top, 4)
            HStack(spacing: 10) {
                Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.muted)
                TextField("Write your own", text: $own).font(.body15).submitLabel(.done).onSubmit(addOwn)
                Button("Add", action: addOwn).font(.app(14, .semibold)).disabled(own.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .glassCard(radius: 18, padding: 14)
            .padding(.top, 6)
        }
        .onAppear { picked = Set(store.setupTasks.compactMap { store.task($0)?.n }) }
    }

    // Clear white glass until picked, then filled blue.
    private func pill(_ n: String) -> some View {
        let on = picked.contains(n)
        let pb = on && byPebble.contains(n)
        return Button { withAnimation(.snappy(duration: 0.2)) { if on { picked.remove(n); byPebble.remove(n) } else { picked.insert(n) } } } label: {
            HStack(spacing: 6) {
                if pb { Image(systemName: "sparkles").font(.system(size: 12, weight: .bold)) }
                Text(n)
            }
            .font(.app(15, .semibold)).foregroundStyle(pb ? Color.pearlInk : on ? .white : Color.ink)
                .padding(.horizontal, 16).frame(height: 42)
                .background {
                    Capsule().fill(pb ? AnyShapeStyle(PEARL_FILL) : on ? AnyShapeStyle(Color.shoalBlue) : AnyShapeStyle(.white.opacity(0.55)))
                    if pb { Capsule().strokeBorder(PEARL_EDGE, lineWidth: 2) } else { Capsule().strokeBorder(on ? Color.clear : .white, lineWidth: 1) }
                }
                .shadow(color: Color.navy.opacity(on ? 0.18 : 0.06), radius: on ? 8 : 4, y: 2)
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func suggest() {
        let names = PEBBLE_PICKS[store.careStage] ?? PEBBLE_PICKS["daily"]!
        let add = Set(names).subtracting(picked)
        withAnimation(.snappy) { picked.formUnion(add); byPebble = add }
    }

    private func addOwn() {
        let v = own.trimmingCharacters(in: .whitespaces)
        guard !v.isEmpty else { return }
        let t = CareTask(id: "s\(store.tasks.count)\(Int.random(in: 0..<999))", n: v, who: nil, w: .medium, cat: "there", kind: .once, date: addDays(5))
        store.tasks.append(t); store.setupTasks.append(t.id)
        withAnimation(.snappy) { _ = picked.insert(v) }
        own = ""
    }

    private func save() {
        guard store.applyStarter(picked) else { return }
        store.step(.calendar)
    }
}

// Step 4: who does what. Pebble drafts a fair split by hours; change any of it.
struct OnboardPlanView: View {
    @Environment(Store.self) private var store
    @State private var answer: Bool?
    @State private var byPebble: Set<String> = []

    var body: some View {
        let ids = store.setupList
        OnboardStep(n: 5, back: .calendar, cta: "Send the plan", next: finish) {
            StepEyebrow(text: "", n: 5)
            Text("Who does what").font(.title(30)).foregroundStyle(Color.navy)
            Text("Invited people say yes or no when they join.").font(.body15).foregroundStyle(Color.muted)
            PebbleOffer(ask: "Want me to split these by everyone's hours?",
                        done: "I split \(byPebble.count) by hours. Tap any name to change it.",
                        answer: $answer, yes: split,
                        undo: { withAnimation(.snappy) { for id in byPebble { if let i = store.idx(id) { store.tasks[i].who = nil } }; byPebble = [] } })
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.mainPeople) { p in
                        HStack(spacing: 6) {
                            Avatar(p: p, size: 22)
                            Text("\(store.load(p.id))/\(p.cap)h").font(.app(13, .semibold)).monospacedDigit()
                                .foregroundStyle(store.room(p) < 0 ? Color.amber : Color.ink)
                        }
                        .padding(.leading, 5).padding(.trailing, 10).frame(height: 32).background(.white.opacity(0.85), in: .capsule)
                    }
                }
            }
            VStack(spacing: 0) {
                ForEach(ids, id: \.self) { id in
                    if let t = store.task(id) {
                        row(t)
                        if id != ids.last { Divider() }
                    }
                }
            }
            .glassCard(radius: 20, padding: 14)
        }
    }

    private func split() {
        let ids = store.setupList
        let open = ids.filter { store.task($0)?.who == nil }
        withAnimation(.snappy) { store.splitFairly(open) }
        byPebble = Set(open.filter { store.task($0)?.who != nil })
    }

    private func row(_ t: CareTask) -> some View {
        HStack(spacing: 12) {
            t.stone(base: 24).frame(width: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.n).font(.app(15, .semibold)).foregroundStyle(Color.ink)
                Text("About \(plural(t.w.hours, "hour"))").font(.meta).foregroundStyle(Color.muted)
            }
            Spacer()
            Menu {
                ForEach(store.people.filter { store.canTake($0, t) }) { p in
                    Button(p.id == "you" ? "You" : p.name) { assign(t.id, p.id) }
                }
                Button("Leave it open") { assign(t.id, nil) }
            } label: {
                let pb = byPebble.contains(t.id)
                HStack(spacing: 6) {
                    if pb { Image(systemName: "sparkles").font(.system(size: 11, weight: .bold)).foregroundStyle(Color.pebbleInk) }
                    if let p = store.person(t.who) { Avatar(p: p, size: 22) }
                    Text(t.who == nil ? "Open" : store.name(t.who)).font(.app(14, .semibold))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold))
                }
                .padding(.horizontal, 10).frame(height: 32)
                .background { if pb { Capsule().fill(PEARL_FILL); Capsule().strokeBorder(PEARL_EDGE, lineWidth: 1.5) } else { Capsule().fill(Color.blueTint) } }
            }
        }
        .padding(.vertical, 9)
    }

    private func assign(_ id: String, _ who: String?) {
        guard let i = store.idx(id) else { return }
        byPebble.remove(id)
        withAnimation(.snappy) { store.tasks[i].who = who }
    }

    // Done: into the app, then straight into the kit.
    private func finish() {
        let name = store.lovedName.trimmingCharacters(in: .whitespaces)
        LOVED = name.isEmpty ? "Dad" : name
        store.setup = store.calendars.isEmpty ? ["tasks", "split"] : ["tasks", "split", "calendar"]
        store.kit = true
        store.tab = 0
        store.say("Plan sent")
        store.kitBack = .plan; store.step(.kit)
    }
}

// One thin bar for how far along a flow is.
struct StepProgress: View {
    var value: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.shoalBlue.opacity(0.15))
                Capsule().fill(Color.shoalBlue).frame(width: max(6, g.size.width * min(1, value)))
            }
        }
        .frame(height: 4)
        .animation(.smooth(duration: 0.4), value: value)
    }
}

// How an invite went out, from what the share sheet reports. Sam's demo invite is "text".
func viaShort(_ p: Person) -> String {
    switch p.via {
    case "text", "Messages": "Text sent"
    case "email", "Mail": "Email sent"
    case "copy": "Link copied"
    case "": "Invite sent"
    default: "Sent by \(p.via)"
    }
}
func viaHow(_ p: Person) -> String {
    switch p.via {
    case "text", "Messages": p.contact.isEmpty ? "by text" : "by text to \(p.contact)"
    case "email", "Mail": "by email"
    case "copy": "with a link"
    case "": ""
    default: "by \(p.via)"
    }
}
func inviteMessage(_ name: String, _ code: String) -> String {
    "Hi \(name), join \(LOVED)'s plan on Shoal so we can share the care: https://shoal.app/j/\(code)"
}

// The iOS share sheet. `done` gets the app that was picked ("Messages", "Mail", "copy", or "" for any other),
// or nil if it was closed without sharing.
struct ShareSheet: UIViewControllerRepresentable {
    var text: String
    var done: (String?) -> Void
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        vc.completionWithItemsHandler = { type, ok, _, _ in
            guard ok else { return done(nil) }
            switch type {
            case .message?: done("Messages")
            case .mail?: done("Mail")
            case .copyToPasteboard?: done("copy")
            default: done("")
            }
        }
        return vc
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// Messages with the invite filled in: their number (if we have it) and the ready-made text.
// It goes from your phone as you, and you can change it before sending. `done` gets "Messages" when sent, nil when canceled.
struct MessageCompose: UIViewControllerRepresentable {
    var to: [String]
    var text: String
    var done: (String?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }
    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = to
        vc.body = text
        vc.messageComposeDelegate = context.coordinator
        return vc
    }
    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}
    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let done: (String?) -> Void
        init(done: @escaping (String?) -> Void) { self.done = done }
        func messageComposeViewController(_ c: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            done(result == .sent ? "Messages" : nil)
        }
    }
}

extension View {
    // While `text` is set: Messages, addressed to `to`, or the share sheet where Messages isn't available
    // (the Simulator, an iPad without it). Then clears it.
    func shareSheet(_ text: Binding<String?>, to: [String] = [], done: @escaping (String?) -> Void) -> some View {
        sheet(isPresented: Binding(get: { text.wrappedValue != nil }, set: { if !$0 { text.wrappedValue = nil } })) {
            let finish: (String?) -> Void = { via in
                text.wrappedValue = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { done(via) }
            }
            if MFMessageComposeViewController.canSendText() {
                MessageCompose(to: to, text: text.wrappedValue ?? "", done: finish)
                    .presentationDetents([.large])
                    .ignoresSafeArea()
            } else {
                ShareSheet(text: text.wrappedValue ?? "", done: finish)
                    .presentationDetents([.medium, .large])
                    .ignoresSafeArea()
            }
        }
    }
}

func inviteCode(_ id: String) -> String {
    let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ2345679")
    var h: UInt32 = 5381
    for b in id.utf8 { h = (h &* 33) &+ UInt32(b) }
    return String((0..<4).map { k in chars[Int((h >> (k * 5)) % UInt32(chars.count))] })
}

extension Tier { var roleLine: String {
    ["main": "Gets the app, a jar, and the whole plan.",
     "trusted": "Gets a text when a light task opens up. No medical details.",
     "kid": "Their own small jobs in plain words. Never urgent."][rawValue]!
} }

// One sheet for every invite: who they are, how they know the person you care for, and what they can do.
// Send invite opens Messages with the text filled in (the share sheet where there is no Messages). Until they accept, they show as pending.
struct InviteSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var tier: Tier
    @State private var name = ""
    @State private var rel = ""
    @State private var phone = ""
    @State private var phoneFocus = false
    @State private var sharing: String?
    @State private var id = "inv\(Int(Date.now.timeIntervalSince1970))"
    private let rels = ["Son or daughter", "Sibling", "Spouse or partner", "Grandchild", "Friend", "Neighbor", "Other"]

    init(tier: Tier) { _tier = State(initialValue: tier) }

    private var ready: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let code = inviteCode(id)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Invite someone").font(.title(26)).foregroundStyle(Color.navy)
                Text("Send them a link to join \(LOVED)'s plan.").font(.body15).foregroundStyle(Color.muted)
                field("Name") { TextField("First name", text: $name).textContentType(.givenName) }
                label("How do they know \(LOVED)?", "Optional")
                FlowRow(spacing: 8) {
                    ForEach(rels, id: \.self) { r in chip(r, rel == r) { rel = rel == r ? "" : r } }
                }
                label("What can they do?")
                seg([("main", "Main caregiver"), ("trusted", "Trusted circle"), ("kid", "Kids & teens")], tier.rawValue) { tier = Tier(rawValue: $0)! }
                Text(tier.roleLine).font(.meta).foregroundStyle(Color.muted)
                field("Phone", "Optional") { PhoneField(digits: $phone, focused: $phoneFocus).frame(height: 24) }
                Button("Send invite", action: send)
                    .buttonStyle(PrimaryButton(enabled: ready)).disabled(!ready).padding(.top, 6)
                Text("They show as pending until they accept.").font(.meta).foregroundStyle(Color.muted).frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        .shareSheet($sharing, to: phone.isEmpty ? [] : [phone], done: added)
        .presentationDetents([.large])
        .presentationBackground(Color(hex: 0xf4f8fd))
    }

    private func send() {
        guard ready else { return }
        phoneFocus = false
        sharing = inviteMessage(name.trimmingCharacters(in: .whitespaces), inviteCode(id))
    }

    // After the share sheet closes. Closed without sending: stay on the form.
    private func added(_ via: String?) {
        guard let via else { return }
        let n = name.trimmingCharacters(in: .whitespaces)
        store.people.append(Person(id: id, name: n, img: nil, tier: tier, cap: tier == .main ? 5 : 2, about: rel,
                                   contact: phone.isEmpty ? "" : fmtPhone(phone), invited: true, via: via))
        dismiss()
        store.say(via == "copy" ? "Link copied. \(n) shows as pending." : "Invite sent to \(n)")
    }

    private func field<F: View>(_ t: String, _ hint: String? = nil, @ViewBuilder _ f: () -> F) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Eyebrow(text: t)
                if let hint { Text(hint).font(.app(12)).foregroundStyle(Color.muted) }
            }
            f().font(.app(16)).foregroundStyle(Color.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18, padding: 14)
    }

    private func label(_ t: String, _ hint: String? = nil) -> some View {
        (Text(t).font(.app(14, .semibold)).foregroundStyle(Color.sectionInk)
         + Text(hint.map { "  \($0)" } ?? "").font(.app(12)).foregroundStyle(Color.muted))
            .padding(.top, 6)
    }

    private func chip(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.app(14, .semibold)).foregroundStyle(on ? .white : Color.ink)
                .padding(.horizontal, 14).frame(height: 36)
                .background(on ? Color.navy : .white.opacity(0.85), in: .capsule)
                .overlay(Capsule().strokeBorder(on ? .clear : Color(hex: 0xdde1e6)))
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func seg(_ opts: [(String, String)], _ cur: String, _ pick: @escaping (String) -> Void) -> some View {
        HStack(spacing: 4) {
            ForEach(opts, id: \.0) { o in
                Button { withAnimation(.snappy(duration: 0.2)) { pick(o.0) } } label: {
                    Text(o.1).font(.app(13.5, .semibold)).foregroundStyle(cur == o.0 ? Color.navy : Color.muted)
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity).frame(height: 36)
                        .background(cur == o.0 ? .white : .clear, in: .capsule)
                        .shadow(color: cur == o.0 ? Color(hex: 0x21262e, 0.08) : .clear, radius: 4, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(cur == o.0 ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color(hex: 0x2070d9, 0.08), in: .capsule)
    }
}

// Tap a pending invite to resend it, copy the link, or cancel it.
struct PendingInviteSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var p: Person
    @State private var sharing: String?

    var body: some View {
        let role = ["main": "main caregiver", "trusted": "trusted circle", "kid": "kids & teens"][p.tier.rawValue]!
        let how = viaHow(p)
        let code = inviteCode(p.id)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Avatar(p: p, size: 40).opacity(0.6)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(p.name) hasn't joined yet").font(.app(17, .semibold)).foregroundStyle(Color.ink)
                    Text("Invited as \(role)\(how.isEmpty ? "" : " \(how)")\(p.about.isEmpty ? "" : " · \(p.about)")").font(.meta).foregroundStyle(Color.muted)
                }
            }
            Text("They'll say yes or no to each task when they join.").font(.app(14)).foregroundStyle(Color.muted)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Invite code").font(.meta).foregroundStyle(Color.muted)
                    Text(code).font(.title(22)).tracking(2).foregroundStyle(Color.navy)
                    Text("shoal.app/j/\(code)").font(.meta).foregroundStyle(Color.muted)
                }
                Spacer()
            }
            .glassCard(radius: 18, padding: 14)
            Button("Resend invite") { sharing = inviteMessage(p.name, code) }
                .buttonStyle(GhostButton())
            Button("Cancel invite", role: .destructive) {
                dismiss()
                for i in store.tasks.indices where store.tasks[i].who == p.id { store.tasks[i].who = nil }
                store.people.removeAll { $0.id == p.id }
                store.say("Invite canceled. \(p.name)'s tasks are open again.")
            }
            .font(.app(15, .semibold)).frame(maxWidth: .infinity)
        }
        .padding(24)
        .shareSheet($sharing, to: p.contact.isEmpty ? [] : [p.contact.filter(\.isNumber)]) { via in
            guard let via else { return }
            if let i = store.people.firstIndex(where: { $0.id == p.id }) { store.people[i].via = via }
            dismiss()
            store.say(via == "copy" ? "Invite link copied" : "Sent \(p.name) the invite again")
        }
        .presentationDetents([.height(400)])
        .presentationBackground(Color(hex: 0xf4f8fd))
    }
}

struct ColorsStepView: View {
    @Environment(Store.self) private var store
    var body: some View {
        let done = {
            let p = PRESETS.first { $0.c == store.colors }
            store.finishOnboarding("Stone colors saved\(p.map { ": \($0.t)" } ?? "")")
        }
        OnboardStep(n: 3, back: .people, cta: "Confirm colors", skip: done, next: done) {
            StepEyebrow(text: "Stones", n: 3)
            Text("Pick your stone colors").font(.title(30)).foregroundStyle(Color.navy)
            StoneColorPicker()
            Text("Change these anytime in Settings.").font(.app(12.5)).foregroundStyle(Color.muted)
        }
    }
}


// MARK: - Pebble helps, only when asked
// Everything Pebble does in setup wears the same look: lavender card, Pebble, sparkles. Anything without them is yours.
extension Color { static let pebbleInk = Color.pearlInk }
// The same pearl and rainbow as Pebble's chips and suggestion cards.
let PEARL_FILL = LinearGradient(colors: [Color(hex: 0xfbf5f0), Color(hex: 0xf0e9fa), Color(hex: 0xe7f1f5)], startPoint: .leading, endPoint: .trailing)
let PEARL_EDGE = LinearGradient(colors: [Color(hex: 0xc9b4ee), Color(hex: 0xf1c9ae), Color(hex: 0xb3d8e8)], startPoint: .leading, endPoint: .trailing)

// What Pebble picks from DUTIES for each kind of care (from step 1).
let PEBBLE_PICKS: [String: [String]] = [
    "start": ["Doctor visits", "Medications", "Bills and insurance", "Rides", "Family updates"],
    "daily": ["Rides", "Meals", "Groceries", "Medications", "Pharmacy runs", "Company"],
    "final": ["Medications", "Meals", "Company", "Bathing and dressing", "Overnight stays", "Family updates"],
]
func stageWords(_ k: String) -> String { ["start": "a new diagnosis", "daily": "regular help", "final": "hospice care"][k] ?? "this kind of care" }

struct PebbleOffer: View {
    var ask: String
    var done: String
    @Binding var answer: Bool?
    var yes: () -> Void
    var undo: () -> Void

    var body: some View {
        if answer != false {
            HStack(alignment: .top, spacing: 12) {
                Image(answer == true ? "pebble_carry_03" : "pebble_offer_open_hands").resizable().scaledToFit().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 8) {
                    Label("Pebble", systemImage: "sparkles").font(.app(12, .bold)).tracking(0.4).foregroundStyle(Color.pebbleInk)
                    Text(answer == true ? done : ask).font(.app(15, .medium)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        if answer == true {
                            Button("Undo") { undo(); withAnimation(.snappy) { answer = nil } }
                                .font(.app(14, .semibold)).foregroundStyle(Color.pebbleInk)
                        } else {
                            Button { yes(); withAnimation(.snappy) { answer = true } } label: {
                                Label("Yes, help", systemImage: "sparkles").font(.app(14, .semibold)).foregroundStyle(Color.pearlInk)
                                    .padding(.horizontal, 14).frame(height: 36)
                                    .background(.white.opacity(0.9), in: .capsule)
                                    .overlay(Capsule().strokeBorder(PEARL_EDGE, lineWidth: 1.5))
                            }
                            .buttonStyle(Pressable())
                            Button("I'll do it") { withAnimation(.snappy) { answer = false } }
                                .font(.app(14, .semibold)).foregroundStyle(Color.muted).padding(.horizontal, 8).frame(height: 36)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .pearl(radius: 20, padding: 14)
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
        }
    }
}
