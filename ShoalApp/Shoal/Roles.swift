import SwiftUI

// "See Shoal as someone else": what the nurse, the trusted circle, a kid and a volunteer each see.
// Matches the web's roles.js. Opens over the app with a bar to switch or go back to your own view.
// Also the tour (web tour.js), as cards that walk through the tabs.

enum Role: String, Identifiable, CaseIterable {
    case main, nurse, doula, trusted, publicCode, kid, volunteer
    var id: String { rawValue }
    var who: String { ["main": "You", "nurse": "Ana", "doula": "Maya", "trusted": "Nora", "publicCode": "Anyone", "kid": "Leo", "volunteer": "A volunteer"][rawValue]! }
    var label: String { ["main": "Main caregiver", "nurse": "Hospice nurse", "doula": "Doula", "trusted": "Trusted circle", "publicCode": "Public code", "kid": "Kid or teen", "volunteer": "Volunteer code"][rawValue]! }
    var sees: String { [
        "main": "The whole plan, every jar, and the care page.",
        "nurse": "The jars, meds, questions and how-tos. View only.",
        "doula": "The jars, care notes and questions. View only.",
        "trusted": "Her own tasks and light ones she can pick up. No medical details.",
        "publicCode": "A page anyone with the code can open. No account.",
        "kid": "Their own small jobs, in plain words. Never urgent.",
        "volunteer": "Only tasks the family shares. No names, no address.",
    ][rawValue]! }
    var img: String? { [.main: "avatar-you", .trusted: "avatar-nora", .nurse: "avatar-ana", .doula: "avatar-maya", .kid: "avatar-leo"][self] }
}

struct Visit: Identifiable, Hashable {
    let id: String
    var at: Date
    var home: String?    // who said they'll be home
    var done = false
    var note = ""
}

// The main caregiver's name in the shared views, as in the mockups.
let FAMILY = "Laura"

func demoVisits() -> [Visit] {
    func at(_ d: Int, _ h: Int) -> Date { Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: addDays(d))! }
    return [Visit(id: "v1", at: at(0, 10), home: "mom", done: true, note: "Comfortable today. Ate a little breakfast."),
            Visit(id: "v2", at: at(2, 10), home: "mom"),
            Visit(id: "v3", at: at(4, 14))]
}

struct RoleSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Role.allCases) { r in
                        let current = (store.role ?? .main) == r
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.role = r == .main ? nil : r }
                        } label: {
                            HStack(spacing: 12) {
                                if let img = r.img {
                                    Image(img).resizable().scaledToFill().frame(width: 36, height: 36).clipShape(.circle)
                                } else {
                                    Text(String(r.who.prefix(1))).font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                                        .frame(width: 36, height: 36).background(Color.blueTint, in: .circle)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r == .main ? r.label : "\(r.label) · \(r == .nurse ? store.nurseName : r.who)").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                                    Text(r.sees).font(.meta).foregroundStyle(Color.muted)
                                }
                                Spacer(minLength: 4)
                                if current { Image(systemName: "checkmark").foregroundStyle(Color.shoalBlue) }
                            }
                        }
                    }
                } footer: { Text("Pick one to see what they see.") }
                Section("Screens") {
                    screen("heart.text.square.fill", "Thank-yous", .thanks)
                    screen("message.fill", "Invite text", .inviteText)
                }
            }
            .navigationTitle("See Shoal as…").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func screen(_ icon: String, _ n: String, _ r: Route) -> some View {
        Button {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.role = nil; store.go(r) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 16)).foregroundStyle(Color.shoalBlue)
                    .frame(width: 36, height: 36).background(Color.blueTint, in: .circle)
                Text(n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
            }
        }
    }
}

struct RoleView: View {
    @Environment(Store.self) private var store
    var role: Role
    @State private var switching = false

    var body: some View {
        NavigationStack {
            Group {
                switch role {
                case .nurse: NurseView()
                case .doula: NurseView(id: "maya")
                case .trusted: TrustedView()
                case .publicCode: PublicView()
                case .kid: KidView()
                default: VolunteerView()
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { bar }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { _ in CareView(nurse: true) }
        }
        .modifier(SheetToast())
        .sheet(isPresented: $switching) { RoleSheet() }
    }

    private var bar: some View {
        HStack(spacing: 10) {
            (Text("Viewing as ") + Text(role == .nurse ? store.nurseName : role.who).bold() + Text(" · \(role.label)"))
                .font(.app(14)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            Button("Switch") { switching = true }.font(.app(14, .semibold))
            Button { store.role = nil } label: {
                Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.ink)
                    .frame(width: 32, height: 32).background(.white.opacity(0.8), in: .circle)
            }
            .accessibilityLabel("Back to your view")
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 6)
        .background(.ultraThinMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(.white.opacity(0.9)))
        .padding(.horizontal, 12).padding(.bottom, 6)
    }
}

private func title(_ t: String, eyebrow: String? = nil, sub: String? = nil) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        if let eyebrow { Eyebrow(text: eyebrow) }
        Text(t).font(.title(30)).foregroundStyle(Color.navy)
        if let sub { Text(sub).font(.body15).foregroundStyle(Color.muted) }
    }
    .padding(.top, 8)
}

