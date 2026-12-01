import SwiftUI

struct PeopleView: View {
    @Environment(Store.self) private var store
    @State private var invite = false
    @State private var inviteTrusted = false
    @State private var addingTeam = false
    @State private var member: TeamMember?
    @State private var pending: Person?

    @State private var ring = 0   // 0 family, 1 care team, 2 trusted, 3 volunteers

    var body: some View {
        Page {
            // Dad in the middle; the chosen ring stays lit.
            CircleMap(focus: ring, scale: 1.08)
            Picker("Ring", selection: $ring.animation(.snappy)) {
                Text("Family").tag(0)
                Text("Care team").tag(1)
                Text("Trusted").tag(2)
                Text("Volunteers").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.bottom, 2)

            switch ring {
            case 0: familyRing
            case 1: teamRing
            case 2: trustedRing
            default: codeRing
            }
        }
        .navigationTitle("Circle")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { invite = true } label: { Label("Family", systemImage: "person.2") }
                    Button { addingTeam = true } label: { Label("Nurse, doula or aide", systemImage: "cross.case") }
                    Button { inviteTrusted = true } label: { Label("Friend or neighbor", systemImage: "house") }
                } label: { Text("Add").font(.app(16, .semibold)) }
            }
        }
        .sheet(isPresented: $invite) { InviteSheet(tier: .main) }
        .sheet(isPresented: $inviteTrusted) { InviteSheet(tier: .trusted) }
        .sheet(isPresented: $addingTeam) { ConnectSheet() }
        .sheet(item: $member) { MemberSheet(id: $0.id) }
        .sheet(item: $pending) { p in PendingInviteSheet(p: p) }
    }

    // Every ring uses the same layout: a line on what they see, who's in it, then what they're handling.

    // MARK: Family
    @ViewBuilder private var familyRing: some View {
        let open = store.active.filter { $0.who == nil }
        ringNote("Sees everything. Shares the jars.")
        block("People") {
            ForEach(store.mainPeople) { p in
                let left = store.mine(p.id).filter { !$0.done }, u = left.filter(\.urgent).count
                let all = store.mine(p.id)
                row(title: p.name,
                    sub: p.invited ? "Invite sent" : (all.isEmpty ? "No tasks yet" : "\(all.count - left.count) of \(all.count) done · \(store.load(p.id))h left"),
                    flag: p.invited ? nil : (u > 0 ? "\(u) urgent" : nil),
                    progress: p.invited || all.isEmpty ? nil : Double(all.count - left.count) / Double(all.count)) { Avatar(p: p, size: 38) }
                    action: { if p.invited { pending = p } else { store.go(.person(p.id)) } }
                RowSep()
            }
            addRow("Add family") { invite = true }
        }
        block("Nobody has these yet", trailing: open.isEmpty ? nil : "\(open.count)") {
            if open.isEmpty { empty("Everything has someone") }
            ForEach(open) { t in
                if t.id != open.first?.id { RowSep() }
                TaskLine(t: t)
            }
        }
    }

    // MARK: Care team
    @ViewBuilder private var teamRing: some View {
        ringNote("Sees the jars, meds and questions. View only.")
        block("People") {
            ForEach(store.careTeam) { m in
                row(title: m.name, sub: m.joined ? [m.role.rawValue, m.when].filter { !$0.isEmpty }.joined(separator: " · ") : "\(m.role.rawValue) · link sent",
                    flag: m.joined ? nil : "Invited") { RoleDot(role: m.role, name: m.name, size: 38) }
                    action: { member = m }
                RowSep()
            }
            addRow("Add a nurse, doula or aide") { addingTeam = true }
        }
        if !store.careTeam.isEmpty {
            SectionH(text: "Questions for \(store.nurseName)", trailing: store.nextVisit.map { "Visit " + $0.at.formatted(.dateTime.weekday(.abbreviated).hour().minute()) })
                .padding(.top, 6)
            QuestionBank()

            // Steps a nurse checked, and whether you've been shown in person.
            let order = store.skills.sorted { rank($0) < rank($1) }
            block("Medical how-tos", trailing: "\(store.skills.filter { $0.checkedBy != nil }.count) of \(store.skills.count) checked") {
                ForEach(order) { s in
                    if s.id != order.first?.id { RowSep() }
                    let shown = s.shown.contains("you")
                    row(title: s.n,
                        sub: s.checkedBy == nil ? "Not checked by a nurse yet" : (shown ? "You've been shown" : "Not shown to you yet"),
                        warn: s.checkedBy == nil) {
                        icon(s.checkedBy == nil ? "seal" : shown ? "checkmark.seal.fill" : "checkmark.seal", warm: s.checkedBy == nil)
                    } action: { store.go(.skill(s.id)) }
                }
            }
        }
    }

    // Needs a nurse first, then not shown to you, then done.
    private func rank(_ s: Skill) -> Int { s.checkedBy == nil ? 0 : s.shown.contains("you") ? 2 : 1 }

    // MARK: Trusted circle
    @ViewBuilder private var trustedRing: some View {
        let circle = store.people.filter { $0.tier != .main }
        let tasks = circle.flatMap { store.mine($0.id).filter { !$0.done } }
        ringNote("Light tasks only. They get a text when one opens up.")
        block("People") {
            ForEach(circle) { p in
                row(title: p.name, sub: p.invited ? "Invite sent" : p.about, flag: p.tier == .kid ? "Kid" : nil) { Avatar(p: p, size: 38) }
                    action: { if p.invited { pending = p } else { store.go(.person(p.id)) } }
                RowSep()
            }
            addRow("Add a friend or neighbor") { inviteTrusted = true }
        }
        block("Their tasks", trailing: tasks.isEmpty ? nil : "\(tasks.count)") {
            if tasks.isEmpty { empty("Nothing right now") }
            ForEach(tasks) { t in
                if t.id != tasks.first?.id { RowSep() }
                TaskLine(t: t)
            }
        }
    }

    // MARK: Volunteers
    @ViewBuilder private var codeRing: some View {
        let on = store.prefs.publicCode
        ringNote("Anyone with the code. No names or address.")
        block("Code") {
            row(title: on ? "On · \(PUBLIC_CODE)" : "Off", sub: on ? "Anyone with it can offer help" : "No one can use it right now") {
                icon(on ? "lock.open.fill" : "lock.fill")
            } action: { store.go(.volunteerCode) }
            RowSep()
            addRow("Share the code") { store.go(.volunteerCode) }
        }
        block("Shared with volunteers", trailing: store.volunteerShared.isEmpty ? nil : "\(store.volunteerShared.count)") {
            if store.volunteerShared.isEmpty { empty("Nothing shared yet") }
            ForEach(store.volunteerShared) { v in
                if v.id != store.volunteerShared.first?.id { RowSep() }
                row(title: v.n, sub: v.taken.map { "\($0) offered to help" } ?? v.m) { icon("globe") }
                    action: { store.go(.volunteerCode) }
            }
        }
    }

    // MARK: Shared pieces

    private func ringNote(_ t: String) -> some View {
        Text(t).font(.app(14.5)).foregroundStyle(Color.muted)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }

    private func block<C: View>(_ title: String, trailing: String? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionH(text: title, trailing: trailing)
            VStack(spacing: 0) { content() }.glassCard(padding: 12)
        }
        .padding(.top, 6)
    }

    private func row<L: View>(title: String, sub: String, flag: String? = nil, lines: Int = 1, warn: Bool = false, progress: Double? = nil, @ViewBuilder lead: () -> L, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                lead().frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.app(15.5, .semibold)).foregroundStyle(Color.ink).lineLimit(lines)
                    Text(sub).font(.meta).foregroundStyle(warn ? Color.amber : Color.muted).lineLimit(1)
                    if let progress {
                        Capsule().fill(Color.blueTint).frame(height: 5)
                            .overlay(alignment: .leading) {
                                GeometryReader { g in Capsule().fill(Color.shoalBlue).frame(width: max(5, g.size.width * progress)) }
                            }
                            .padding(.top, 5)
                    }
                }
                Spacer(minLength: 4)
                if let flag {
                    if flag.hasSuffix("urgent") || flag == "Ask" {
                        Text(flag).font(.app(12, .semibold)).foregroundStyle(Color.amber)
                            .padding(.horizontal, 8).padding(.vertical, 3).background(Color.amber.opacity(0.12), in: .capsule)
                    } else { Badge(text: flag) }
                }
                Chevron()
            }
            .padding(.vertical, 10).contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }

    private func icon(_ name: String, warm: Bool = false) -> some View {
        ZStack {
            Circle().fill(warm ? Color.amber.opacity(0.14) : Color.blueTint)
            Image(systemName: name).font(.system(size: 15, weight: .medium)).foregroundStyle(warm ? Color.amber : Color.shoalBlue)
        }
    }

    private func empty(_ t: String) -> some View {
        Text(t).font(.meta).foregroundStyle(Color.muted).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func addRow(_ t: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(t, systemImage: "plus").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12).contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }

    // Each ring's color matches the map above.
    private func tierHead(_ t: String, _ c: Color, _ sub: String, trailing: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(c).frame(width: 9, height: 9).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            Text(t).font(.app(16, .semibold)).foregroundStyle(Color.sectionInk)
            Text(sub).font(.meta).foregroundStyle(Color.muted).lineLimit(1)
            Spacer(minLength: 4)
            if let trailing { Text(trailing).font(.meta).foregroundStyle(Color.muted) }
        }
        .padding(.horizontal, 4).padding(.top, 20).padding(.bottom, 2)
    }
}

