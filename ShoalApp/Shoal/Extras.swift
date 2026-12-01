import SwiftUI

// Help and resources, the weekly recap and its settings, the notifications page, and the volunteer code.
// They match the web's SCREENS.resources, recap, recapSettings, notifications and volunteerCode.

struct Prefs: Hashable {
    var little = true
    var weekly = true
    var names = true
    var quiet = false
    var quietFor = "A week"
    var publicCode = false
}

// A task the family shares with volunteers. `from` is the family's task it came from, if any.
struct VolTask: Identifiable, Hashable {
    let id: String
    var from: String?
    var n: String
    var m: String
    var taken: String?   // the volunteer's first name, once someone offers
}

func demoVolTasks() -> [VolTask] {[
    VolTask(id: "p2", n: "Mail a card", m: "Any day this week · we'll send the address privately"),
    VolTask(id: "p3", n: "Order groceries online", m: "Fridays · from anywhere"),
]}

extension String { var capFirst: String { prefix(1).uppercased() + dropFirst() } }

let PUBLIC_CODE = "4821"
let HOSPICE = (name: "Valley Hospice", line: "(408) 555-0142")

extension Store {
    func resetExtras() {
        prefs = Prefs(); role = nil; visits = demoVisits(); nurseAsks = []
        trustedPaused = false; volJoined = false; volName = ""; tourStep = nil
    }
}

// Opens the phone app. The Simulator can't call, so it says so instead of doing nothing.
struct CallAction {
    var store: Store
    var openURL: OpenURLAction
    func callAsFunction(_ who: String, _ number: String) {
        let digits = number.filter(\.isNumber)
        guard let url = URL(string: "tel:\(digits)") else { return }
        openURL(url) { ok in if !ok { store.say("Calling \(who) at \(number)") } }
    }
}

private func pageTitle(_ t: String, eyebrow: String? = nil, sub: String? = nil) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        if let eyebrow { Eyebrow(text: eyebrow) }
        Text(t).font(.title(30)).foregroundStyle(Color.navy)
        if let sub { Text(sub).font(.body15).foregroundStyle(Color.muted) }
    }
}

private func iconDot(_ name: String, tint: Color = .shoalBlue, size: CGFloat = 38) -> some View {
    Image(systemName: name).font(.system(size: size * 0.4, weight: .medium)).foregroundStyle(tint)
        .frame(width: size, height: size).background(tint.opacity(0.1), in: .circle)
}

private func pill(_ label: String, filled: Bool = true, action: @escaping () -> Void) -> some View {
    Button(label, action: action)
        .font(.app(14, .semibold)).foregroundStyle(filled ? .white : Color.shoalBlue)
        .padding(.horizontal, 14).frame(height: 34)
        .background(filled ? Color.shoalBlue : Color.blueTint, in: .capsule)
        .buttonStyle(Pressable())
}

// MARK: - Help and resources

struct Resource: Identifiable {
    let id: String
    let title: String
    let sub: String
    let icon: String
    let intro: String
    let items: [String]
    let links: [(n: String, m: String, url: String)]
    var gentle = false
}

