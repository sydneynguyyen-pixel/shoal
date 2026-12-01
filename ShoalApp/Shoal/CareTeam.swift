import SwiftUI

// Dad's care team: the hospice nurse, doula, home health aide or social worker.
// Built from what Logan, a hospice nurse, told us:
// - Nurses won't install another app. They open a link from the family's text.
// - They'd rather be an on-call resource than get a task list.
// - Families do medical tasks no one showed them how to do (55% do them, 22% were trained:
//   Caregiving in the US, 2025). So the nurse checks the steps and marks who they've shown in person.

enum CareRole: String, CaseIterable, Identifiable {
    case nurse = "Hospice nurse", doula = "Doula", aide = "Home health aide", social = "Social worker"
    var id: String { rawValue }
    var tint: UInt32 { 0x2070d9 }   // one color for the whole team, matching its ring
    var icon: String { [.nurse: "cross.case.fill", .doula: "hands.and.sparkles.fill", .aide: "figure.and.child.holdinghands", .social: "bubble.left.and.text.bubble.right.fill"][self]! }
    // What they see unless the family changes it.
    var defaults: Set<TeamShare> {
        switch self {
        case .nurse: [.jars, .meds, .notes, .questions, .howtos]
        case .doula: [.jars, .notes, .questions]
        case .aide: [.meds, .notes, .howtos]
        case .social: [.jars, .questions]
        }
    }
    // Only clinical roles check medical how-tos.
    var clinical: Bool { self == .nurse || self == .aide }
}

enum TeamShare: String, CaseIterable, Identifiable {
    case jars, meds, notes, questions, howtos
    var id: String { rawValue }
    var label: String { [.jars: "The family's jars", .meds: "Meds and the dose log", .notes: "Care notes and allergies", .questions: "Your questions", .howtos: "Medical how-tos"][self]! }
    var sub: String { [.jars: "Who's carrying what, so they can help", .meds: "View only", .notes: "Moving, eating, skin, wishes", .questions: "They answer in writing", .howtos: "They check the steps and mark who they've shown"][self]! }
    var icon: String { [.jars: "person.3", .meds: "pills", .notes: "list.clipboard", .questions: "questionmark.bubble", .howtos: "checkmark.seal"][self]! }
}

struct TeamMember: Identifiable, Hashable {
    var id: String
    var name: String
    var role: CareRole
    var phone: String          // digits only
    var when: String = ""      // when they usually visit
    var sees: Set<TeamShare>
    var joined = false         // opened the link
}

struct Skill: Identifiable, Hashable {
    var id: String
    var n: String
    var tasks: [String] = []   // task names this explains
    var steps: [String]
    var checkedBy: String?     // the nurse who checked the steps
    var checkedOn = ""
    var shown: Set<String> = []  // people shown in person
}

struct VisitQ: Identifiable, Hashable {
    var id: String
    var q: String
    var by: String
    var skill: String? = nil
    var answer: String? = nil
}

func demoTeam() -> [TeamMember] {[
    TeamMember(id: "ana", name: "Ana", role: .nurse, phone: "4085550139", when: "Tue & Fri", sees: CareRole.nurse.defaults, joined: true),
    TeamMember(id: "maya", name: "Maya", role: .doula, phone: "4085550184", when: "Wed & Sun", sees: CareRole.doula.defaults, joined: true),
    TeamMember(id: "rosa", name: "Rosa", role: .social, phone: "4085550167", when: "Weekdays", sees: CareRole.social.defaults, joined: true),
]}

func demoSkills() -> [Skill] {[
    Skill(id: "morphine", n: "Give liquid morphine", tasks: ["Comfort meds"],
          steps: ["Check the dose log. Wait 4 hours between doses.", "Draw 0.25 mL into the oral syringe.",
                  "Squeeze it slowly inside his cheek.", "Log it in Shoal right away."],
          checkedBy: "Ana", checkedOn: "Tue", shown: ["mom", "bill"]),
    Skill(id: "pills", n: "Crush pills into applesauce", tasks: ["Morning meds"],
          steps: ["Ask the nurse first. Some pills can't be crushed.", "Crush one pill at a time.",
                  "Mix it into one spoon of applesauce.", "Stay until he's eaten all of it."],
          checkedBy: "Ana", checkedOn: "Tue", shown: ["mom", "you"]),
    Skill(id: "turn", n: "Turn him in bed",
          steps: ["Two people. Use the draw sheet.", "Roll him toward you, onto his side.",
                  "Pillow behind his back and between his knees.", "Every 2 to 3 hours."],
          checkedBy: "Ana", checkedOn: "Fri", shown: ["mom"]),
    Skill(id: "water", n: "Thicken his water",
          steps: ["1 scoop of thickener per cup.", "Stir and wait 1 minute.", "Small sips, sitting up."]),
]}

