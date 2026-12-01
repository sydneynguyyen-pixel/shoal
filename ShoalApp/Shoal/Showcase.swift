import SwiftUI

// The Thank-yous feed and the text an invitee gets (web thanks.js, invite.js).
// The slippers photo is a placeholder tile until a real photo is added to Assets.

// MARK: - Thank-yous

struct ThankNote: Identifiable {
    let id = UUID()
    var title: String
    var body: String?
    var meta: String
    var from: String          // person id
    var photo = false
}

struct ThanksView: View {
    @Environment(Store.self) private var store
    @State private var notes = [
        ThankNote(title: "Mom says thank you, Fred!", body: "Fred sent Mom slippers for the late nights. She loves them.",
                  meta: "Trusted community", from: "mom", photo: true),
        ThankNote(title: "Nora picked up the refill", meta: "Mom sent a thank-you · 2h ago", from: "mom"),
    ]
    @State private var hearts: Set<UUID> = []
    @State private var writing = false

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 6) {
                Text("Thank-yous").font(.title(32)).foregroundStyle(Color.navy)
                Text("From \(LOVED)'s circle").font(.body15).foregroundStyle(Color.muted)
            }
            .padding(.top, 8)

            ForEach(notes) { n in card(n).transition(.move(edge: .top).combined(with: .opacity)) }

            Button("Say thank you") { writing = true }.buttonStyle(PrimaryButton()).padding(.top, 8)
        }
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $writing) {
            WriteThanks { to, text in
                withAnimation(.snappy) {
                    notes.insert(ThankNote(title: "You thanked \(store.name(to))", body: text.isEmpty ? nil : text, meta: "Just now", from: "you"), at: 0)
                }
                store.say("Sent to \(store.name(to))")
            }
        }
    }

    @ViewBuilder private func card(_ n: ThankNote) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if n.photo {
                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [Color(hex: 0xf6d9c4), Color(hex: 0xe9b8a6)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .overlay { Image(systemName: "shoe.2.fill").font(.system(size: 64)).foregroundStyle(.white.opacity(0.9)) }
                        .frame(height: 190)
                    Label("Photo", systemImage: "camera.fill").font(.app(12.5, .semibold)).foregroundStyle(Color.ink)
                        .padding(.horizontal, 10).frame(height: 26).background(.white.opacity(0.85), in: .capsule).padding(10)
                }
                .clipShape(.rect(cornerRadius: 16))
            }
            HStack(alignment: .top, spacing: 12) {
                if !n.photo { Avatar(p: store.person(n.from), size: 40) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(n.title).font(n.photo ? .title(22) : .app(16, .semibold)).foregroundStyle(n.photo ? Color.navy : Color.ink)
                    if let b = n.body { Text(b).font(.body15).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true) }
                    HStack(spacing: 6) {
                        if n.photo { Image(systemName: "person.2.fill").font(.system(size: 12)) }
                        Text(n.meta)
                    }
                    .font(.meta).foregroundStyle(Color.muted).padding(.top, 2)
                }
                Spacer(minLength: 0)
                Button {
                    withAnimation(.snappy) { if hearts.contains(n.id) { hearts.remove(n.id) } else { hearts.insert(n.id) } }
                } label: {
                    Image(systemName: hearts.contains(n.id) ? "heart.fill" : "heart").font(.system(size: 18))
                        .foregroundStyle(hearts.contains(n.id) ? Color.thanks : Color.muted)
                        .frame(width: 44, height: 44).contentTransition(.symbolEffect(.replace))
                }
                .accessibilityLabel("Heart")
            }
        }
        .glassCard(padding: 14)
    }
}

private struct WriteThanks: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var send: (String, String) -> Void
    @State private var to = "nora"
    @State private var text = ""
    var body: some View {
        let people = store.people.filter { $0.id != "you" }
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                ScrollView(.horizontal) {
                    HStack(spacing: 14) {
                        ForEach(people) { p in
                            Button { to = p.id } label: {
                                VStack(spacing: 6) {
                                    Avatar(p: p, size: 52)
                                        .overlay(Circle().strokeBorder(Color.shoalBlue, lineWidth: to == p.id ? 3 : 0).padding(-3))
                                    Text(p.name).font(.app(13, to == p.id ? .semibold : .regular)).foregroundStyle(Color.ink)
                                }
                            }
                        }
                    }
                    .padding(6)
                }
                .scrollIndicators(.hidden)
                TextField("Say thanks", text: $text, axis: .vertical)
                    .font(.app(16)).lineLimit(3...6).padding(14)
                    .background(Color(hex: 0xf3f2ef), in: .rect(cornerRadius: 14))
                Button("Send") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { send(to, text) } }
                    .buttonStyle(PrimaryButton())
                Spacer()
            }
            .padding(20)
            .navigationTitle("Say thank you").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium])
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
    @Environment(\.dismiss) private var dismiss
    var joined: () -> Void
    @State private var name = "Bill"
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom, spacing: -6) {
                Stone(state: .open, w: .medium, base: 40)
                Stone(state: .progress, w: .large, base: 40)
            }
            Text("Join \(LOVED)'s family").font(.title(26)).foregroundStyle(Color.navy)
            Text("\(FAMILY) invited you. You'll see what the family shares with you.").font(.body15).foregroundStyle(Color.muted)
            TextField("Your first name", text: $name).font(.app(17)).padding(14)
                .background(Color(hex: 0xf3f2ef), in: .rect(cornerRadius: 14))
            Button("Join") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: joined) }
                .buttonStyle(PrimaryButton()).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(24)
        .presentationBackground { AppBackground() }
        .presentationDetents([.height(380)])
    }
}
