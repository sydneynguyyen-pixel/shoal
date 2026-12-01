import SwiftUI

// The Thank-yous feed and the text an invitee gets (web thanks.js, invite.js).

// MARK: - Thank-yous

struct ThanksView: View {
    @Environment(Store.self) private var store
    @State private var joined: Set<UUID> = []       // posts I hearted, which adds my thanks
    @State private var writing: ThankTo?

    private struct ThankTo: Identifiable { let id: String }

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 6) {
                Text("Thank-yous").font(.title(32)).foregroundStyle(Color.navy)
                Text("From \(LOVED)'s circle").font(.body15).foregroundStyle(Color.muted)
            }
            .padding(.top, 8)

            together
            helped

            SectionH(text: "Recent")
            ForEach(store.thankNotes) { n in card(n).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $writing) { ThankFlow(to: $0.id) }
    }

    // People who did something for the family lately and haven't been thanked yet.
    @ViewBuilder private var helped: some View {
        let done = store.tasks.filter { $0.done && $0.who != nil && $0.who != "you" && !store.thanked.contains($0.id) }
            .sorted { ($0.doneAt ?? "") > ($1.doneAt ?? "") }
        var seen = Set<String>()
        let todo = done.filter { seen.insert($0.who!).inserted }.prefix(3)
        if todo.isEmpty {
            Button("Say thank you") { writing = ThankTo(id: "nora") }.buttonStyle(PrimaryButton())
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text("Helped this week").font(.app(16, .semibold)).foregroundStyle(Color.ink).padding(.bottom, 6)
                ForEach(Array(todo)) { t in
                    HStack(spacing: 12) {
                        Avatar(p: store.person(t.who), size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.name(t.who)).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            let more = done.filter { $0.who == t.who }.count - 1
                            Text(t.n + (more > 0 ? " + \(more) more" : "")).font(.meta).foregroundStyle(Color.muted).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Button {
                            withAnimation(.snappy) { for d in done where d.who == t.who { store.thanked.insert(d.id) } }
                            writing = ThankTo(id: t.who ?? "nora")
                        } label: {
                            Text("Thank").font(.app(14.5, .semibold)).foregroundStyle(.white)
                                .padding(.horizontal, 16).frame(height: 34).background(Color.shoalBlue, in: .capsule)
                        }
                        .buttonStyle(Pressable())
                    }
                    .padding(.vertical, 8)
                    RowSep()
                }
                Button { writing = ThankTo(id: "nora") } label: {
                    Label("Thank someone else", systemImage: "plus").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                        .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(Pressable())
            }
            .glassCard(padding: 16)
        }
    }

    // The whole circle's week as one number. Never per person, so nobody keeps score.
    private var together: some View {
        let done = store.tasks.filter(\.done)
        let people = Set(done.compactMap(\.who)).count
        return ZStack(alignment: .topLeading) {
            Image("photo-calm").resizable().scaledToFill()
                .frame(height: 200).frame(maxWidth: .infinity).clipped()
            VStack(alignment: .leading, spacing: 2) {
                Text("This week, together").font(.app(14, .semibold)).foregroundStyle(.white.opacity(0.9))
                Text("\(done.count) things done").font(.title(34)).foregroundStyle(.white).monospacedDigit().padding(.top, 6)
                Text("for \(LOVED), by \(people) people").font(.app(16, .medium)).foregroundStyle(.white.opacity(0.92))
            }
            .shadow(color: Color(hex: 0x16457f, 0.45), radius: 6, y: 1)
            .padding(20)
        }
        .frame(height: 200)
        .clipShape(.rect(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.7), lineWidth: 1))
        .shadow(color: Color(hex: 0x1c4f8f, 0.12), radius: 14, y: 8)
        .accessibilityElement(children: .combine)
    }

    private func who(_ id: String?) -> String {
        guard let id else { return "" }
        return store.person(id)?.name ?? id.prefix(1).uppercased() + id.dropFirst()
    }

    // "Mom, Bill and 2 others thanked Nora"
    private func thankers(_ n: ThankNote) -> String {
        var ids = [n.from] + n.also.filter { $0 != n.from }
        if joined.contains(n.id), !ids.contains("you") { ids.append("you") }
        if let i = ids.firstIndex(of: "you"), i > 0 { ids.remove(at: i); ids.insert("you", at: 0) }
        let names = ids.map { $0 == "you" ? "You" : who($0) }
        let head = names.count <= 2 ? names.joined(separator: " and ") : "\(names[0]), \(names[1]) and \(names.count - 2) other\(names.count == 3 ? "" : "s")"
        return head + " thanked " + who(n.to)
    }

    @ViewBuilder private func card(_ n: ThankNote) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Avatar(p: store.person(n.from), size: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text(thankers(n)).font(.app(15, .semibold)).foregroundStyle(Color.ink)
                        .contentTransition(.numericText())
                    Text(n.meta).font(.meta).foregroundStyle(Color.muted)
                }
                Spacer(minLength: 0)
            }
            if let t = n.task {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 15)).foregroundStyle(Color.shoalBlue)
                    Text(t).font(.app(13, .medium)).foregroundStyle(Color.navy)
                }
                .padding(.leading, 8).padding(.trailing, 12).padding(.vertical, 6)
                .background(Color.blueTint, in: .capsule)
            }
            if !n.title.isEmpty { Text(n.title).font(.title(21)).foregroundStyle(Color.navy) }
            if let b = n.body { Text(b).font(.app(16)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true) }
            if let img = n.image {
                PhotoFill(image: Image(uiImage: img), height: 240)
            } else if n.slippers {
                PhotoFill(image: Image("photo-slippers"), height: 240)
            } else if let ph = n.photo {
                PhotoFill(image: Image(ph), height: 220)
            }
            if let v = n.voice { VoicePill(clip: v) }
            let had = n.also.contains("you") || n.from == "you"
            let on = joined.contains(n.id) || had
            Button {
                guard !had else { return }
                withAnimation(.snappy) { if on { joined.remove(n.id) } else { joined.insert(n.id) } }
                if !on { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: on ? "heart.fill" : "heart").font(.system(size: 18))
                        .foregroundStyle(on ? Color.thanks : Color.muted).contentTransition(.symbolEffect(.replace))
                    Text("\(n.hearts + (joined.contains(n.id) ? 1 : 0))").font(.app(14, .semibold))
                        .foregroundStyle(on ? Color.thanks : Color.muted).monospacedDigit().contentTransition(.numericText())
                }
                .frame(minWidth: 44, minHeight: 36, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(Pressable())
            .accessibilityLabel(on ? "Remove your thanks" : "Thank \(who(n.to)) too")
        }
        .glassCard(padding: 16)
    }
}