private func seesNote(_ s: String) -> some View {
    HStack(alignment: .top, spacing: 8) {
        Image(systemName: "eye").font(.system(size: 13)).foregroundStyle(Color.muted).padding(.top, 2)
        Text(s).font(.app(13.5)).foregroundStyle(Color.muted)
    }
    .padding(.horizontal, 4).padding(.top, 14)
}

private func smallButton(_ l: String, filled: Bool = true, _ a: @escaping () -> Void) -> some View {
    Button(l, action: a)
        .font(.app(14, .semibold)).foregroundStyle(filled ? .white : Color.shoalBlue)
        .padding(.horizontal, 14).frame(height: 34)
        .background(filled ? Color.shoalBlue : Color.blueTint, in: .capsule)
        .buttonStyle(Pressable())
}

private func taskRow(_ n: String, _ m: String, @ViewBuilder trailing: () -> some View) -> some View {
    HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 2) {
            Text(n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
            Text(m).font(.meta).foregroundStyle(Color.muted)
        }
        Spacer(minLength: 4)
        trailing()
    }
    .padding(.vertical, 10)
}

// MARK: - Nurse

struct NurseView: View {
    @Environment(Store.self) private var store
    var id: String? = nil   // a doula or aide; the nurse by default
    @State private var visit: Visit?
    @State private var answering: VisitQ?
    @State private var checking: Skill?
    @State private var log = false
    @State private var jar: Person?

    var body: some View {
        if let n = id.flatMap(store.member) ?? store.nurse { content(n) } else {
            Page { title("No nurse yet", sub: "Add one from Circle first.") }
        }
    }

    private func content(_ n: TeamMember) -> some View {
        let qs = store.visitQs.sorted { ($0.answer == nil ? 0 : 1) < ($1.answer == nil ? 0 : 1) }
        let open = qs.filter { $0.answer == nil }.count
        return Page {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Hi, \(n.name)").font(.title(32)).foregroundStyle(Color.navy)
                    Text("\(LOVED)'s care team").font(.body15).foregroundStyle(Color.muted)
                }
                Spacer()
                RoleDot(role: n.role, name: n.name, size: 50)
            }
            .padding(.top, 8)

            if n.id == store.nurse?.id, let v = store.nextVisit { visitCard(v) }

            if n.sees.contains(.jars) { jars }