let RESOURCES: [String: Resource] = [
    "grief": Resource(id: "grief", title: "Grief support", sub: "Before and after, for everyone", icon: "heart",
        intro: "Grief often starts long before a death. Support is there for the whole family, now and later.",
        items: ["Valley Hospice offers grief counselling to the family for about a year after a death, at no cost.",
                "Rosa can point you to support groups nearby or online, and to counsellors who work with kids.",
                "If you or someone in the family is struggling to cope, you can call or text 988 any time."],
        links: [("988 Suicide & Crisis Lifeline", "Call or text 988, any time", "https://988lifeline.org"),
                ("CaringInfo", "Grief and caregiving guides from the national hospice association", "https://www.caringinfo.org"),
                ("The Dougy Center", "Support for children and teens who are grieving", "https://www.dougy.org")]),
    "money": Resource(id: "money", title: "Help paying for things", sub: "Benefits and local help", icon: "dollarsign.circle",
        intro: "Money worries are common and hard to bring up. Rosa can help you sort out what you might qualify for.",
        items: ["Medicare's hospice benefit usually covers the nurse, equipment, and comfort medicines.",
                "Veterans may be able to get help with burial costs.",
                "Some hospices and local charities have small funds for groceries, bills or travel."],
        links: [("Medicare: hospice care", "What the hospice benefit covers", "https://www.medicare.gov/coverage/hospice-care"),
                ("BenefitsCheckUp", "Find benefits you may qualify for, from the National Council on Aging", "https://www.benefitscheckup.org"),
                ("VA burial benefits", "For veterans and their families", "https://www.va.gov/burials-memorials/")]),
    "after": Resource(id: "after", title: "The days after", sub: "There's no rush. Nothing has to happen right away.", icon: "heart",
        intro: "When the time comes, the hospice nurse will be with you and will help with the first steps. You won't have to figure it out alone.",
        items: ["The nurse helps with the next steps and can call the funeral home you chose.",
                "The funeral home can help with the death certificate and with telling Social Security.",
                "When you're ready, one person can let everyone else know. Shoal can share it with the family."],
        links: [("USA.gov: when a loved one dies", "Plain-language checklist from the U.S. government", "https://www.usa.gov/death-loved-one"),
                ("Government death benefits", "Social Security and other benefits for survivors", "https://www.usa.gov/government-death-benefits")],
        gentle: true),
    "funeral": Resource(id: "funeral", title: "Funeral home or cremation", sub: "Some families plan ahead. It's okay if you're not ready.", icon: "house",
        intro: "Thinking about this ahead of time can make things calmer later. Some families do it together, some ask one person to look into it.",
        items: ["You can call a few places and ask for their price list. You only pay for what you choose.",
                "There are many ways to say goodbye, simple or traditional. A memorial can be held any time.",
                "Once you choose a place, let Valley Hospice know."],
        links: [("FTC: shopping for funeral services", "Your rights, and the questions to ask", "https://consumer.ftc.gov/articles/shopping-funeral-services"),
                ("Funeral Consumers Alliance", "A nonprofit guide to choices and costs", "https://funerals.org")],
        gentle: true),
]

struct ResourcesView: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var open: Resource?
    @State private var planning = false

    var body: some View {
        let call = CallAction(store: store, openURL: openURL)
        Page {
            pageTitle("Help and resources", sub: "People to call, and trusted places to learn more. Everyone in the family sees this page.")

            SectionH(text: "Call any time")
            VStack(spacing: 0) {
                callRow("phone", HOSPICE.name, "\(HOSPICE.line) · day or night") { call(HOSPICE.name, HOSPICE.line) }
                RowSep()
                callRow("person", "Rosa, social worker", "Weekdays · money and paperwork") { call("Rosa", "(408) 555-0167") }
                RowSep()
                callRow("heart", "Ana, hospice nurse", "Visits Tuesday and Friday") { call("Ana", "(408) 555-0139") }
            }
            .glassCard(padding: 12)

            SectionH(text: "Support")
            VStack(spacing: 0) {
                topicRow(RESOURCES["grief"]!)
                RowSep()
                topicRow(RESOURCES["money"]!)
            }
            .glassCard(padding: 12)

            SectionH(text: "Planning ahead")
            if planning {
                VStack(alignment: .leading, spacing: 10) {
                    Text("If \(LOVED) dies at home, call hospice first, not 911.").font(.app(17, .semibold)).foregroundStyle(Color.ink)
                    Text("Take the time you need. When you're ready, call Valley Hospice at **\(HOSPICE.line)**. A nurse will come and help with what comes next.")
                        .font(.body15).foregroundStyle(Color.ink)
                    Text("Calling 911 can mean paramedics try to revive \(LOVED), which may go against \(LOVED)'s wishes.")
                        .font(.meta).foregroundStyle(Color.muted)
                    Button("Call hospice") { call(HOSPICE.name, HOSPICE.line) }.buttonStyle(PrimaryButton()).padding(.top, 4)
                }
                .glassCard()
                VStack(spacing: 0) {
                    topicRow(RESOURCES["after"]!)
                    RowSep()
                    topicRow(RESOURCES["funeral"]!)
                }
                .glassCard(padding: 12)
                Button("Fold this section away") { withAnimation(.snappy) { planning = false } }
                    .font(.app(14.5, .semibold)).foregroundStyle(Color.muted).frame(maxWidth: .infinity).padding(.top, 4)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "A gentle note")
                    Text("This part is about the end of life: what to do when \(LOVED) dies, and planning a funeral. Open it when you feel ready. You can fold it away again any time.")
                        .font(.body15).foregroundStyle(Color.ink)
                    Text("Rosa can also walk the family through it, in person or on the phone.").font(.meta).foregroundStyle(Color.muted)
                    HStack(spacing: 10) {
                        Button("Open this section") { withAnimation(.snappy) { planning = true } }.buttonStyle(PrimaryButton())
                        Button("Talk to Rosa") { call("Rosa", "(408) 555-0167") }.buttonStyle(GhostButton())
                    }
                    .padding(.top, 4)
                }
                .glassCard()
            }
        }
        .sheet(item: $open) { ResourceSheet(r: $0) }
    }

    private func callRow(_ icon: String, _ t: String, _ m: String, _ a: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            iconDot(icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                Text(m).font(.meta).foregroundStyle(Color.muted)
            }
            Spacer(minLength: 4)
            pill("Call", filled: false, action: a)
        }
        .padding(.vertical, 10)
    }

    private func topicRow(_ r: Resource) -> some View {
        Button { open = r } label: {
            HStack(spacing: 12) {
                iconDot(r.icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.title).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                    Text(r.sub).font(.meta).foregroundStyle(Color.muted).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Chevron()
            }
            .padding(.vertical, 10).contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }
}