func demoQs() -> [VisitQ] {[
    VisitQ(id: "q1", q: "Is it normal that he sleeps most of the day now?", by: "bill"),
    VisitQ(id: "q2", q: "Can you show me how to give the morphine?", by: "you", skill: "morphine"),
    VisitQ(id: "q3", q: "He coughs when he drinks. Is the water thick enough?", by: "mom", skill: "water",
           answer: "Try 2 scoops per cup for now. I'll watch him drink on Friday."),
]}

extension Store {
    // The nurse (or the first clinical person) is who "See what they see" opens as.
    var nurse: TeamMember? { careTeam.first { $0.role == .nurse } ?? careTeam.first { $0.role != .social } }
    var nurseName: String { nurse?.name ?? "the nurse" }
    func member(_ id: String) -> TeamMember? { careTeam.first { $0.id == id } }
    func skill(_ id: String) -> Skill? { skills.first { $0.id == id } }
    func skill(forTask n: String) -> Skill? { skills.first { $0.tasks.contains(n) } }
    var nextVisit: Visit? { visits.first { !$0.done } }
    // Help's care team: who's joined, then the hospice doctor.
    var careContacts: [CareContact] {
        careTeam.filter { $0.joined && $0.role != .doula }.prefix(2).map { CareContact(id: $0.id, name: $0.name, role: $0.role == .nurse ? "Nurse" : $0.role.rawValue,
                                                              when: $0.when.isEmpty ? "On call" : $0.when, line: fmtPhone($0.phone), tint: $0.role.tint) }
        + CARE_TEAM.filter { $0.id == "dr" }
    }

    func addMember(_ m: TeamMember) {
        careTeam.append(m)
        say("Sent. \(m.name) is on \(LOVED)'s care team.")
        // They open the link a little later; the family hears about it.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(6))
            guard let i = careTeam.firstIndex(where: { $0.id == m.id }), !careTeam[i].joined else { return }
            careTeam[i].joined = true
            push("\(m.name) opened \(LOVED)'s care page", "\(m.role.rawValue) · no app needed")
        }
    }

    func askVisit(_ q: String, skill: String? = nil) {
        visitQs.append(VisitQ(id: "q\(visitQs.count + 1)\(Int.random(in: 100...999))", q: q, by: "you", skill: skill))
        say("Added for \(nurseName)'s next visit")
    }

    func answerVisit(_ id: String, _ a: String) {
        guard let i = visitQs.firstIndex(where: { $0.id == id }) else { return }
        visitQs[i].answer = a
        push("\(nurseName) answered \(name(visitQs[i].by) == "You" ? "you" : name(visitQs[i].by))", "“\(visitQs[i].q)” \(a)")
    }

    func toggleShown(_ skill: String, _ who: String) {
        guard let i = skills.firstIndex(where: { $0.id == skill }) else { return }
        if skills[i].shown.contains(who) { skills[i].shown.remove(who) } else {
            skills[i].shown.insert(who)
            // Their question about it is answered in person.
            for j in visitQs.indices where visitQs[j].skill == skill && visitQs[j].by == who && visitQs[j].answer == nil {
                visitQs[j].answer = "Shown at the visit."
            }
        }
    }

    func checkSkill(_ id: String, steps: [String]) {
        guard let i = skills.firstIndex(where: { $0.id == id }) else { return }
        skills[i].steps = steps.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        skills[i].checkedBy = nurseName
        skills[i].checkedOn = Date().formatted(.dateTime.weekday(.abbreviated))
        push("\(nurseName) checked “\(skills[i].n)”", "The steps are ready for everyone.")
    }
}

func visitWhen(_ d: Date) -> String {
    let n = daysFromToday(d)
    let day = n == 0 ? "Today" : n == 1 ? "Tomorrow" : d.formatted(.dateTime.weekday(.wide))
    return "\(day) · \(d.formatted(date: .omitted, time: .shortened))"
}

// MARK: - Small pieces

struct RoleDot: View {
    var role: CareRole
    var name: String
    var size: CGFloat = 38
    var body: some View {
        let key = "avatar-" + name.replacingOccurrences(of: "Dr. ", with: "").lowercased()
        Group {
            if UIImage(named: key) != nil {
                Image(key).resizable().scaledToFill()
            } else {
                Text(String(name.replacingOccurrences(of: "Dr. ", with: "").prefix(1)))
                    .font(.app(size * 0.42, .semibold)).foregroundStyle(Color(hex: role.tint))
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(hex: role.tint, 0.13))
            }
        }
        .frame(width: size, height: size).clipShape(.circle)
        .overlay(Circle().strokeBorder(.white, lineWidth: size > 30 ? 2 : 1))
    }
}