            if n.sees.contains(.questions) {
                SectionH(text: "Questions", trailing: open > 0 ? "\(open) open" : nil)
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(qs) { q in QBubble(q: q, answering: q.answer == nil && n.id == store.nurse?.id ? { answering = q } : nil, nurseSide: true) }
                    if qs.isEmpty { Text("No questions yet.").font(.meta).foregroundStyle(Color.muted) }
                }
                .glassCard(padding: 14)
            }

            if n.sees.contains(.meds) && !store.meds.isEmpty {
                SectionH(text: "Meds", trailing: "Last 24 hr")
                VStack(spacing: 0) {
                    ForEach(store.meds) { m in medLine(m); RowSep() }
                    Button { log = true } label: {
                        HStack { Text("Full dose log").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue); Spacer(); Chevron() }
                            .padding(.vertical, 12).contentShape(.rect)
                    }
                    .buttonStyle(Pressable())
                }
                .glassCard(padding: 12)
            }

            if n.sees.contains(.howtos) && n.role.clinical {
                SectionH(text: "How-tos", trailing: "\(store.skills.filter { $0.checkedBy != nil }.count) of \(store.skills.count) checked")
                VStack(spacing: 0) {
                    ForEach(store.skills) { s in
                        if s.id != store.skills.first?.id { RowSep() }
                        Button { checking = s } label: {
                            HStack(spacing: 12) {
                                Image(systemName: s.checkedBy == nil ? "seal" : "checkmark.seal.fill")
                                    .font(.system(size: 16, weight: .medium)).foregroundStyle(s.checkedBy == nil ? Color.amber : Color.shoalBlue)
                                    .frame(width: 38, height: 38).background(s.checkedBy == nil ? Color.amber.opacity(0.14) : Color.blueTint, in: .circle)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink).lineLimit(1)
                                    Text(s.checkedBy == nil ? "Needs your check" : "\(s.shown.count) of \(store.mainPeople.count) shown")
                                        .font(.meta).foregroundStyle(s.checkedBy == nil ? Color.amber : Color.muted)
                                }
                                Spacer(minLength: 4)
                                ShownStack(s: s)
                                Chevron()
                            }
                            .padding(.vertical, 10).contentShape(.rect)
                        }
                        .buttonStyle(Pressable())
                    }
                }
                .glassCard(padding: 12)
            }

            if n.sees.contains(.notes) {
                NavigationLink(value: "care") {
                    HStack(spacing: 12) {
                        Image(systemName: "list.clipboard").font(.system(size: 16, weight: .medium)).foregroundStyle(Color.shoalBlue)
                            .frame(width: 38, height: 38).background(Color.blueTint, in: .circle)
                        Text("Care notes and allergies").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                        Spacer(); Chevron()
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(Pressable()).glassCard(padding: 12).padding(.top, 10)
            }

            HStack(spacing: 8) {
                Image(systemName: "eye").font(.system(size: 13)).foregroundStyle(Color.muted)
                Text("View only. Opened from \(FAMILY)'s text.").font(.app(13.5)).foregroundStyle(Color.muted)
            }
            .frame(maxWidth: .infinity).padding(.top, 14)
        }
        .sheet(item: $visit) { VisitSheet(v: $0) }
        .sheet(item: $answering) { AnswerSheet(q: $0) }
        .sheet(item: $checking) { NurseSkillSheet(id: $0.id) }
        .sheet(item: $jar) { JarPeekSheet(p: $0) }
        .sheet(isPresented: $log) { DoseLogSheet(nurse: true) }
    }

    private func visitCard(_ v: Visit) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Next visit").font(.app(13, .semibold)).foregroundStyle(.white.opacity(0.7))
                    Text(visitWhen(v.at)).font(.title(24)).foregroundStyle(.white)
                }
                Spacer(minLength: 8)
                if let h = v.home {
                    VStack(spacing: 4) {
                        Avatar(p: store.person(h), size: 38).overlay(Circle().strokeBorder(.white, lineWidth: 2))
                        Text("\(store.name(h)) home").font(.app(12, .semibold)).foregroundStyle(.white.opacity(0.85))
                    }
                } else {
                    Text("No one home yet").font(.app(12.5, .semibold)).foregroundStyle(Color(hex: 0x5a3c05))
                        .padding(.horizontal, 10).padding(.vertical, 5).background(Color(hex: 0xf6d27c), in: .capsule)
                }
            }
            Button { visit = v } label: {
                Text("Check in after the visit").font(.app(15, .semibold)).foregroundStyle(Color.navy)
                    .frame(maxWidth: .infinity, minHeight: 46).background(.white, in: .capsule)
            }
            .buttonStyle(Pressable())
        }
        .padding(18)
        .background(LinearGradient(colors: [Color(hex: 0x2070d9), Color(hex: 0x13315d)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: 24))
        .shadow(color: Color(hex: 0x13315d, 0.18), radius: 14, y: 8)
    }

    // The family's jars, view only: who's carrying the most is who to check on.
    @ViewBuilder private var jars: some View {
        let ppl = store.mainPeople.filter { !$0.invited }
        let w: CGFloat = ppl.count > 4 ? 300 / CGFloat(ppl.count) : 62
        let heavy = ppl.filter { store.load($0.id) > $0.cap }.max { store.load($0.id) < store.load($1.id) }
        SectionH(text: "The family", trailing: "This week")
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(ppl) { p in
                    Button { jar = p } label: {
                        VStack(spacing: 4) {
                            Jar(who: p.id, width: w)
                            Text(p.id == "you" ? FAMILY : p.name).font(.app(13, .semibold)).foregroundStyle(Color.ink)
                            Text("\(store.load(p.id)) hr").font(.app(12)).monospacedDigit()
                                .foregroundStyle(store.load(p.id) > p.cap ? Color.amber : Color.muted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(Pressable())
                }
            }
            if let h = heavy {
                HStack(spacing: 8) {
                    Image(systemName: "heart.fill").font(.system(size: 13)).foregroundStyle(Color.amber)
                    Text("\(h.id == "you" ? FAMILY : h.name) is carrying the most. Worth a check-in.")
                        .font(.app(14)).foregroundStyle(Color.ink)
                }
                .padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.amber.opacity(0.1), in: .rect(cornerRadius: 14))
            }
        }
        .glassCard(padding: 14)
    }

    // A med and its doses since yesterday. Doses closer than the plan allows are flagged.
    private func medLine(_ m: Med) -> some View {
        let ds = store.doses.filter { $0.med == m.id && $0.at > Date().addingTimeInterval(-86400) }.sorted { $0.at < $1.at }
        let who: (String) -> String = { $0 == "you" ? FAMILY : store.name($0) }
        let gaps = zip(ds, ds.dropFirst()).map { $1.at.timeIntervalSince($0.at) / 3600 }
        let close = m.prn ? gaps.filter { $0 < Double(m.every) }.min() : nil
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(m.name) \(m.amt)").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                Spacer()
                Text(m.prn ? "Every \(m.every) hr as needed" : m.time).font(.meta).foregroundStyle(Color.muted)
            }
            if let last = ds.last {
                Text(m.prn ? "\(plural(ds.count, "dose")) · last \(ago(last.at)) by \(who(last.by))" : "Given \(clock(last.at)) by \(who(last.by))")
                    .font(.meta).foregroundStyle(Color.muted)
            } else {
                Text(m.prn ? "None given" : "Not logged today").font(.meta).foregroundStyle(Color.muted)
            }
            if let c = close {
                Label("2 doses \(String(format: "%g", (c * 2).rounded() / 2)) hr apart. Plan says \(m.every).", systemImage: "exclamationmark.triangle.fill")
                    .font(.app(13.5, .semibold)).foregroundStyle(Color(hex: 0x8a5d0c))
                    .padding(.horizontal, 10).padding(.vertical, 6).background(Color(hex: 0xf6d27c, 0.3), in: .capsule)
            }
        }
        .padding(.vertical, 10)
    }
}

