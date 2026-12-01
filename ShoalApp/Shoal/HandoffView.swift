import SwiftUI

struct HandoffView: View {
    @Environment(Store.self) private var store
    var id: String
    var step: Int?
    @State private var note = ""
    @State private var byPebble = false
    @State private var started = false

    @State private var pick: String?      // a person's id, or "all"
    @State private var once = true

    var body: some View {
        if let t = store.task(id) {
            let s = step.flatMap { t.steps.indices.contains($0) ? t.steps[$0] : nil }
            let able = store.people.filter { $0.id != t.who && store.canTake($0, t) }
            let suggested = store.pebblePick(t)?.p
            let ordered = (suggested.map { [$0] } ?? []) + able.filter { $0.id != suggested?.id }
            let target = pick.flatMap { $0 == "all" ? nil : store.person($0) }
            let owned = t.who != nil && s == nil
            let label = pick == nil ? "Pick someone" : pick == "all" ? "Ask everyone" : "Ask \(target?.name ?? "")"

            Page {
                Text(s != nil ? "Get help with a step" : owned ? "Hand off" : "Find someone")
                    .font(.title()).foregroundStyle(Color.navy)

                HStack(spacing: 14) {
                    t.stone(base: 28).frame(width: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s?.n ?? t.n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                        Text(t.dueLabel.capFirst).font(.meta).foregroundStyle(Color.muted)
                    }
                    Spacer()
                }
                .glassCard(radius: 18, padding: 12)

                if owned {
                    HStack(spacing: 10) {
                        choice("Just this once", t.who == "you" ? "Stays in your jar" : "Stays in \(store.name(t.who))'s jar", on: once) { once = true }
                        choice("From now on", "Moves to their jar", on: !once) { once = false }
                    }
                    .padding(.top, 4)
                }

                Text("Who").font(.app(14, .semibold)).foregroundStyle(Color.sectionInk).padding(.top, 8).padding(.horizontal, 4)
                VStack(spacing: 0) {
                    ForEach(ordered) { p in
                        let n = store.mine(p.id).filter { !$0.done }.count
                        row(on: pick == p.id) { pick = p.id } content: {
                            Avatar(p: p, size: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(p.name).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                                    if p.id == suggested?.id {
                                        Text("Pebble's pick").font(.app(11.5, .semibold)).foregroundStyle(Color.pearlInk)
                                            .padding(.horizontal, 7).padding(.vertical, 2).background(Color.pearlInk.opacity(0.1), in: .capsule)
                                    }
                                }
                                Text("\(plural(n, "task"))\(p.remote ? " · far away" : "")").font(.meta).foregroundStyle(Color.muted)
                            }
                        }
                        Divider()
                    }
                    if able.count > 1 {
                        row(on: pick == "all") { pick = "all" } content: {
                            HStack(spacing: -14) { ForEach(able.prefix(2)) { Avatar(p: $0, size: 26) } }.frame(width: 38, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Anyone who can").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                                Text("First yes takes it").font(.meta).foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
                .glassCard(padding: 8)

                Text("Note").font(.app(14, .semibold)).foregroundStyle(Color.sectionInk).padding(.top, 8).padding(.horizontal, 4)
                TextField("Anything they should know?", text: $note, axis: .vertical)
                    .lineLimit(2...5).font(.body15)
                    .padding(14)
                    .background(.white.opacity(0.85), in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(hex: 0xdde1e6)))
                if byPebble { Text("Written by Pebble. Edit anything.").font(.app(12)).foregroundStyle(Color.pearlInk).padding(.horizontal, 4) }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { store.back() } label: {
                        Image(systemName: "arrow.left").font(.system(size: 16, weight: .medium)).foregroundStyle(Color.ink)
                    }
                    .accessibilityLabel("Back")
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    if let target {
                        Text(target.tier == .main && !target.remote ? "\(target.name) gets it in the app" : "We'll text \(target.name)")
                            .font(.app(12.5)).foregroundStyle(Color.muted)
                    }
                    Button(label) { send(t, able: able) }
                        .buttonStyle(PrimaryButton(enabled: pick != nil))
                        .disabled(pick == nil)
                }
                .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 6)
                .background(LinearGradient(colors: [Color(hex: 0xf0f7ff, 0), Color(hex: 0xf0f7ff, 0.95)], startPoint: .top, endPoint: .center))
            }
            .onAppear {
                // Pebble picks someone and writes the note, so most hand-offs are one tap.
                guard !started else { return }
                started = true
                if let p = store.handPick { pick = p; store.handPick = nil } else { pick = suggested?.id }
                if store.pebbleOn { note = store.pebbleNote(t, step: s?.n); byPebble = true }
                if !owned { once = false }
            }
        }
    }

    private func send(_ t: CareTask, able: [Person]) {
        guard let pick else { return }
        let to = pick == "all" ? able.map(\.id) : [pick]
        store.sendHandoff(id, to: to, note: note, step: step, byPebble: byPebble, once: once)
        store.back()
    }

    private func choice(_ a: String, _ b: String, on: Bool, _ act: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { act() } } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(a).font(.app(15, .semibold)).foregroundStyle(on ? Color.shoalBlue : Color.ink)
                Text(b).font(.app(12.5)).foregroundStyle(Color.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(.white.opacity(on ? 0.95 : 0.55), in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(on ? Color.shoalBlue : Color(hex: 0xdde1e6), lineWidth: on ? 2 : 1))
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func row<C: View>(on: Bool, _ action: @escaping () -> Void, @ViewBuilder content: () -> C) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            HStack(spacing: 12) {
                content()
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22))
                    .foregroundStyle(on ? Color.shoalBlue : Color(hex: 0xc4c8ce))
            }
            .padding(.horizontal, 8).padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