// "Checked by Ana · Tue" or "Not checked yet".
struct CheckedTag: View {
    var s: Skill
    var body: some View {
        if let by = s.checkedBy {
            Label("Checked by \(by) · \(s.checkedOn)", systemImage: "checkmark.seal.fill")
                .font(.app(13, .semibold)).foregroundStyle(Color(hex: 0x2070d9))
        } else {
            Label("Not checked by a nurse yet", systemImage: "seal")
                .font(.app(13, .semibold)).foregroundStyle(Color(hex: 0x8a5d0c))
        }
    }
}

struct ShownStack: View {
    @Environment(Store.self) private var store
    var s: Skill
    var body: some View {
        let ps = store.mainPeople.filter { s.shown.contains($0.id) }
        HStack(spacing: -6) { ForEach(ps.prefix(4)) { Avatar(p: $0, size: 22) } }
    }
}

// MARK: - Circle: Dad in the middle, then each ring out

struct CircleMap: View {
    @Environment(Store.self) private var store
    static let family = Color(hex: 0x2070d9), team = Color(hex: 0x4f95ea), trusted = Color(hex: 0x8db9ef), code = Color(hex: 0xa7b4c4)
    var focus: Int? = nil    // 0 family, 1 care team, 2 trusted, 3 code: the rest fade back
    var scale: CGFloat = 1
    private func dim(_ i: Int) -> Double { focus == nil || focus == i ? 1 : 0.28 }

    var body: some View {
        let fam = store.mainPeople.filter { $0.id != "you" }
        let you = store.person("you")
        let trusted = store.people.filter { $0.tier != .main }
        ZStack {
            ring(150, Self.code, dashed: true).opacity(dim(3))
            ring(118, Self.trusted).opacity(dim(2))
            ring(86, Self.team).opacity(dim(1))
            ring(54, Self.family).opacity(dim(0))
            // Family on the inner ring, you first at the top.
            ForEach(Array(([you].compactMap { $0 } + fam).prefix(6).enumerated()), id: \.element.id) { i, p in
                Avatar(p: p, size: 30).opacity(dim(0)).offset(at(54, i, spread: 360 / Double(min(6, fam.count + 1)), start: -45))
            }
            ForEach(Array(store.careTeam.prefix(4).enumerated()), id: \.element.id) { i, m in
                RoleDot(role: m.role, name: m.name, size: 30).opacity((m.joined ? 1 : 0.5) * dim(1))
                    .offset(at(86, i, spread: 44, start: 10))
            }
            ForEach(Array(trusted.prefix(5).enumerated()), id: \.element.id) { i, p in
                Avatar(p: p, size: 26).opacity(dim(2)).offset(at(118, i, spread: 26, start: 205))
            }
            if store.prefs.publicCode {
                Image(systemName: "lock.open.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 26, height: 26).background(Self.code, in: .circle)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2)).opacity(dim(3))
                    .offset(at(150, 0, spread: 0, start: 135))
            }
            Button { store.go(.loved) } label: {
                LovedAvatar(size: 64)
                    .overlay(alignment: .bottom) {
                        HStack(spacing: 3) {
                            Text(LOVED).font(.app(12, .semibold))
                            Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold))
                        }
                        .foregroundStyle(Color.shoalBlue)
                        .padding(.horizontal, 9).frame(height: 22).background(.white, in: .capsule)
                            .shadow(color: Color(hex: 0x13315d, 0.12), radius: 4, y: 2).offset(y: 10)
                    }
            }
            .buttonStyle(Pressable())
            .accessibilityLabel("About \(LOVED)")
        }
        .frame(width: 320, height: 320)
        .scaleEffect(scale)
        .frame(width: 320 * scale, height: 320 * scale)
        .frame(maxWidth: .infinity)
        .animation(.smooth(duration: 0.3), value: focus)
    }

    private func key(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).font(.app(12.5, .semibold)).foregroundStyle(Color.muted)
        }
    }

    private func ring(_ r: CGFloat, _ c: Color, dashed: Bool = false) -> some View {
        Circle()
            .strokeBorder(c.opacity(dashed ? 0.45 : 0.35), style: StrokeStyle(lineWidth: dashed ? 1.5 : 2, dash: dashed ? [4, 6] : []))
            .background(Circle().fill(c.opacity(0.05)))
            .frame(width: r * 2, height: r * 2)
    }

    private func at(_ r: CGFloat, _ i: Int, spread: Double, start: Double) -> CGSize {
        let a = (start + spread * Double(i)) * .pi / 180
        return CGSize(width: cos(a) * r, height: sin(a) * r)
    }
}

// MARK: - Care team page (family side)

struct CareTeamView: View {
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var open: TeamMember?
    @State private var draft = ""