struct AnswerSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var q: VisitQ
    @State private var text = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Avatar(p: store.person(q.by), size: 26)
                Text(q.by == "you" ? FAMILY : store.name(q.by)).font(.app(14, .semibold)).foregroundStyle(Color.muted)
            }
            Text(q.q).font(.title(24)).foregroundStyle(Color.navy)
            FlowChips(items: ["That's normal now.", "I'll show you at the visit.", "Call me tonight.", "Call hospice if it gets worse."]) { c in
                let t = text.trimmingCharacters(in: .whitespaces)
                text = t.isEmpty ? c : "\(t) \(c)"
            }
            TextField("Your answer", text: $text, axis: .vertical)
                .lineLimit(3...6).font(.body15).padding(14)
                .background(.white.opacity(0.9), in: .rect(cornerRadius: 14))
            Button("Send to the family") {
                store.answerVisit(q.id, text.trimmingCharacters(in: .whitespacesAndNewlines))
                dismiss()
            }
            .buttonStyle(PrimaryButton(enabled: !text.trimmingCharacters(in: .whitespaces).isEmpty))
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            Spacer()
        }
        .padding(24)
        .background(AppBackground())
        .presentationDetents([.medium, .large])
    }
}

// The nurse checks a how-to's steps and marks who they've shown in person.
struct NurseSkillSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var id: String
    @State private var steps: [String] = []

    var body: some View {
        NavigationStack {
            if let s = store.skill(id) {
                List {
                    Section {
                        ForEach(steps.indices, id: \.self) { i in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(i + 1)").font(.app(15, .bold)).foregroundStyle(Color.shoalBlue)
                                TextField("Step", text: $steps[i], axis: .vertical).font(.app(16))
                            }
                        }
                        .onDelete { steps.remove(atOffsets: $0) }
                        Button { steps.append("") } label: { Label("Add a step", systemImage: "plus") }
                    } header: { Text("Steps") } footer: { Text("Be exact: how much, how often, what to watch for.") }
                    Section {
                        ForEach(store.mainPeople) { p in
                            Toggle(isOn: Binding(get: { store.skill(id)?.shown.contains(p.id) == true }, set: { _ in store.toggleShown(id, p.id) })) {
                                HStack(spacing: 10) { Avatar(p: p, size: 28); Text(p.id == "you" ? FAMILY : p.name) }
                            }
                            .tint(Color(hex: 0x2070d9))
                        }
                    } header: { Text("Shown in person") }
                    Section {
                        Button(s.checkedBy == nil ? "Mark steps as checked" : "Save and check again") {
                            store.checkSkill(id, steps: steps); dismiss()
                        }
                        .font(.app(16, .semibold))
                    }
                }
                .navigationTitle(s.n).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
                .onAppear { if steps.isEmpty { steps = s.steps } }
            }
        }
        .presentationDetents([.large])
    }
}

struct VisitSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var v: Visit
    @State private var text = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How was the visit?").font(.title(26)).foregroundStyle(Color.navy)
            Text("The family gets this right away.").font(.meta).foregroundStyle(Color.muted)
            FlowChips(items: ["Comfortable today", "Needs more pillows", "Running low on chux pads", "Pain seemed worse at night", "Call me tonight"]) { c in
                let t = text.trimmingCharacters(in: .whitespaces)
                text = t.isEmpty ? "\(c)." : "\(t.hasSuffix(".") ? t : t + ".") \(c)."
            }
            TextField("Anything else they should know?", text: $text, axis: .vertical)
                .lineLimit(3...6).font(.body15).padding(14)
                .background(.white.opacity(0.9), in: .rect(cornerRadius: 14))
            Button("Send to the family") {
                if let i = store.visits.firstIndex(where: { $0.id == v.id }) {
                    store.visits[i].done = true
                    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    store.visits[i].note = t.isEmpty ? "Visit done. All okay." : t
                    store.readVisitNote(store.visits[i].note)
                }
                dismiss(); store.say("Sent. The family will see it in notifications.")
            }
            .buttonStyle(PrimaryButton())
            Spacer()
        }
        .padding(24)
        .background(AppBackground())
        .presentationDetents([.medium, .large])
    }
}

struct FlowChips: View {
    var items: [String]
    var tap: (String) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(stride(from: 0, to: items.count, by: 2).map { Array(items[$0..<min($0 + 2, items.count)]) }, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { c in
                        Button(c) { tap(c) }
                            .font(.app(14, .semibold)).foregroundStyle(Color.ink)
                            .padding(.horizontal, 12).frame(height: 34)
                            .background(.white.opacity(0.85), in: .capsule)
                            .buttonStyle(Pressable())
                    }
                }
            }
        }
    }
}