extension PeopleView {
    // One big jar per person: the family at a glance.
    func jarTile(_ p: Person) -> some View {
        let ts = store.mine(p.id), left = ts.filter { !$0.done }
        let u = left.filter(\.urgent).count, h = store.load(p.id)
        return Button { if p.invited { pending = p } else { store.go(.person(p.id)) } } label: {
            VStack(spacing: 6) {
                Jar(who: p.id, width: 88).opacity(p.invited ? 0.5 : 1)
                    .padding(.bottom, 10)
                HStack(spacing: 5) {
                    Avatar(p: p, size: 20)
                    Text(p.name).font(.app(16, .semibold)).foregroundStyle(Color.ink)
                }
                Group {
                    if p.invited { Text("Invited") }
                    else if ts.isEmpty { Text("No tasks yet") }
                    else if left.isEmpty { Text("All done") }
                    else { Text("\(left.count) to do · \(h)h") }
                }
                .font(.meta).foregroundStyle(Color.muted)
                HStack(spacing: 5) {
                    if u > 0 && !p.invited {
                        Text("\(u) urgent").font(.app(12, .semibold)).foregroundStyle(Color.amber)
                            .padding(.horizontal, 8).padding(.vertical, 3).background(Color.amber.opacity(0.12), in: .capsule)
                    }
                    if p.remote { RemoteTag() }
                }
                .frame(minHeight: 20)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 18).padding(.bottom, 12)
            .background(.white.opacity(p.invited ? 0.5 : 0.78), in: .rect(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(hex: 0x13315d, 0.06), lineWidth: 1))
            .contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }

    func circleTile(icon: String, title: String, sub: String, stack: [Person] = [], action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack { Circle().fill(Color.blueTint); Image(systemName: icon).font(.system(size: 15, weight: .medium)).foregroundStyle(Color.shoalBlue) }
                        .frame(width: 36, height: 36)
                    Spacer()
                    if !stack.isEmpty { HStack(spacing: -6) { ForEach(stack) { Avatar(p: $0, size: 22) } } }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                    Text(sub).font(.meta).foregroundStyle(Color.muted).lineLimit(1)
                }
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.78), in: .rect(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(hex: 0x13315d, 0.06)))
            .contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }

    func circleRow(icon: String? = nil, letter: String? = nil, title: String, sub: String, badge: String? = nil, stack: [Person] = [], action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color.blueTint)
                    if let icon { Image(systemName: icon).font(.system(size: 15, weight: .medium)).foregroundStyle(Color.shoalBlue) }
                    if let letter { Text(letter).font(.app(16, .semibold)).foregroundStyle(Color.shoalBlue) }
                }
                .frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                    HStack(spacing: 6) {
                        if !stack.isEmpty {
                            HStack(spacing: -6) { ForEach(stack) { Avatar(p: $0, size: 20) } }
                        }
                        Text(sub).font(.meta).foregroundStyle(Color.muted).lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                if let badge { Badge(text: badge) }
                Chevron()
            }
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }
}