    var body: some View {
        Page {
            Text("Care team").font(.title(32)).foregroundStyle(Color.navy)
            Text("They see the jars, meds and your questions. View only.")
                .font(.body15).foregroundStyle(Color.muted)

            VStack(spacing: 0) {
                ForEach(store.careTeam) { m in
                    MemberRow(m: m) { open = m }
                    RowSep()
                }
                Button { adding = true } label: {
                    Label("Add a nurse, doula or aide", systemImage: "plus").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12).contentShape(.rect)
                }
                .buttonStyle(Pressable())
            }
            .glassCard(padding: 12)

            if let n = store.nurse {
                questions(n)
                howtos()
            }
        }
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { ConnectSheet() }
        .sheet(item: $open) { MemberSheet(id: $0.id) }
    }

    @ViewBuilder private func questions(_ n: TeamMember) -> some View {
        SectionH(text: "Questions for \(n.name)", trailing: store.nextVisit.map { "Visit " + visitWhen($0.at) })
        QuestionBank()
    }

    @ViewBuilder private func howtos() -> some View {
        SectionH(text: "Medical how-tos", trailing: "\(store.skills.filter { $0.checkedBy != nil }.count) checked")
        VStack(spacing: 0) {
            ForEach(store.skills) { s in
                if s.id != store.skills.first?.id { RowSep() }
                Button { store.go(.skill(s.id)) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            CheckedTag(s: s)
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
}

struct MemberRow: View {
    var m: TeamMember
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RoleDot(role: m.role, name: m.name)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                    Text(m.joined ? ([m.role.rawValue, m.when].filter { !$0.isEmpty }.joined(separator: " · ")) : "\(m.role.rawValue) · link sent")
                        .font(.meta).foregroundStyle(Color.muted).lineLimit(1)
                }
                Spacer(minLength: 4)
                if !m.joined { Badge(text: "Invited") }
                Chevron()
            }
            .padding(.vertical, 10).contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }
}

struct QuestionRow: View {
    @Environment(Store.self) private var store
    var q: VisitQ
    var answering: (() -> Void)? = nil   // the nurse's Answer button
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Avatar(p: store.person(q.by), size: 30)
            VStack(alignment: .leading, spacing: 6) {
                Text(q.q).font(.app(15.5)).foregroundStyle(Color.ink)
                if let a = q.answer {
                    HStack(alignment: .top, spacing: 6) {
                        RoleDot(role: store.nurse?.role ?? .nurse, name: store.nurseName, size: 20)
                        Text(a).font(.app(14.5)).foregroundStyle(Color.ink)
                    }
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0x2070d9, 0.08), in: .rect(cornerRadius: 12))
                } else if let answering {
                    Button("Answer", action: answering).font(.app(14, .semibold)).foregroundStyle(Color.shoalBlue)
                } else {
                    Text("\(store.name(q.by)) · waiting").font(.meta).foregroundStyle(Color.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
    }
}

// MARK: - One how-to (family side): big steps, who's been shown

struct SkillView: View {
    @Environment(Store.self) private var store
    var id: String
    var body: some View {
        if let s = store.skill(id) {
            Page {
                Text(s.n).font(.title(30)).foregroundStyle(Color.navy)
                CheckedTag(s: s)
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(s.steps.enumerated()), id: \.offset) { i, st in
                        HStack(alignment: .top, spacing: 14) {
                            Text("\(i + 1)").font(.app(16, .bold)).foregroundStyle(.white)
                                .frame(width: 30, height: 30).background(Color.shoalBlue, in: .circle)
                            Text(st).font(.app(19, .semibold)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .glassCard(padding: 18).padding(.top, 6)

                SectionH(text: "Shown in person")
                VStack(spacing: 0) {
                    ForEach(store.mainPeople) { p in
                        if p.id != store.mainPeople.first?.id { RowSep() }
                        HStack(spacing: 12) {
                            Avatar(p: p, size: 32)
                            Text(p.name).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            Spacer()
                            if s.shown.contains(p.id) {
                                Label("Shown", systemImage: "checkmark.circle.fill").font(.app(14, .semibold)).foregroundStyle(Color(hex: 0x2070d9))
                            } else {
                                Text("Not yet").font(.app(14)).foregroundStyle(Color.muted)
                            }
                        }
                        .padding(.vertical, 10)
                    }
                }
                .glassCard(padding: 12)

                if store.nurse != nil && !s.shown.contains("you") {
                    let asked = store.visitQs.contains { $0.skill == s.id && $0.by == "you" && $0.answer == nil }
                    if asked {
                        Label("Asked for \(store.nurseName)'s next visit", systemImage: "checkmark").font(.app(15, .semibold))
                            .foregroundStyle(Color.muted).frame(maxWidth: .infinity).padding(.top, 8)
                    } else {
                        Button("Ask \(store.nurseName) to show me") {
                            store.askVisit("Can you show me how to \(s.n.prefix(1).lowercased() + s.n.dropFirst())?", skill: s.id)
                        }
                        .buttonStyle(PrimaryButton()).padding(.top, 8)
                    }
                }
            }
            .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        }
    }
}

// On a task page: the how-to that goes with it.
struct SkillLink: View {
    @Environment(Store.self) private var store
    var s: Skill
    var body: some View {
        Button { store.go(.skill(s.id)) } label: {
            HStack(spacing: 12) {
                Image(systemName: s.checkedBy == nil ? "seal" : "checkmark.seal.fill").font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color(hex: s.checkedBy == nil ? 0x8a5d0c : 0x2070d9))
                    .frame(width: 40, height: 40).background(Color(hex: s.checkedBy == nil ? 0xf6d27c : 0x2070d9, 0.14), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text("How to: \(s.n.prefix(1).lowercased() + s.n.dropFirst())").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                    Text(s.checkedBy.map { "Checked by \($0)" + (s.shown.contains("you") ? " · you've been shown" : " · you haven't been shown") } ?? "Not checked by a nurse yet")
                        .font(.meta).foregroundStyle(Color.muted)
                }
                Spacer(minLength: 4)
                Chevron()
            }
            .contentShape(.rect)
        }
        .buttonStyle(Pressable())
        .glassCard(padding: 14)
    }
}

// MARK: - Add someone to the care team

struct ConnectSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var role: CareRole = .nurse
    @State private var name = ""
    @State private var digits = ""
    @State private var phoneFocus = false
    @State private var when = ""
    @State private var sees: Set<TeamShare> = CareRole.nurse.defaults
    @State private var text: String?