// One family member's jar for the care team: what's in it, nothing to change.
struct JarPeekSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var p: Person
    var body: some View {
        let ts = store.mine(p.id).sorted { ($0.done ? 1 : 0, $0.date) < ($1.done ? 1 : 0, $1.date) }
        let left = ts.filter { !$0.done }.count
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Jar(who: p.id, width: 110).padding(.top, 8)
                    Text("\(plural(left, "task")) left · \(store.load(p.id)) hr this week").font(.app(14)).foregroundStyle(Color.muted)
                    VStack(spacing: 0) {
                        ForEach(ts) { t in
                            if t.id != ts.first?.id { RowSep() }
                            HStack(spacing: 12) {
                                t.stone(base: 26).frame(width: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.n).font(.app(15, .semibold)).foregroundStyle(t.done ? Color.muted : Color.ink).strikethrough(t.done, color: .muted)
                                    Text(t.done ? (t.doneAt ?? "Done") : t.dueLabel).font(.meta).foregroundStyle(t.urgent && !t.done ? Color.amber : Color.muted)
                                }
                                Spacer(minLength: 4)
                                if t.done { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.shoalBlue) }
                            }
                            .padding(.vertical, 10)
                        }
                    }
                    .glassCard(padding: 12)
                }
                .padding(16)
            }
            .background(AppBackground())
            .navigationTitle(p.id == "you" ? "\(FAMILY)'s jar" : "\(p.name)'s jar").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Trusted circle

struct TrustedView: View {
    @Environment(Store.self) private var store
    struct Item: Identifiable { let id: String; var n: String; var meta: String; var icon: String; var who: String?; var done = false }
    @State private var yours = [Item(id: "groc", n: "Order groceries for Sat", meta: "Due Sat", icon: "cart", who: "nora")]
    @State private var shared = [
        Item(id: "chair", n: "Pick up shower chair", meta: "Sat · from the medical store", icon: "shippingbox", who: nil),
        Item(id: "drive", n: "Drive to Thursday visit", meta: "Thu 1:30 PM", icon: "car", who: nil),
    ]

    var body: some View {
        let note = store.thankNotes.first { $0.from == "you" && $0.to == "nora" }
        let helped = 3 + yours.filter(\.done).count
        Page {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Hi Nora").font(.title(32)).foregroundStyle(Color.navy)
                    Text("Helping \(FAMILY)'s family").font(.body15).foregroundStyle(Color.muted)
                }
                Spacer()
                Avatar(p: store.person("nora"), size: 50)
            }
            .padding(.top, 8)

            HStack(spacing: 10) {
                stat("\(helped)", "times helped", "heart.fill")
                stat("\(yours.filter { !$0.done }.count)", "to do", "tray.full")
            }

            if let n = note {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image("avatar-you").resizable().scaledToFill().frame(width: 28, height: 28).clipShape(.circle)
                        Text("\(FAMILY) says thank you").font(.app(15, .semibold)).foregroundStyle(Color.ink)
                        Spacer()
                        Text("Just now").font(.meta).foregroundStyle(Color.muted)
                    }
                    if let img = n.image { PhotoFill(image: Image(uiImage: img), height: 220) }
                    if let b = n.body { Text("“\(b)”").font(.title(20)).foregroundStyle(Color.navy).fixedSize(horizontal: false, vertical: true) }
                    if let v = n.voice { VoicePill(clip: v) }
                }
                .glassCard(padding: 14)
                .transition(.opacity)
            }

            SectionH(text: "Yours")
            VStack(spacing: 10) {
                ForEach(yours) { t in
                    card(t) {
                        if t.done {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(Color.shoalBlue)
                                .transition(.scale.combined(with: .opacity))
                        } else {
                            smallButton("Done") { done(t.id) }
                        }
                    }
                }
            }

            SectionH(text: "Up for grabs", trailing: shared.isEmpty ? nil : "\(shared.count) open")
            VStack(spacing: 10) {
                ForEach(shared) { t in card(t) { smallButton("Take", filled: false) { take(t.id) } } }
                if shared.isEmpty {
                    Text("All taken. Thank you.").font(.meta).foregroundStyle(Color.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 16).glassCard(padding: 0)
                }
            }

            if note == nil {
                HStack(alignment: .top, spacing: 10) {
                    Image("avatar-you").resizable().scaledToFill().frame(width: 30, height: 30).clipShape(.circle)
                    Text("“Thank you for the groceries last week. \(LOVED) loved the peaches.”")
                        .font(.app(15)).foregroundStyle(Color.ink)
                        .padding(.horizontal, 13).padding(.vertical, 9)
                        .background(Color(hex: 0x13315d, 0.06),
                                    in: UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 18))
                }
                .padding(.top, 18)
            }

            HStack(spacing: 8) {
                Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(Color.muted)
                Text("You only see what the family shares.").font(.app(13.5)).foregroundStyle(Color.muted)
            }
            .frame(maxWidth: .infinity).padding(.top, 14)
        }
    }

    private func stat(_ n: String, _ l: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 15)).foregroundStyle(Color.shoalBlue)
                .frame(width: 34, height: 34).background(Color.blueTint, in: .circle)
            VStack(alignment: .leading, spacing: 0) {
                Text(n).font(.app(20, .semibold)).foregroundStyle(Color.navy).monospacedDigit().contentTransition(.numericText())
                Text(l).font(.app(12.5)).foregroundStyle(Color.muted).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .glassCard(padding: 12)
    }

    private func card(_ t: Item, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: t.icon).font(.system(size: 18, weight: .medium)).foregroundStyle(t.done ? Color.muted : Color.shoalBlue)
                .frame(width: 44, height: 44).background(Color.blueTint, in: .rect(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text(t.n).font(.app(16, .semibold)).foregroundStyle(t.done ? Color.muted : Color.ink).strikethrough(t.done, color: .muted)
                Text(t.meta).font(.meta).foregroundStyle(Color.muted)
            }
            Spacer(minLength: 4)
            trailing()
        }
        .glassCard(padding: 14)
    }

    private func done(_ id: String) {
        guard let i = yours.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.snappy) { yours[i].done = true }
        store.say("Done. \(FAMILY) can see it.")
    }
    private func take(_ id: String) {
        guard let i = shared.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.snappy) { var t = shared.remove(at: i); t.who = "nora"; yours.append(t) }
        store.say("It's yours. Thank you, Nora.")
    }
}