struct ResourceSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    var r: Resource
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    iconDot(r.icon, size: 46)
                    Text(r.title).font(.title(26)).foregroundStyle(Color.navy)
                    Text(r.intro).font(.body15).foregroundStyle(Color.ink)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(r.items, id: \.self) { i in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Circle().fill(Color.shoalBlue).frame(width: 6, height: 6).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 4 }
                                Text(i).font(.body15).foregroundStyle(Color.ink)
                            }
                        }
                    }
                    .glassCard()
                    SectionH(text: "Learn more from trusted sources")
                    VStack(spacing: 0) {
                        ForEach(Array(r.links.enumerated()), id: \.offset) { k, l in
                            if k > 0 { RowSep() }
                            Button { if let u = URL(string: l.url) { openURL(u) } } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(l.n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                                        Text(l.m).font(.meta).foregroundStyle(Color.muted).multilineTextAlignment(.leading)
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.muted)
                                }
                                .padding(.vertical, 10).contentShape(.rect)
                            }
                            .buttonStyle(Pressable())
                        }
                    }
                    .glassCard(padding: 12)
                    Text("Opens in your browser. Shoal isn't connected to these sites.").font(.app(13)).foregroundStyle(Color.muted)
                    if r.gentle {
                        Button("Talk to Rosa") { CallAction(store: store, openURL: openURL)("Rosa", "(408) 555-0167") }
                            .buttonStyle(GhostButton()).padding(.top, 6)
                    }
                }
                .padding(20)
            }
            .background(AppBackground())
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .modifier(SheetToast())
    }
}

// MARK: - Weekly recap