    var body: some View {
        let first = name.trimmingCharacters(in: .whitespaces)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if page == 0 { who(first) } else { access(first) }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AppBackground())
            .safeAreaInset(edge: .bottom) {
                Group {
                    if page == 0 {
                        Button("Next") { withAnimation(.snappy) { page = 1 } }
                            .buttonStyle(PrimaryButton(enabled: !first.isEmpty && digits.count == 10))
                            .disabled(first.isEmpty || digits.count != 10)
                    } else {
                        Button { text = invite(first) } label: { Label("Text \(first) the link", systemImage: "message.fill") }
                            .buttonStyle(PrimaryButton())
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 10).background(.ultraThinMaterial)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if page == 1 { Button("Back") { withAnimation(.snappy) { page = 0 } } } else { Button("Cancel") { dismiss() } }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .shareSheet($text, to: [digits]) { via in
            guard via != nil else { return }
            store.addMember(TeamMember(id: "t\(Int(Date().timeIntervalSince1970))", name: first, role: role, phone: digits,
                                       when: when.trimmingCharacters(in: .whitespaces), sees: sees))
            dismiss()
        }
    }

    @ViewBuilder private func who(_ first: String) -> some View {
        Text("Add to \(LOVED)'s care team").font(.title(28)).foregroundStyle(Color.navy)
        Text("They get a link by text. No app to download.").font(.body15).foregroundStyle(Color.muted)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(CareRole.allCases) { r in
                Button { role = r; sees = r.defaults } label: {
                    HStack(spacing: 8) {
                        Image(systemName: r.icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(hex: r.tint))
                        Text(r.rawValue).font(.app(14.5, .semibold)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).frame(height: 48)
                    .background(.white.opacity(role == r ? 1 : 0.7), in: .rect(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(role == r ? Color(hex: r.tint) : .white, lineWidth: role == r ? 2 : 1))
                    .contentShape(.rect)
                }
                .buttonStyle(Pressable())
            }
        }
        field("Name") { TextField("First name", text: $name).textContentType(.givenName).font(.app(17)) }
        field("Mobile") { PhoneField(digits: $digits, focused: $phoneFocus).frame(height: 24) }
        field("Usually visits (optional)") { TextField("Tue & Fri", text: $when).font(.app(17)) }
    }

    @ViewBuilder private func access(_ first: String) -> some View {
        Text("What can \(first) see?").font(.title(28)).foregroundStyle(Color.navy)
        Text("You can change this any time.").font(.body15).foregroundStyle(Color.muted)
        VStack(spacing: 0) {
            ForEach(TeamShare.allCases) { s in
                if s != .jars { RowSep() }
                Toggle(isOn: Binding(get: { sees.contains(s) }, set: { if $0 { sees.insert(s) } else { sees.remove(s) } })) {
                    HStack(spacing: 12) {
                        Image(systemName: s.icon).font(.system(size: 15, weight: .medium)).foregroundStyle(Color.shoalBlue)
                            .frame(width: 34, height: 34).background(Color.blueTint, in: .circle)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.label).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            Text(s.sub).font(.meta).foregroundStyle(Color.muted)
                        }
                    }
                }
                .tint(Color.shoalBlue).padding(.vertical, 10)
            }
        }
        .glassCard(padding: 12)
        Label("View only. They can't change tasks.", systemImage: "eye")
            .font(.app(13.5)).foregroundStyle(Color.muted).padding(.horizontal, 4)
    }