// MARK: - Public code, no account

struct PublicView: View {
    @Environment(Store.self) private var store
    @State private var given = 20
    @State private var givers = 2
    @State private var giving = false
    @State private var list = false
    @State private var chair = false
    private let goal = 40

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 12) {
                Text("Help \(FAMILY)'s family").font(.title(32)).foregroundStyle(Color.navy)
                HStack(alignment: .top, spacing: 10) {
                    Rectangle().fill(Color.shoalBlue.opacity(0.35)).frame(width: 3)
                    Text("“We're caring for our dad at home. A few small things would really help this month.”")
                        .font(.title(18)).italic().foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 8)

            SectionH(text: "Things you can do from anywhere")
            VStack(spacing: 0) {
                thing("basket.fill", Color(hex: 0x3f8f5a), "Groceries from our list", "Delivered by Sat", "See list") { list = true }
                RowSep()
                thing("chair.fill", Color(hex: 0x2070d9), "Shower chair", "From our wish list", "See item") { chair = true }
            }
            .glassCard(padding: 14)

            VStack(alignment: .leading, spacing: 12) {
                Eyebrow(text: "Chip in")
                Text("Gas for hospice visits").font(.app(18, .semibold)).foregroundStyle(Color.ink)
                HStack(alignment: .firstTextBaseline) {
                    Text("$\(given)").font(.title(28)).foregroundStyle(Color.navy).contentTransition(.numericText())
                    Text("of $\(goal)").font(.body15).foregroundStyle(Color.muted)
                    Spacer()
                    Text("\(givers) people have chipped in").font(.app(13.5)).foregroundStyle(Color.muted).contentTransition(.numericText())
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.blueTint)
                        Capsule().fill(Color.shoalBlue).frame(width: g.size.width * min(1, CGFloat(given) / CGFloat(goal)))
                    }
                }
                .frame(height: 10)
                Button(given >= goal ? "Fully covered" : "Give toward gas") { giving = true }
                    .buttonStyle(PrimaryButton()).disabled(given >= goal)
            }
            .glassCard()
            .padding(.top, 8)

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(Color.muted).padding(.top, 2)
                Text("No account needed.").font(.app(13.5)).foregroundStyle(Color.muted)
            }
            .padding(.horizontal, 4).padding(.top, 14)
        }
        .sheet(isPresented: $giving) { GiveSheet(left: goal - given) { amt in
            withAnimation(.snappy) { given = min(goal, given + amt); givers += 1 }
            store.say("Thank you. The family will see it.")
        } }
        .sheet(isPresented: $list) { GroceryListSheet() }
        .sheet(isPresented: $chair) { ChairSheet() }
    }

    private func thing(_ icon: String, _ tint: Color, _ n: String, _ m: String, _ cta: String, _ a: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 22)).foregroundStyle(tint)
                .frame(width: 52, height: 52).background(tint.opacity(0.12), in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                Text(m).font(.meta).foregroundStyle(Color.muted)
            }
            Spacer(minLength: 4)
            smallButton(cta, filled: false, a)
        }
        .padding(.vertical, 10)
    }
}

private struct GiveSheet: View {
    @Environment(\.dismiss) private var dismiss
    var left: Int
    var give: (Int) -> Void
    @State private var amt = 10
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Gas for hospice visits").font(.title(24)).foregroundStyle(Color.navy)
            HStack(spacing: 10) {
                ForEach([5, 10, 20].filter { $0 <= max(left, 5) }, id: \.self) { a in
                    Button("$\(a)") { amt = a }
                        .font(.app(16, .semibold)).foregroundStyle(amt == a ? .white : Color.shoalBlue)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(amt == a ? Color.shoalBlue : Color.blueTint, in: .capsule)
                        .buttonStyle(Pressable())
                }
            }
            Button("Give $\(amt)") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { give(amt) } }
                .buttonStyle(PrimaryButton())
            Text("Prototype only. No real payment.").font(.app(13)).foregroundStyle(Color.muted).frame(maxWidth: .infinity)
        }
        .padding(24)
        .presentationDetents([.height(300)])
    }
}