// Small done bar on a person row.
struct MiniBar: View {
    var f: Double
    var body: some View {
        Capsule().fill(Color(hex: 0x418ef3, 0.18)).frame(width: 62, height: 5)
            .overlay(alignment: .leading) { Capsule().fill(Color.shoalBlue).frame(width: max(5, 62 * f), height: 5) }
    }
}

struct PersonView: View {
    @Environment(Store.self) private var store
    var id: String
    @State private var moving = false
    @State private var moveTask: CareTask?
    @State private var editing = false

    var body: some View {
        if let p = store.person(id) {
            let all = store.mine(id)
            let ts = all.filter { !$0.done }.sorted { a, b in a.urgent != b.urgent ? a.urgent : a.date < b.date }
            let finished = all.filter(\.done)
            let load = store.load(id)
            Page {
                HStack(spacing: 14) {
                    Avatar(p: p, size: 64)
                    Text(p.name).font(.title()).foregroundStyle(Color.navy)
                }
                Text(p.about).font(.body15).foregroundStyle(Color.muted)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow(text: "This week")
                        HStack(spacing: 10) {
                            ZStack {
                                Circle().stroke(Color(hex: 0x6e737c, 0.13), lineWidth: 5)
                                Circle().trim(from: 0, to: min(1, CGFloat(load) / CGFloat(max(p.cap, 1))))
                                    .stroke(load > p.cap ? Color(hex: 0xd9a23a) : Color.shoalBlue, style: .init(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                            }
                            .frame(width: 38, height: 38)
                            (Text("\(load)").font(.app(24, .semibold)).foregroundStyle(Color.navy)
                             + Text(" of \(p.cap) hrs").font(.meta).foregroundStyle(Color.muted))
                        }
                        Text(load > p.cap ? "More than they said they have" : "\(plural(p.cap - load, "hr")) of room left").font(.app(12)).foregroundStyle(Color.muted)
                    }
                    .glassCard(radius: 22, padding: 14)
                    if !p.best.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Eyebrow(text: "Best time to ask")
                            Text(p.best).font(.app(22, .semibold)).foregroundStyle(Color.navy).lineLimit(1).minimumScaleFactor(0.7)
                            Text("Prefers \(p.reach.lowercased())").font(.app(12)).foregroundStyle(Color.muted)
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                        .glassCard(radius: 22, padding: 14)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                if p.id != "you" || !p.contact.isEmpty {
                    HStack(spacing: 12) {
                        Avatar(p: p, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.contact.isEmpty ? "In Shoal" : p.contact).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            Text(p.reach.isEmpty ? "Gets asks in the app" : "\(p.reach) works best").font(.meta).foregroundStyle(Color.muted)
                        }
                        Spacer()
                        if !p.contact.isEmpty && p.id != "you" {
                            pill("Text") { openContact("sms", p.contact, store) }
                            pill("Call") { openContact("tel", p.contact, store) }
                        }
                    }
                    .glassCard(padding: 14)
                }

                if p.best.isEmpty && p.know.isEmpty {
                    if p.id == "you" {
                        Button { editing = true } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.text.rectangle").font(.system(size: 20)).foregroundStyle(Color.shoalBlue)
                                    .frame(width: 44, height: 44).background(Color.blueTint, in: .circle)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Add your details").font(.app(16, .semibold)).foregroundStyle(Color.ink)
                                    Text("Best time to ask, how to reach you").font(.meta).foregroundStyle(Color.muted)
                                }
                                Spacer()
                                Chevron()
                            }
                            .glassCard(padding: 14)
                        }
                        .buttonStyle(Pressable())
                    } else {
                        Text(p.invited ? "\(p.name) adds their details when they join." : "\(p.name) hasn't added details yet.")
                            .font(.meta).foregroundStyle(Color.muted).padding(.horizontal, 4)
                    }
                }