    private func field<V: View>(_ label: String, @ViewBuilder _ c: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.app(13, .semibold)).foregroundStyle(Color.muted)
            c().padding(.horizontal, 14).frame(height: 50).background(.white.opacity(0.9), in: .rect(cornerRadius: 14))
        }
    }

    private func invite(_ first: String) -> String {
        "Hi \(first), it's \(FAMILY), \(LOVED)'s daughter. I added you to his care team on Shoal so you can see "
        + "\(sees.isEmpty ? "updates" : ListFormatter.localizedString(byJoining: TeamShare.allCases.filter { sees.contains($0) }.map { $0.label.lowercased() })). "
        + "No app needed: shoal.care/t/\(inviteCode(first + digits))"
    }
}

// MARK: - One care team member

struct MemberSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var id: String
    @State private var removing = false

    var body: some View {
        NavigationStack {
            if let i = store.careTeam.firstIndex(where: { $0.id == id }) {
                let m = store.careTeam[i]
                List {
                    Section {
                        VStack(spacing: 8) {
                            RoleDot(role: m.role, name: m.name, size: 64)
                            Text(m.name).font(.app(20, .semibold)).foregroundStyle(Color.ink)
                            Text([m.role.rawValue, m.when].filter { !$0.isEmpty }.joined(separator: " · ")).font(.meta).foregroundStyle(Color.muted)
                            Text(fmtPhone(m.phone)).font(.meta).foregroundStyle(Color.muted)
                            HStack(spacing: 10) {
                                pill("Call", "phone.fill") { CallAction(store: store, openURL: openURL)(m.name, fmtPhone(m.phone)) }
                                pill("Text", "message.fill") { openContact("sms", m.phone, store) }
                            }
                            .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity).listRowBackground(Color.clear)
                    }
                    Section {
                        ForEach(TeamShare.allCases) { s in
                            Toggle(s.label, isOn: Binding(get: { store.careTeam[i].sees.contains(s) },
                                                          set: { if $0 { store.careTeam[i].sees.insert(s) } else { store.careTeam[i].sees.remove(s) } }))
                                .tint(Color.shoalBlue)
                        }
                    } header: { Text("\(m.name) can see") } footer: { Text("View only. They can't change tasks.") }
                    if m.role != .social && m.id == store.nurse?.id {
                        Section {
                            Button("See what \(m.name) sees") {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.role = .nurse }
                            }
                        }
                    }
                    Section {
                        Button("Remove from care team", role: .destructive) { removing = true }
                    }
                }
                .confirmationDialog("Remove \(m.name)?", isPresented: $removing, titleVisibility: .visible) {
                    Button("Remove", role: .destructive) {
                        store.careTeam.removeAll { $0.id == id }
                        dismiss(); store.say("\(m.name) can't open \(LOVED)'s page anymore")
                    }
                } message: { Text("Their link stops working.") }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
        }
        .presentationDetents([.large])
    }

    private func pill(_ t: String, _ icon: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Label(t, systemImage: icon).font(.app(14, .semibold)).foregroundStyle(Color.shoalBlue)
                .frame(width: 110, height: 38).background(Color.blueTint, in: .capsule)
        }
        .buttonStyle(.borderless)
    }
}

// MARK: - Questions for the nurse, as a chat

// Family's questions on the left, the nurse's replies on the right.
struct QBubble: View {
    @Environment(Store.self) private var store
    var q: VisitQ
    var answering: (() -> Void)? = nil   // the nurse's Answer button
    var nurseSide = false                 // the nurse sees "Laura", not "You"
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 8) {
                Avatar(p: store.person(q.by), size: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(nurseSide && q.by == "you" ? FAMILY : store.name(q.by)).font(.app(12.5, .semibold)).foregroundStyle(Color.muted).padding(.leading, 6)
                    Text(q.q).font(.app(15.5)).foregroundStyle(Color.ink)
                        .padding(.horizontal, 13).padding(.vertical, 9)
                        .background(Color(hex: 0x13315d, 0.06),
                                    in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 5, bottomTrailingRadius: 18, topTrailingRadius: 18))
                }
                Spacer(minLength: 36)
            }
            if let a = q.answer {
                HStack(alignment: .bottom, spacing: 8) {
                    Spacer(minLength: 36)
                    Text(a).font(.app(15.5)).foregroundStyle(.white)
                        .padding(.horizontal, 13).padding(.vertical, 9)
                        .background(Color.shoalBlue,
                                    in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18, bottomTrailingRadius: 5, topTrailingRadius: 18))
                    RoleDot(role: store.nurse?.role ?? .nurse, name: store.nurseName, size: 28)
                }
            } else if let answering {
                Button(action: answering) {
                    Label("Answer", systemImage: "arrowshape.turn.up.left.fill").font(.app(14, .semibold)).foregroundStyle(Color.shoalBlue)
                        .padding(.horizontal, 14).padding(.vertical, 7).background(Color.blueTint, in: .capsule)
                }
                .buttonStyle(Pressable()).padding(.leading, 36)
            } else {
                Text("Waiting for \(store.nurseName)").font(.app(12.5)).foregroundStyle(Color.muted).padding(.leading, 42)
            }
        }
    }
}