private struct GroceryListSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var got: Set<String> = []
    private let items = ["Peaches", "Greek yogurt", "Applesauce cups", "Ginger ale", "Saltines", "Bananas", "Soft bread"]
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(items, id: \.self) { i in
                        Button { if got.contains(i) { got.remove(i) } else { got.insert(i) } } label: {
                            HStack {
                                Image(systemName: got.contains(i) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(got.contains(i) ? Color.shoalBlue : Color.muted)
                                Text(i).font(.app(16)).foregroundStyle(Color.ink)
                            }
                        }
                    }
                } footer: { Text("Delivered by Sat") }
                Section {
                    Button(got.isEmpty ? "I'll get the whole list" : "I'll get \(got.count) of these") {
                        dismiss(); store.say("Thank you. The family will see it.")
                    }
                    .font(.app(16, .semibold))
                }
            }
            .navigationTitle("Groceries").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct ChairSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "chair.fill").font(.system(size: 56)).foregroundStyle(Color.shoalBlue)
                .frame(maxWidth: .infinity).frame(height: 150).background(Color.blueTint, in: .rect(cornerRadius: 18))
            Text("Shower chair").font(.title(24)).foregroundStyle(Color.navy)
            Text("With a back and arms. About $45.").font(.body15).foregroundStyle(Color.muted)
            Button("I'll send it") { dismiss(); store.say("Thank you. The family will see it.") }
                .buttonStyle(PrimaryButton())
        }
        .padding(24)
        .presentationDetents([.height(380)])
    }
}

// MARK: - Kid

struct KidView: View {
    @Environment(Store.self) private var store
    @State private var yay: CareTask?
    var body: some View {
        let jobs = store.mine("leo")
        let more = store.active.filter { $0.who == nil && $0.open?.contains(.kid) == true }
        Page {
            title("Hey Leo", sub: "Here's how you're helping \(LOVED) this week.")
            HStack(spacing: 12) {
                Image(systemName: "star.fill").font(.system(size: 20)).foregroundStyle(Color.amber)
                    .frame(width: 44, height: 44).background(Color.amber.opacity(0.14), in: .circle)
                Text("You helped \(jobs.filter(\.done).count + 2) times this week").font(.app(17, .semibold)).foregroundStyle(Color.ink)
            }
            .glassCard()

            SectionH(text: "Your jobs")
            if jobs.isEmpty { Text("No jobs yet.").font(.meta).foregroundStyle(Color.muted) }
            ForEach(jobs) { t in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        t.stone(base: 30).frame(width: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.n).font(.app(18, .semibold)).foregroundStyle(Color.ink)
                            Text(t.dueLabel.prefix(1).uppercased() + t.dueLabel.dropFirst()).font(.meta).foregroundStyle(Color.muted)
                        }
                    }
                    if t.done {
                        Label("Done. Nice work.", systemImage: "checkmark").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                    } else {
                        Button("I did it") {
                            if let i = store.idx(t.id) { withAnimation(.snappy) { store.tasks[i].done = true; store.tasks[i].doneAt = "Today, now" } }
                            yay = store.task(t.id)
                        }
                        .buttonStyle(PrimaryButton())
                    }
                }
                .glassCard()
            }

            if !more.isEmpty {
                SectionH(text: "Want to do one more?")
                VStack(spacing: 0) {
                    ForEach(more) { t in
                        if t.id != more.first?.id { RowSep() }
                        taskRow(t.n, t.dueLabel.prefix(1).uppercased() + t.dueLabel.dropFirst()) {
                            smallButton("I'll do it", filled: false) {
                                if let i = store.idx(t.id) { withAnimation(.snappy) { store.tasks[i].who = "leo" } }
                                store.say("Thanks, Leo. It's yours now.")
                            }
                        }
                    }
                }
                .glassCard(padding: 12)
            }

            seesNote("Leo only sees kid-friendly jobs. Nothing about medicine, money, or how sick his grandpa is.")
        }
        .sheet(item: $yay) { t in
            VStack(spacing: 14) {
                Stone(state: .done, w: t.w, base: 56).padding(.top, 10)
                Text("Nice work, Leo").font(.title(28)).foregroundStyle(Color.navy)
                Text("“\(t.n)” is done. Your stone went dark, so the family knows. Mom will see it too.")
                    .font(.body15).foregroundStyle(Color.muted).multilineTextAlignment(.center)
                Button("Done") { yay = nil }.buttonStyle(PrimaryButton()).padding(.top, 6)
            }
            .padding(24)
            .presentationBackground { AppBackground() }
            .presentationDetents([.medium])
        }
    }
}

// MARK: - Volunteer

