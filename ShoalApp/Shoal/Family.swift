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
            ForEach(circle) { p in TrustedCard(p: p) }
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
}

// One trusted person with their tasks and a way to reach them.
struct TrustedCard: View {
    @Environment(Store.self) private var store
    var p: Person

    var body: some View {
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

// MARK: - About you
// What the family sees on your page: hours, best time to ask, how to reach you, and things good to know.
// You fill it in during setup (tap your row), anytime from your page, and new people fill it in when they join.
let BEST_TIMES = ["Mornings", "Afternoons", "Evenings", "Weekends", "Anytime"]

struct ProfileForm: View {
    @Environment(Store.self) private var store
    var id: String
    @State private var line = ""
    @State private var phoneFocus = false

    var body: some View {
        if let i = store.people.firstIndex(where: { $0.id == id }) {
            @Bindable var store = store
            VStack(alignment: .leading, spacing: 18) {
                group("Hours a week you can give") {
                    HStack {
                        Text("\(store.people[i].cap) hours").font(.app(20, .semibold)).monospacedDigit().foregroundStyle(Color.navy)
                        Spacer()
                        Stepper("", value: $store.people[i].cap, in: 1...40).labelsHidden()
                    }
                }
                group("Best time to ask") {
                    FlowRow(spacing: 8) {
                        ForEach(BEST_TIMES, id: \.self) { b in chip(b, store.people[i].best == b) { store.people[i].best = store.people[i].best == b ? "" : b } }
                    }
                }
                group("Best way to reach you") {
                    HStack(spacing: 8) {
                        ForEach(["Text", "Call", "In app"], id: \.self) { r in chip(r, store.people[i].reach == r) { store.people[i].reach = r } }
                    }
                    if store.people[i].reach != "In app" {
                        PhoneField(digits: Binding(get: { store.people[i].contact.filter(\.isNumber) },
                                                   set: { store.people[i].contact = $0.isEmpty ? "" : fmtPhone($0) }),
                                   focused: $phoneFocus)
                            .frame(height: 24).padding(14)
                            .background(.white.opacity(0.85), in: .rect(cornerRadius: 14))
                    }
                }
                group("Good to know") {
                    ForEach(store.people[i].know, id: \.self) { k in
                        HStack(alignment: .top, spacing: 10) {
                            Circle().fill(Color(hex: 0x98c4ec)).frame(width: 6, height: 6).padding(.top, 8)
                            Text(k).font(.app(16)).foregroundStyle(Color.ink)
                            Spacer()
                            Button { withAnimation(.snappy) { store.people[i].know.removeAll { $0 == k } } } label: {
                                Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Color.muted).frame(width: 30, height: 30)
                            }
                            .accessibilityLabel("Remove")
                        }
                    }
                    HStack {
                        TextField("Like “No calls before 9”", text: $line).font(.app(16)).submitLabel(.done).onSubmit { add(i) }
                        Button("Add") { add(i) }.font(.app(15, .semibold)).disabled(line.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(14).background(.white.opacity(0.85), in: .rect(cornerRadius: 14))
                }
            }
        }
    }

    private func add(_ i: Int) {
        let v = line.trimmingCharacters(in: .whitespaces)
        guard !v.isEmpty else { return }
        withAnimation(.snappy) { store.people[i].know.append(v) }
        line = ""
    }

    private func group<C: View>(_ t: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t).font(.app(15, .semibold)).foregroundStyle(Color.sectionInk)
            c()
        }
    }

    private func chip(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy, action) } label: {
            Text(t).font(.app(15, .semibold)).foregroundStyle(on ? .white : Color.ink)
                .padding(.horizontal, 16).frame(height: 40)
                .background(on ? Color.shoalBlue : .white.opacity(0.85), in: .capsule)
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct ProfileSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var id: String
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(id == "you" ? "About you" : "About \(store.name(id))").font(.title(30)).foregroundStyle(Color.navy)
                    Text("The family sees this on your page.").font(.body15).foregroundStyle(Color.muted)
                    ProfileForm(id: id)
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AppBackground())
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss(); store.say("Saved") }.fontWeight(.semibold) } }
        }
    }
}