struct QuestionBank: View {
    @Environment(Store.self) private var store
    @State private var draft = ""
    @State private var all = false

    var body: some View {
        let open = store.visitQs.filter { $0.answer == nil }
        let answered = store.visitQs.filter { $0.answer != nil }.reversed()
        // How-tos no nurse has checked yet, that nobody has asked about.
        let unasked = store.skills.filter { s in s.checkedBy == nil && !open.contains { $0.skill == s.id } }
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(answered.prefix(all ? 99 : 1))) { QBubble(q: $0) }
            if answered.count > 1 {
                Button(all ? "Show less" : "\(answered.count - 1) more answered") { withAnimation(.snappy) { all.toggle() } }
                    .font(.app(13.5, .semibold)).foregroundStyle(Color.shoalBlue).frame(maxWidth: .infinity)
            }
            ForEach(open) { QBubble(q: $0) }

            if !unasked.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(unasked) { s in
                            Button {
                                withAnimation(.snappy) { store.askVisit("Can you check how we \(s.n.prefix(1).lowercased() + s.n.dropFirst())?", skill: s.id) }
                            } label: {
                                Label("Check “\(s.n)”", systemImage: "plus").font(.app(13.5, .semibold)).foregroundStyle(Color.shoalBlue)
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .overlay(Capsule().strokeBorder(Color.shoalBlue.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                            }
                            .buttonStyle(Pressable())
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Ask \(store.nurseName) something", text: $draft, axis: .vertical).lineLimit(1...3).font(.app(15.5))
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Color.white.opacity(0.8), in: .rect(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color(hex: 0x13315d, 0.12)))
                Button {
                    let t = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    withAnimation(.snappy) { store.askVisit(t) }; draft = ""
                } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                        .foregroundStyle(draft.trimmingCharacters(in: .whitespaces).isEmpty ? Color.muted.opacity(0.35) : Color.shoalBlue)
                }
                .buttonStyle(Pressable())
            }
        }
        .glassCard(padding: 14)
    }
}

// MARK: - The nurse's visit note becomes tasks (from the web's pebble.js, PR #4)
// Pebble reads the note for logistics only. Medicine and symptoms stay with the nurse:
// they show as "ask her about this", never as tasks. Nothing is added until the family says yes.

struct VisitNote: Identifiable {
    struct Proposed: Identifiable { let id: String; var n: String; var w: Weight; var cat: String; var on = true }
    let id = UUID()
    var from: String
    var text: String
    var tasks: [Proposed]
    var asks: [String]
}

nonisolated(unsafe) private let LOGISTICS: [(keys: [String], n: (String) -> String, cat: String)] = [
    (["pillow"], { _ in "Get more pillows" }, "there"),
    (["chux", "pads", "wipes", "gloves"], { _ in "Order more chux pads" }, "paper"),
    (["call me"], { nurse in "Call \(nurse) tonight" }, "phone"),
    (["refill", "pharmacy"], { _ in "Pick up the refill" }, "drive"),
    (["bed", "walker", "commode", "wheelchair"], { _ in "Ask hospice about equipment" }, "phone"),
]
private let MEDICAL = ["pain", "breath", "fever", "skin", "sore", "dose", "morphine", "confus", "agitat", "cough", "swallow", "restless"]