struct VolunteerView: View {
    @Environment(Store.self) private var store
    @State private var code = ""
    @State private var naming: VolTask?
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        Page {
            if store.volJoined { joined } else { enter }
        }
        .sheet(item: $naming) { v in
            VStack(alignment: .leading, spacing: 14) {
                Text("What's your first name?").font(.title(26)).foregroundStyle(Color.navy)
                Text("The family sees only this. Nothing else about you.").font(.meta).foregroundStyle(Color.muted)
                TextField("First name", text: $name).textContentType(.givenName).font(.app(17)).padding(14)
                    .background(.white.opacity(0.9), in: .rect(cornerRadius: 14))
                Button("I can help") {
                    let n = name.trimmingCharacters(in: .whitespaces)
                    guard !n.isEmpty else { store.say("Add your first name first"); return }
                    store.volName = n; naming = nil; claim(v)
                }
                .buttonStyle(PrimaryButton())
                Spacer()
            }
            .padding(24).background(AppBackground())
            .modifier(SheetToast())
            .presentationDetents([.medium])
        }
    }

    private var enter: some View {
        VStack(alignment: .leading, spacing: 14) {
            title("Got a code?", sub: "A family shared a code so neighbors and volunteers can help from anywhere. You'll only see remote tasks, never names or addresses.")
            TextField("4-digit code", text: $code)
                .keyboardType(.numberPad).focused($focused)
                .font(.title(30)).multilineTextAlignment(.center).padding(14)
                .background(.white.opacity(0.9), in: .rect(cornerRadius: 16))
                .onChange(of: code) { code = String(code.filter(\.isNumber).prefix(4)) }
            Button("See how I can help") {
                focused = false
                if code != PUBLIC_CODE { store.say("That code didn't work. Try \(PUBLIC_CODE).") }
                else if !store.prefs.publicCode { store.say("This family's code is off right now") }
                else { withAnimation(.snappy) { store.volJoined = true } }
            }
            .buttonStyle(PrimaryButton())
            (Text("For the demo, the code is ") + Text(PUBLIC_CODE).bold() + Text("."))
                .font(.meta).foregroundStyle(Color.muted)
            if !store.prefs.publicCode {
                Text("The family's code is off right now.").font(.meta).foregroundStyle(Color.muted)
                Button("Turn the code on (as the family)") { store.prefs.publicCode = true; store.say("Volunteer code is on") }
                    .font(.app(15, .semibold))
            }
            seesNote("The family turns the code on in People. Volunteers never see names, the address, or medical details.")
        }
    }

    private var joined: some View {
        VStack(alignment: .leading, spacing: 12) {
            title(store.volName.isEmpty ? "How you can help" : "Thanks, \(store.volName)",
                  sub: "A family nearby is caring for someone at home. These are things anyone can do from anywhere.")
            VStack(spacing: 0) {
                if store.volunteerShared.isEmpty { Text("Nothing shared right now. Check back soon.").font(.meta).foregroundStyle(Color.muted).padding(.vertical, 10) }
                ForEach(store.volunteerShared) { v in
                    if v.id != store.volunteerShared.first?.id { RowSep() }
                    taskRow(v.n, v.m) {
                        if v.taken != nil { Text("You've got this one").font(.app(13.5, .semibold)).foregroundStyle(Color.shoalBlue) }
                        else { smallButton("I can help") { if store.volName.isEmpty { naming = v } else { claim(v) } } }
                    }
                }
            }
            .glassCard(padding: 12)
            Button("Use a different code") { withAnimation(.snappy) { store.volJoined = false; code = "" } }
                .font(.app(15, .semibold)).foregroundStyle(Color.muted).frame(maxWidth: .infinity).padding(.top, 6)
        }
    }

    private func claim(_ v: VolTask) {
        if let i = store.volunteerShared.firstIndex(where: { $0.id == v.id }) { store.volunteerShared[i].taken = store.volName }
        store.say("Thanks, \(store.volName). The family will get in touch.")
    }
}

// MARK: - Tour

struct TourStep { let tab: Int; let t: String; let d: String }
let TOUR = [
    TourStep(tab: 0, t: "Welcome to Shoal", d: "A quick look around before you start. It takes about 30 seconds."),
    TourStep(tab: 0, t: "This is Home", d: "Start here each day: what's urgent, who finished what, and how the week looks."),
    TourStep(tab: 0, t: "Who's carrying what", d: "Each person has a jar. Every stone is a task. Pebble spots when one jar gets heavy."),
    TourStep(tab: 0, t: "Up top", d: "Help, your updates, and your settings."),
    TourStep(tab: 1, t: "Circle", d: "Everyone around \(LOVED): family, his care team, trusted friends and volunteers."),
    TourStep(tab: 2, t: "Thanks", d: "Say thank you with a photo or a voice note."),
]

extension Store {
    func startTour() { paths = [[], [], [], [], []]; tab = 0; withAnimation(.snappy) { tourStep = 0 } }
    func moveTour(_ by: Int) {
        let i = (tourStep ?? 0) + by
        withAnimation(.snappy) {
            if i >= TOUR.count || i < 0 { tourStep = nil } else { tourStep = i; tab = TOUR[i].tab }
        }
    }
}

struct TourOverlay: View {
    @Environment(Store.self) private var store
    var i: Int
    var body: some View {
        let s = TOUR[i], last = i == TOUR.count - 1
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.22).ignoresSafeArea().onTapGesture {}
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: "\(i + 1) of \(TOUR.count)")
                Text(s.t).font(.title(24)).foregroundStyle(Color.navy)
                Text(s.d).font(.body15).foregroundStyle(Color.ink)
                HStack {
                    if !last { Button("Skip tour") { withAnimation(.snappy) { store.tourStep = nil } }.font(.app(15, .semibold)).foregroundStyle(Color.muted) }
                    Spacer()
                    if i > 0 { Button("Back") { store.moveTour(-1) }.font(.app(15, .semibold)).padding(.horizontal, 12) }
                    Button(last ? "Got it" : "Next") { store.moveTour(1) }
                        .font(.app(15, .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 20).frame(height: 40).background(Color.shoalBlue, in: .capsule)
                }
                .padding(.top, 6)
            }
            .padding(18)
            .background(.white, in: .rect(cornerRadius: 22))
            .shadow(color: Color(hex: 0x13315d, 0.2), radius: 20, y: 10)
            .padding(.horizontal, 16).padding(.bottom, 96)
            .id(i)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }
}