struct RecapView: View {
    @Environment(Store.self) private var store
    @State private var sent = false
    var body: some View {
        let done = store.tasks.filter(\.done).count + 12
        let open = store.active.count
        let needs = store.active.contains { $0.who == nil }
        let far = store.people.filter(\.remote).map(\.name)
        Page {
            pageTitle("Your week together", eyebrow: "Oct 12–18 · Sunday recap")
            if !store.mainPeople.isEmpty {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(store.mainPeople.filter { !$0.invited }) { p in
                        VStack(spacing: 6) {
                            Jar(who: p.id, width: 64)
                            Text(p.name).font(.app(13, .semibold)).foregroundStyle(Color.ink)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .glassCard()
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("\(done) things done together").font(.app(17, .semibold)).foregroundStyle(Color.ink)
                GeometryReader { g in
                    Capsule().fill(Color(hex: 0x418ef3, 0.16))
                        .overlay(alignment: .leading) { Capsule().fill(Color.shoalBlue).frame(width: g.size.width * Double(done) / Double(max(1, done + open))) }
                }
                .frame(height: 8)
                Text("\(open) still open, \(needs ? "and a few need someone" : "all have someone")").font(.meta).foregroundStyle(Color.muted)
            }
            .glassCard()

            SectionH(text: "What went well")
            VStack(spacing: 0) {
                well(.urgent, "Every urgent task got covered", "before it was late")
                RowSep()
                well(.progress, "Tasks moved easily", "when someone got busy, others stepped in")
                RowSep()
                well(.open, store.prefs.names && !far.isEmpty ? "\(andList(far)) helped from afar" : "Family helped from afar", "5 times this week")
            }
            .glassCard(padding: 12)

            Text("However this week felt, you all showed up for \(LOVED).").font(.body15).foregroundStyle(Color.muted)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 8)
            Button(sent ? "Thanks sent" : "Send thanks to everyone") {
                sent = true; store.say("Sent thanks to the family")
            }
            .buttonStyle(PrimaryButton(enabled: !sent)).disabled(sent)
        }
    }

    private func well(_ s: StoneState, _ t: String, _ m: String) -> some View {
        HStack(spacing: 12) {
            Stone(state: s, w: .small, base: 24).frame(width: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                Text(m).font(.meta).foregroundStyle(Color.muted)
            }
            Spacer()
        }
        .padding(.vertical, 10)
    }
}

struct RecapSettingsView: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        Page {
            pageTitle("Thank-yous and recaps")
            VStack(spacing: 0) {
                toggle("Little thank-yous", "When you or family finish a task", $store.prefs.little)
                RowSep()
                toggle("Weekly recap", "Sunday evening", $store.prefs.weekly)
                RowSep()
                toggle("Name who helped", "Highlights can mention people", $store.prefs.names)
            }
            .glassCard(padding: 12)
            VStack(alignment: .leading, spacing: 10) {
                toggle("Quiet for now", "Pause all of these for a while", $store.prefs.quiet)
                if store.prefs.quiet {
                    HStack(spacing: 8) {
                        ForEach(["A day", "A week", "Until I turn it on"], id: \.self) { o in
                            let on = store.prefs.quietFor == o
                            Button(o) { withAnimation(.snappy) { store.prefs.quietFor = o } }
                                .font(.app(14, .semibold)).foregroundStyle(on ? .white : Color.ink)
                                .padding(.horizontal, 12).frame(height: 34)
                                .background(on ? Color.shoalBlue : .white.opacity(0.85), in: .capsule)
                                .buttonStyle(Pressable())
                        }
                    }
                    .padding(.bottom, 6)
                }
            }
            .glassCard(padding: 12)
            Text("No streaks, no rankings. Recaps only show what went well together.").font(.meta).foregroundStyle(Color.muted).padding(.horizontal, 4)
            Button { store.go(.recap) } label: {
                HStack { Text("See this week's recap").font(.app(15.5, .semibold)).foregroundStyle(Color.ink); Spacer(); Chevron() }
                    .contentShape(.rect)
            }
            .buttonStyle(Pressable()).glassCard()
        }
    }

    private func toggle(_ t: String, _ d: String, _ b: Binding<Bool>) -> some View {
        Toggle(isOn: b.animation(.snappy)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                Text(d).font(.meta).foregroundStyle(Color.muted)
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Notifications

struct NoteItem: Identifiable {
    enum Kind { case urgent, request, done, meds, thanks, visit
        var badge: String { switch self {
            case .urgent: "Urgent"; case .request: "Handoff request"; case .done: "Finished"
            case .meds: "Dose given"; case .thanks: "Thank-you"; case .visit: "Nurse visit" } }
        var icon: String { switch self {
            case .urgent: "exclamationmark"; case .request: "arrow.left.arrow.right"; case .done: "checkmark"
            case .meds: "pills"; case .thanks: "heart.fill"; case .visit: "cross.case" } }
    }
    let id: String
    var kind: Kind
    var when: String
    var who: Person?
    var task: CareTask?
    var n: String
    var m: String
    var cta: String?
    var needs = false
    var action: (() -> Void)?
}

struct NotificationsView: View {
    @Environment(Store.self) private var store
    @State private var review: Request?

    var body: some View {
        let list = items
        let needs = list.filter(\.needs), updates = list.filter { !$0.needs }
        Page {
            pageTitle("Notifications")
            if list.isEmpty {
                Text("You're all caught up.").font(.body15).foregroundStyle(Color.muted)
            }
            if !needs.isEmpty {
                SectionH(text: "Needs you")
                ForEach(needs) { row($0).glassCard(padding: 12) }
            }
            if !updates.isEmpty {
                SectionH(text: "Updates")
                VStack(spacing: 0) {
                    ForEach(Array(updates.enumerated()), id: \.element.id) { k, n in
                        if k > 0 { RowSep() }
                        row(n)
                    }
                }
                .glassCard(padding: 12)
            }
            Button("Choose what you get") { store.go(.recapSettings) }
                .font(.app(14.5, .semibold)).foregroundStyle(Color.shoalBlue).frame(maxWidth: .infinity).padding(.top, 8)
        }
        .confirmationDialog(review.map { "Take “\($0.n)”?" } ?? "", isPresented: Binding(get: { review != nil }, set: { if !$0 { review = nil } }), titleVisibility: .visible, presenting: review) { r in
            Button("I'll take it") { store.answer(r, yes: true) }
            Button("I can't right now") { store.answer(r, yes: false) }
            Button("Not now", role: .cancel) {}
        } message: { r in Text(r.note) }
    }

    private func row(_ n: NoteItem) -> some View {
        Button { n.action?() } label: {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    Group {
                        if let t = n.task { t.stone(base: 24).frame(width: 40, height: 40).background(Color.white.opacity(0.6), in: .circle) }
                        else if let p = n.who { Avatar(p: p, size: 40) }
                        else { iconDot(n.kind.icon, size: 40) }
                    }
                    if n.who != nil { Image(systemName: n.kind.icon).font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(n.kind == .thanks ? Color.thanks : n.kind == .urgent ? Color.amber : Color.shoalBlue, in: .circle)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                        .offset(x: 3, y: 3)
                        .accessibilityLabel(n.kind.badge) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(n.n).font(.app(15, .semibold)).foregroundStyle(Color.ink).multilineTextAlignment(.leading)
                    Text(n.m).font(.app(14)).foregroundStyle(Color.muted).multilineTextAlignment(.leading)
                    Text(n.when).font(.app(12.5)).foregroundStyle(Color.muted)
                }
                Spacer(minLength: 4)
                if let c = n.cta {
                    Text(c).font(.app(14, .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(height: 32).background(Color.shoalBlue, in: .capsule)
                }
            }
            .padding(.vertical, 8).contentShape(.rect)
        }
        .buttonStyle(Pressable())
        .disabled(n.action == nil)
    }

    private var items: [NoteItem] {
        var out: [NoteItem] = []
        for r in store.requests {
            out.append(NoteItem(id: "rq\(r.id)", kind: .request, when: "Today", who: store.person(r.from),
                                n: "\(store.name(r.from)) asked you to take “\(r.n)”", m: r.note, cta: "Review", needs: true) { review = r })
        }
        for t in store.active.filter(\.urgent).prefix(2) {
            out.append(NoteItem(id: "u\(t.id)", kind: .urgent, when: "Now", task: t, n: "\(t.n) is \(t.dueLabel)",
                                m: t.who == nil ? "No one has it yet" : t.who == "you" ? "You have it" : "\(store.name(t.who)) has it",
                                cta: "Open", needs: t.who == "you" || t.who == nil) { store.go(.task(t.id)) })
        }
        for t in store.tasks where t.handoff != nil && t.handoff?.pending == false {
            let h = t.handoff!, ok = h.status == .accepted
            out.append(NoteItem(id: "h\(t.id)", kind: ok ? .done : .request, when: "Today", who: store.person(h.who),
                                n: ok ? "\(store.name(h.who)) said yes to “\(t.n)”" : "\(store.name(h.who)) can't take “\(t.n)”",
                                m: ok ? "Everyone can see it's with them now" : h.why, cta: "Open", needs: !ok) { store.go(.task(t.id)) })
        }
        for v in store.visits where v.done && !v.note.isEmpty {
            out.append(NoteItem(id: "v\(v.id)", kind: .visit, when: fmtDate(v.at), n: "Ana checked in after the visit", m: v.note))
        }
        for d in store.doses.sorted(by: { $0.at > $1.at }).filter({ id in store.meds.first { $0.id == id.med }?.prn == true }).prefix(2) {
            let m = store.meds.first { $0.id == d.med }!, open = store.careUnlocked
            let by = d.by == "you" ? "You" : store.name(d.by), at = d.at.formatted(date: .omitted, time: .shortened)
            out.append(NoteItem(id: "d\(d.id)", kind: .meds, when: d.at.formatted(.relative(presentation: .named)).capFirst, who: store.person(d.by),
                                n: open ? "\(by) gave \(m.amt) of \(m.name.lowercased()) at \(at)" : "\(by) logged a dose at \(at)",
                                m: open ? "Next dose okay after \(d.at.addingTimeInterval(Double(m.every) * 3600).formatted(date: .omitted, time: .shortened))" : "Unlock the care page to see it") { store.go(.care(nurse: false)) })
        }
        for t in store.tasks where t.done && t.doneAt != nil && t.who != "you" && t.who != nil {
            let thanked = store.thanked.contains(t.id)
            out.append(NoteItem(id: "f\(t.id)", kind: .done, when: t.doneAt!.components(separatedBy: ",")[0], who: store.person(t.who),
                                n: "\(store.name(t.who)) finished “\(t.n)”", m: thanked ? "You said thanks" : "Tap to say thanks") {
                if thanked { store.go(.task(t.id)) } else { store.thanked.insert(t.id); store.say("Sent \(store.name(t.who)) a thank-you") }
            })
        }
        let others = store.people.filter { $0.id != "you" && !$0.invited }
        if store.prefs.little, let a = others.count > 1 ? others[1] : others.first {
            out.append(NoteItem(id: "t1", kind: .thanks, when: "Today", who: a, n: "\(a.name) thanked you", m: "“Thanks for covering the pharmacy call. I owe you one.”"))
        }
        if store.prefs.little, let b = others.first {
            out.append(NoteItem(id: "t2", kind: .thanks, when: "Yesterday", who: b, n: "\(b.name) sent you a heart", m: "For picking up groceries"))
        }
        return out
    }
}

// MARK: - Volunteer code

struct VolunteerCodeView: View {
    @Environment(Store.self) private var store
    @State private var share: String?
    @State private var adding = false

    var body: some View {
        @Bindable var store = store
        let on = store.prefs.publicCode
        Page {
            pageTitle("Volunteer code", eyebrow: "Extended circle",
                      sub: "A 4-digit code for people outside the family who want to help, like neighbors, a church group, or coworkers.")
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    ForEach(Array(PUBLIC_CODE), id: \.self) { c in
                        Text(String(c)).font(.title(34)).foregroundStyle(on ? Color.navy : Color.muted)
                            .frame(width: 54, height: 64).background(.white.opacity(0.85), in: .rect(cornerRadius: 14))
                    }
                }
                .accessibilityElement().accessibilityLabel("Code \(PUBLIC_CODE.map(String.init).joined(separator: " "))")
                Toggle(isOn: $store.prefs.publicCode.animation(.snappy)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(on ? "Code is on" : "Code is off").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                        Text(on ? "Anyone with it can offer help" : "No one can use it right now").font(.meta).foregroundStyle(Color.muted)
                    }
                }
                HStack(spacing: 10) {
                    Button("Share code") {
                        if on { share = "Want to help? Enter code \(PUBLIC_CODE) in Shoal." } else { store.say("Turn the code on first") }
                    }
                    .buttonStyle(PrimaryButton(enabled: on))
                    Button("Make a new one") { store.say("New code made. The old one stops working.") }.buttonStyle(GhostButton())
                }
            }
            .glassCard()

            SectionH(text: "How it works")
            VStack(alignment: .leading, spacing: 14) {
                step(1, "Share the code", "Text it, post it, or put it in a church bulletin.")
                step(2, "They enter it in Shoal", "Volunteers only see the tasks you share below.")
                step(3, "Someone offers to help", "You get a note with their first name, so you can say thanks.")
            }
            .glassCard()

            SectionH(text: "Shared with volunteers")
            VStack(spacing: 0) {
                if store.volunteerShared.isEmpty {
                    Text("Nothing shared yet.").font(.meta).foregroundStyle(Color.muted).padding(.vertical, 10)
                }
                ForEach(store.volunteerShared) { v in
                    if v.id != store.volunteerShared.first?.id { RowSep() }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(v.n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            Text(v.taken.map { "\($0) offered to help" } ?? v.m).font(.meta).foregroundStyle(v.taken == nil ? Color.muted : Color.shoalBlue)
                        }
                        Spacer(minLength: 4)
                        pill("Stop", filled: false) {
                            withAnimation(.snappy) { store.volunteerShared.removeAll { $0.id == v.id } }
                            store.say("No longer shared with volunteers")
                        }
                    }
                    .padding(.vertical, 10)
                }
                RowSep()
                Button { adding = true } label: {
                    Label("Share another task", systemImage: "plus").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12).contentShape(.rect)
                }
                .buttonStyle(Pressable())
            }
            .glassCard(padding: 12)

            HStack(alignment: .top, spacing: 10) {
                seesCard("Volunteers see", ["Tasks you share here", "That a family needs help"], icon: "checkmark", tint: .shoalBlue)
                seesCard("They never see", ["Names or the address", "Medical details or jars"], icon: "xmark", tint: .muted)
            }
            .padding(.top, 8)
            Button("See what volunteers see") { store.role = .volunteer }.buttonStyle(GhostButton()).padding(.top, 6)
        }
        .shareSheet($share) { via in if via != nil { store.say("Code sent") } }
        .sheet(isPresented: $adding) { VolunteerAddSheet() }
    }

    private func step(_ i: Int, _ t: String, _ m: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(i)").font(.app(14, .bold)).foregroundStyle(Color.shoalBlue).frame(width: 28, height: 28).background(Color.blueTint, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                Text(m).font(.meta).foregroundStyle(Color.muted)
            }
        }
    }

    private func seesCard(_ t: String, _ lines: [String], icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t).font(.app(14, .semibold)).foregroundStyle(Color.sectionInk)
            ForEach(lines, id: \.self) { l in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: icon).font(.system(size: 11, weight: .bold)).foregroundStyle(tint)
                    Text(l).font(.app(14)).foregroundStyle(Color.ink)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18, padding: 12)
    }
}

struct VolunteerAddSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let shared = Set(store.volunteerShared.compactMap(\.from))
        let list = store.active.filter { !shared.contains($0.id) && $0.w == .small }.prefix(8)
        NavigationStack {
            List {
                Section {
                    ForEach(Array(list)) { t in
                        Button {
                            store.volunteerShared.append(VolTask(id: "s\(t.id)", from: t.id, n: t.n, m: "From anywhere · first come"))
                            dismiss(); store.say("Shared with volunteers")
                        } label: {
                            HStack(spacing: 12) {
                                t.stone(base: 22).frame(width: 30)
                                Text(t.n).font(.app(15)).foregroundStyle(Color.ink)
                                Spacer()
                                Text("Share").font(.app(14, .semibold)).foregroundStyle(Color.shoalBlue)
                            }
                        }
                    }
                    if list.isEmpty { Text("No light tasks to share yet.").font(.meta).foregroundStyle(Color.muted) }
                } footer: {
                    Text("Light tasks someone could do without visiting. Volunteers won't see who it's for.")
                }
            }
            .navigationTitle("Share a task").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