extension Store {
    func readVisitNote(_ text: String) {
        guard pebbleOn else { return }
        let sentences = text.split(whereSeparator: { ".!?\n".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var tasks: [VisitNote.Proposed] = [], asks: [String] = []
        for s in sentences {
            let l = s.lowercased()
            if MEDICAL.contains(where: l.contains) { asks.append(s); continue }
            if let r = LOGISTICS.first(where: { $0.keys.contains(where: l.contains) }) {
                let n = r.n(nurseName)
                if !tasks.contains(where: { $0.n == n }) { tasks.append(.init(id: "vn\(tasks.count)", n: n, w: .small, cat: r.cat)) }
            }
        }
        guard !tasks.isEmpty || !asks.isEmpty else { return }
        let note = VisitNote(from: nurseName, text: text, tasks: tasks, asks: asks)
        // It reaches the family a moment later, as a banner on Home.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.snappy) { visitNote = note }
            push("\(note.from)'s visit note has \(plural(tasks.count, "thing")) to add", "Pebble found them. Nothing's added until you say yes.")
        }
    }

    func acceptVisitNote(_ picked: [VisitNote.Proposed]) {
        guard let v = visitNote else { return }
        for (i, t) in picked.enumerated() {
            let task = CareTask(id: "vn\(tasks.count)\(i)", n: t.n, who: nil, w: t.w, cat: t.cat, kind: .once, date: addDays(1),
                                notes: "From \(v.from)'s visit note.")
            tasks.append(task)
            pebbleDid("Added “\(t.n)” from \(v.from)'s note", undo: nil)
        }
        withAnimation(.snappy) { visitNote = nil }
        say(picked.isEmpty ? "Nothing added" : "Added \(plural(picked.count, "task")). They're in the open pile.")
    }
}

struct VisitNoteSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picks: [VisitNote.Proposed] = []
    @State private var asked: Set<String> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                if let v = store.visitNote {
                    VStack(alignment: .leading, spacing: 18) {
                        // Her note, as she wrote it.
                        HStack(alignment: .bottom, spacing: 8) {
                            RoleDot(role: store.nurse?.role ?? .nurse, name: v.from, size: 30)
                            Text(v.text).font(.app(15.5)).foregroundStyle(Color.ink)
                                .padding(.horizontal, 13).padding(.vertical, 9)
                                .background(Color(hex: 0x13315d, 0.06),
                                            in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 5, bottomTrailingRadius: 18, topTrailingRadius: 18))
                            Spacer(minLength: 24)
                        }

                        if !picks.isEmpty {
                            HStack(spacing: 8) {
                                Image("pebble_offer_open_hands").resizable().scaledToFit().frame(width: 26, height: 26)
                                Text("Add these?").font(.app(17, .semibold)).foregroundStyle(Color.ink)
                            }
                            VStack(spacing: 0) {
                                ForEach($picks) { $t in
                                    if t.id != picks.first?.id { RowSep() }
                                    Button { t.on.toggle() } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: t.on ? "checkmark.circle.fill" : "circle").font(.system(size: 22))
                                                .foregroundStyle(t.on ? Color.shoalBlue : Color.muted.opacity(0.5))
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(t.n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                                                Text("Small · open to anyone").font(.meta).foregroundStyle(Color.muted)
                                            }
                                            Spacer()
                                        }
                                        .padding(.vertical, 10).contentShape(.rect)
                                    }
                                    .buttonStyle(Pressable())
                                }
                            }
                            .pearl(radius: 20, padding: 12)
                        }

                        if !v.asks.isEmpty {
                            Text("Ask \(v.from) about").font(.app(17, .semibold)).foregroundStyle(Color.ink).padding(.top, 4)
                            VStack(spacing: 0) {
                                ForEach(v.asks, id: \.self) { a in
                                    if a != v.asks.first { RowSep() }
                                    HStack(spacing: 12) {
                                        Image(systemName: "stethoscope").font(.system(size: 15)).foregroundStyle(Color.shoalBlue)
                                            .frame(width: 34, height: 34).background(Color.blueTint, in: .circle)
                                        Text(a).font(.app(15)).foregroundStyle(Color.ink)
                                        Spacer(minLength: 4)
                                        if asked.contains(a) {
                                            Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.shoalBlue)
                                        } else {
                                            Button("Ask") {
                                                store.askVisit("You noted: “\(a)”. What should we do?")
                                                asked.insert(a)
                                            }
                                            .font(.app(14, .semibold)).foregroundStyle(Color.shoalBlue)
                                            .padding(.horizontal, 14).padding(.vertical, 6).background(Color.blueTint, in: .capsule)
                                            .buttonStyle(Pressable())
                                        }
                                    }
                                    .padding(.vertical, 10)
                                }
                            }
                            .glassCard(padding: 12)
                            Text("Medical things stay with \(v.from). Pebble won't make them tasks.").font(.meta).foregroundStyle(Color.muted)
                        }
                    }
                    .padding(16)
                }
            }
            .background(AppBackground())
            .safeAreaInset(edge: .bottom) {
                if !picks.isEmpty {
                    let n = picks.filter(\.on).count
                    Button(n == 0 ? "Not now" : "Yes, add \(n == 1 ? "it" : "these \(n)")") {
                        store.acceptVisitNote(picks.filter(\.on)); dismiss()
                    }
                    .buttonStyle(PrimaryButton()).padding(.horizontal, 16).padding(.bottom, 8)
                } else {
                    Button("Done") { withAnimation(.snappy) { store.visitNote = nil }; dismiss() }
                        .buttonStyle(PrimaryButton()).padding(.horizontal, 16).padding(.bottom, 8)
                }
            }
            .navigationTitle("\(store.visitNote?.from ?? store.nurseName)'s visit").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Not now") { dismiss() } }
            }
        }
        .onAppear { picks = store.visitNote?.tasks ?? [] }
    }
}
