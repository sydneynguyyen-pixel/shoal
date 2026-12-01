import SwiftUI

// Small tag for tasks and people that can be done from anywhere.
struct RemoteTag: View {
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "wifi").font(.system(size: 9, weight: .bold))
            Text("Remote").font(.app(12, .semibold))
        }
        .foregroundStyle(Color(hex: 0x5b6ad0))
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Color(hex: 0x5b6ad0, 0.12), in: .capsule)
    }
}

// The trusted circle: neighbors and friends who take light tasks.
struct TrustedCircleView: View {
    @Environment(Store.self) private var store
    @State private var invite = false

    var body: some View {
        let circle = store.people.filter { $0.tier != .main }
        Page {
            Text("Light tasks only. They get a text when one opens up.")
                .font(.app(15)).foregroundStyle(Color.muted)
            ForEach(circle) { p in card(p) }
            if circle.isEmpty {
                Text("No one yet").font(.app(15)).foregroundStyle(Color.muted).frame(maxWidth: .infinity).padding(30)
            }
            Button { invite = true } label: { Label("Add someone", systemImage: "plus").frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButton())
                .padding(.top, 6)
        }
        .navigationTitle("Trusted circle")
        .sheet(isPresented: $invite) { InviteSheet(tier: .trusted) }
    }

    func card(_ p: Person) -> some View {
        let ts = store.mine(p.id)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Avatar(p: p, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).font(.app(17, .semibold)).foregroundStyle(Color.ink)
                    Text(p.invited ? "Invite sent" : p.about).font(.meta).foregroundStyle(Color.muted).lineLimit(2)
                }
                Spacer(minLength: 0)
                if p.tier == .kid { Badge(text: "Kid") }
            }
            if !p.contact.isEmpty {
                HStack(spacing: 10) {
                    contactButton("Text", "message.fill") { openContact("sms", p.contact, store) }
                    contactButton("Call", "phone.fill") { openContact("tel", p.contact, store) }
                }
            }
            if !ts.isEmpty {
                VStack(spacing: 0) {
                    ForEach(ts) { t in
                        if t.id != ts.first?.id { RowSep() }
                        TaskLine(t: t, showWho: false)
                    }
                }
            } else if !p.invited {
                Text("No tasks right now").font(.meta).foregroundStyle(Color.muted)
            }
        }
        .glassCard(padding: 16)
    }

    func contactButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.app(14, .semibold)).foregroundStyle(Color.shoalBlue)
                .frame(maxWidth: .infinity).frame(height: 38)
                .background(Color.blueTint, in: .capsule)
        }
        .buttonStyle(Pressable())
    }
}

// Shown right after someone else's task is done: a nudge to say thanks.
struct ThankAskSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var ask: ThankAsk
    @State private var writing = false

    var body: some View {
        let p = store.person(ask.id)
        VStack(spacing: 14) {
            if let p { Avatar(p: p, size: 64) }
            Text("\(store.name(ask.id)) did it 💛").font(.app(22, .bold)).foregroundStyle(Color.ink)
            Text(store.task(ask.task)?.n ?? "").font(.app(15)).foregroundStyle(Color.muted).multilineTextAlignment(.center)
            Button { writing = true } label: { Text("Say thank you").frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButton())
                .padding(.top, 6)
            Button("Later") { dismiss() }.font(.app(15, .semibold)).foregroundStyle(Color.muted)
        }
        .padding(24)
        .presentationDetents([.height(340)])
        .fullScreenCover(isPresented: $writing, onDismiss: { store.thanked.insert(ask.task); dismiss() }) { ThankFlow(to: ask.id) }
    }
}