// MARK: - The invite text, as Bill sees it in Messages

struct InviteTextView: View {
    @Environment(Store.self) private var store
    @State private var sent: [String] = []
    @State private var replies: [String] = []
    @State private var draft = ""
    @State private var joining = false
    @FocusState private var typing: Bool

    private let gray = Color(hex: 0xe9e9eb)
    private let blue = Color(hex: 0x0a84ff)

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 4) {
                    VStack(spacing: 1) {
                        Text("Text Message").font(.system(size: 12, weight: .semibold))
                        Text("Today 6:12 PM").font(.system(size: 12))
                    }
                    .foregroundStyle(Color(hex: 0x8e8e93)).padding(.vertical, 12)

                    them("Hi Bill! I added you to \(LOVED)'s Shoal. It's a shared plan for \(LOVED)'s care, so we can split things up.")
                    link
                    them("Tap the link when you have a minute.")
                    ForEach(Array(sent.enumerated()), id: \.offset) { _, m in me(m) }
                    ForEach(Array(replies.enumerated()), id: \.offset) { _, m in them(m) }
                }
                .padding(.horizontal, 12).padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            input
        }
        .background(Color.white.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $joining) {
            JoinSheet {
                withAnimation(.snappy) { replies.append("Yay, you're in! Thank you, Bill.") }
                store.say("Bill joined \(LOVED)'s family")
            }
        }
    }

    private var header: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 4) {
                Image("avatar-you").resizable().scaledToFill().frame(width: 52, height: 52).clipShape(.circle)
                HStack(spacing: 2) {
                    Text(FAMILY).font(.system(size: 12))
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(Color(hex: 0x8e8e93))
                }
                .foregroundStyle(.black)
            }
            .frame(maxWidth: .infinity)
            Button { store.back() } label: {
                Image(systemName: "chevron.left").font(.system(size: 22, weight: .semibold)).foregroundStyle(blue)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Back")
            .padding(.leading, 6)
        }
        .padding(.bottom, 8)
        .background(Color(hex: 0xf6f6f6).opacity(0.95))
        .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: 0xd1d1d6)).frame(height: 0.5) }
    }

    private func them(_ s: String) -> some View {
        HStack {
            Text(s).font(.system(size: 17)).foregroundStyle(.black)
                .padding(.horizontal, 13).padding(.vertical, 8)
                .background(gray, in: .rect(cornerRadius: 18))
            Spacer(minLength: 60)
        }
    }

    private func me(_ s: String) -> some View {
        HStack {
            Spacer(minLength: 60)
            Text(s).font(.system(size: 17)).foregroundStyle(.white)
                .padding(.horizontal, 13).padding(.vertical, 8)
                .background(blue, in: .rect(cornerRadius: 18))
        }
    }

    private var link: some View {
        HStack {
            Button { joining = true } label: {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        LinearGradient(colors: [Color(hex: 0xeaf2fc), Color(hex: 0xd6e6f8)], startPoint: .top, endPoint: .bottom)
                        HStack(alignment: .bottom, spacing: -6) {
                            Stone(state: .open, w: .medium, base: 52)
                            Stone(state: .progress, w: .large, base: 52)
                            Stone(state: .done, w: .small, base: 52)
                        }
                    }
                    .frame(height: 140)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Join \(LOVED)'s family on Shoal").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black)
                        Text("shoal.app/join/7Q2K").font(.system(size: 13)).foregroundStyle(Color(hex: 0x8e8e93))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(gray)
                }
                .frame(width: 260)
                .clipShape(.rect(cornerRadius: 18))
            }
            .buttonStyle(Pressable())
            Spacer(minLength: 0)
        }
    }

    private var input: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus").font(.system(size: 17, weight: .medium)).foregroundStyle(Color(hex: 0x8e8e93))
                .frame(width: 34, height: 34).background(Color(hex: 0xe9e9eb), in: .circle)
            HStack {
                TextField("Text Message", text: $draft).font(.system(size: 17)).focused($typing).submitLabel(.send).onSubmit(send)
                if draft.isEmpty {
                    Image(systemName: "mic").foregroundStyle(Color(hex: 0x8e8e93))
                } else {
                    Button(action: send) {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 26)).foregroundStyle(blue)
                    }
                    .accessibilityLabel("Send")
                }
            }
            .padding(.leading, 14).padding(.trailing, 5).frame(height: 36)
            .overlay(Capsule().strokeBorder(Color(hex: 0xc7c7cc)))
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.white)
    }

    private func send() {
        let m = draft.trimmingCharacters(in: .whitespaces)
        guard !m.isEmpty else { return }
        withAnimation(.snappy) { sent.append(m) }
        draft = ""
    }
}

private struct JoinSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var joined: () -> Void
    @State private var name = "Bill"
    @State private var about = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if about {
                        Text("Tell the family about you").font(.title(28)).foregroundStyle(Color.navy)
                        Text("They see this on your page.").font(.body15).foregroundStyle(Color.muted)
                        ProfileForm(id: "bill")
                        Button("Done") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: joined) }
                            .buttonStyle(PrimaryButton()).padding(.top, 6)
                    } else {
                        HStack(alignment: .bottom, spacing: -6) {
                            Stone(state: .open, w: .medium, base: 40)
                            Stone(state: .progress, w: .large, base: 40)
                        }
                        Text("Join \(LOVED)'s family").font(.title(28)).foregroundStyle(Color.navy)
                        Text("\(FAMILY) invited you.").font(.body15).foregroundStyle(Color.muted)
                        TextField("Your first name", text: $name).font(.app(17)).padding(14)
                            .background(Color(hex: 0xf3f2ef), in: .rect(cornerRadius: 14))
                        Button("Join") { withAnimation(.snappy) { about = true } }
                            .buttonStyle(PrimaryButton()).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .presentationBackground { AppBackground() }
        .presentationDetents(about ? [.large] : [.height(380)])
    }
}