                if !p.know.isEmpty {
                    SectionH(text: "Good to know")
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(p.know, id: \.self) { k in
                            HStack(alignment: .top, spacing: 10) {
                                Circle().fill(Color(hex: 0x98c4ec)).frame(width: 6, height: 6).padding(.top, 7)
                                Text(k).font(.body15).foregroundStyle(Color.ink)
                            }
                        }
                    }
                    .glassCard()
                }

                // To do, urgent first then soonest; done below, so it's clear which is which.
                HStack(alignment: .firstTextBaseline) {
                    SectionH(text: "To do")
                    Spacer()
                    if !ts.isEmpty { Text("\(ts.count) left").font(.meta).foregroundStyle(Color.muted) }
                }
                VStack(spacing: 0) {
                    if ts.isEmpty {
                        Text(p.id == "you" ? "Nothing on your plate right now." : "Nothing on \(p.name)'s plate right now.")
                            .font(.meta).foregroundStyle(Color.muted).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14)
                    }
                    ForEach(ts) { t in
                        if t.id != ts.first?.id { RowSep() }
                        TaskLine(t: t, showWho: false, meta: t.dueLabel + (t.urgent ? " · Urgent" : ""))
                    }
                }
                .glassCard(padding: 12)

                if !finished.isEmpty {
                    HStack(alignment: .firstTextBaseline) {
                        SectionH(text: "Done")
                        Spacer()
                        Text("\(finished.count) of \(all.count)").font(.meta).foregroundStyle(Color.muted)
                    }
                    VStack(spacing: 0) {
                        ForEach(finished) { t in
                            if t.id != finished.first?.id { RowSep() }
                            TaskLine(t: t, showWho: false)
                        }
                    }
                    .glassCard(padding: 12)
                }

                if !ts.isEmpty {
                    Button(p.id == "you" ? "Hand one of yours off" : "Move one of \(p.name)'s tasks") { moving = true }
                        .buttonStyle(GhostButton()).padding(.top, 10)
                    Text(p.id == "you" ? "Ask someone else to take it." : "Ask someone else to take it, so \(p.name) has less to carry.")
                        .font(.meta).foregroundStyle(Color.muted).frame(maxWidth: .infinity)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if p.id == "you" { ToolbarItem(placement: .topBarTrailing) { Button("Edit") { editing = true }.fontWeight(.semibold) } }
            }
            .sheet(isPresented: $editing) { ProfileSheet(id: "you") }
            .confirmationDialog("Which one should move?", isPresented: $moving, titleVisibility: .visible) {
                ForEach(ts) { t in
                    Button(t.n) { store.go(.handoff(t.id, step: nil)) }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func why(_ t: CareTask, _ p: Person) -> String {
        if !t.why.isEmpty { return t.why }
        if p.remote || t.remote { return "Can do it from anywhere" }
        return ["meds": "Knows the routine", "drive": "Has a car", "cook": "Likes to cook", "there": "Lives close", "phone": "Free during the day", "paper": "Good with forms"][t.cat] ?? "Had free time then"
    }

    private func pill(_ l: String, _ a: @escaping () -> Void) -> some View {
        Button(l, action: a).font(.app(14, .semibold))
            .padding(.horizontal, 14).frame(height: 34).background(Color.blueTint, in: .capsule)
    }
}

// Text and Call open Messages and Phone. The simulator has neither, so it says so instead.
@MainActor func openContact(_ scheme: String, _ number: String, _ store: Store) {
    guard let u = URL(string: "\(scheme):\(number.filter(\.isNumber))") else { return }
    UIApplication.shared.open(u) { ok in
        if !ok { store.say(scheme == "sms" ? "Messages isn't available on this device" : "Calling isn't available on this device") }
    }
}

// Who's in the trusted circle. They get light tasks and a text when one opens up.
struct CircleSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var invite = false
    var body: some View {
        let circle = store.people.filter { $0.tier != .main }
        NavigationStack {
            List {
                Section {
                    ForEach(circle) { p in
                        HStack(spacing: 12) {
                            Avatar(p: p, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).font(.app(16, .semibold)).foregroundStyle(Color.ink)
                                Text(p.invited ? "Invite sent" : plural(store.mine(p.id).filter { !$0.done }.count, "task")).font(.meta).foregroundStyle(Color.muted)
                            }
                        }
                    }
                    if circle.isEmpty { Text("No one yet").foregroundStyle(Color.muted) }
                } footer: { Text("They get light tasks, and a text when one opens up.") }
                Section { Button("Add to trusted circle") { invite = true }.font(.app(16, .semibold)) }
            }
            .navigationTitle("Trusted circle").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $invite) { InviteSheet(tier: .trusted) }
        }
        .presentationDetents([.medium, .large])
    }
}
