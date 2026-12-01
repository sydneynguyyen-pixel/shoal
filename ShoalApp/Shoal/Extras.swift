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
        prefs = Prefs(); prefs.publicCode = sample; role = nil; visits = demoVisits()
        careTeam = sample ? demoTeam() : []; skills = sample ? demoSkills() : []; visitQs = sample ? demoQs() : []
        visitNote = nil; trustedPaused = false; volJoined = false; volName = ""; tourStep = nil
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

// How-to answers about Shoal itself. "Show me" takes you there.
struct HowTo: Identifiable {
    let id: String
    let q: String
    let icon: String
    let steps: [String]
    let go: @MainActor (Store) -> Void
}

@MainActor let HOWTOS: [HowTo] = [
    HowTo(id: "handoff", q: "Hand off a task", icon: "arrow.left.arrow.right",
          steps: ["Open the task from your jar.", "Tap Hand off and pick who.", "Choose just this once, or from now on."],
          go: { $0.paths[4] = []; $0.tab = 4 }),
    HowTo(id: "add", q: "Add family or a neighbor", icon: "person.badge.plus",
          steps: ["Go to Circle.", "Tap Add, then pick family.", "Or open Trusted circle for neighbors and friends."],
          go: { $0.paths[1] = []; $0.tab = 1 }),
    HowTo(id: "thank", q: "Say thank you", icon: "heart",
          steps: ["Go to Thanks.", "Tap Thank next to someone who helped.", "Add a photo, a voice note or a few words."],
          go: { $0.paths[2] = []; $0.tab = 2 }),
    HowTo(id: "new", q: "Add a new task", icon: "plus.circle",
          steps: ["Name the task.", "Pick a size: small, medium or big.", "Shoal suggests who has room."],
          go: { $0.paths[0] = []; $0.tab = 0; $0.go(.newTask) }),
]

struct CareContact: Identifiable {
    let id: String, name: String, role: String, when: String, line: String, tint: UInt32
}

let CARE_TEAM: [CareContact] = [
    CareContact(id: "ana", name: "Ana", role: "Nurse", when: "Tue & Fri", line: "(408) 555-0139", tint: 0x418ef3),
    CareContact(id: "rosa", name: "Rosa", role: "Social worker", when: "Weekdays", line: "(408) 555-0167", tint: 0x2070d9),
    CareContact(id: "dr", name: "Dr. Patel", role: "Hospice doctor", when: "Via hospice", line: HOSPICE.line, tint: 0x3aa58a),
]

struct ResourcesView: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var open: Resource?
    @State private var how: HowTo?
    @State private var planning = false

    var body: some View {
        Page {
            Text("Help").font(.title(32)).foregroundStyle(Color.navy)

            // The one thing to find fast.
            UrgentCalls()

            // 3. Using Shoal.
            SectionH(text: "How do I…")
            VStack(spacing: 0) {
                ForEach(HOWTOS) { h in
                    if h.id != HOWTOS.first?.id { RowSep() }
                    Button { how = h } label: {
                        HStack(spacing: 12) {
                            iconDot(h.icon, size: 34)
                            Text(h.q).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            Spacer(minLength: 4)
                            Chevron()
                        }
                        .padding(.vertical, 9).contentShape(.rect)
                    }
                    .buttonStyle(Pressable())
                }
                RowSep()
                Button { store.startTour() } label: {
                    HStack(spacing: 12) {
                        iconDot("sparkles", size: 34)
                        Text("Take the tour").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                        Spacer(minLength: 4)
                        Text("1 min").font(.meta).foregroundStyle(Color.muted)
                        Chevron()
                    }
                    .padding(.vertical, 9).contentShape(.rect)
                }
                .buttonStyle(Pressable())
            }
            .glassCard(padding: 12)

            // 4. Support for the family.
            SectionH(text: "Support")
            HStack(spacing: 10) {
                supportTile(RESOURCES["grief"]!, "Grief support")
                supportTile(RESOURCES["money"]!, "Paying for things")
            }

            // 5. Planning ahead, folded until someone is ready.
            if planning {
                SectionH(text: "Planning ahead")
                VStack(spacing: 0) {
                    topicRow(RESOURCES["after"]!)
                    RowSep()
                    topicRow(RESOURCES["funeral"]!)
                }
                .glassCard(padding: 12)
                Button("Fold away") { withAnimation(.snappy) { planning = false } }
                    .font(.app(14.5, .semibold)).foregroundStyle(Color.muted).frame(maxWidth: .infinity)
            } else {
                Button { withAnimation(.snappy) { planning = true } } label: {
                    HStack(spacing: 12) {
                        iconDot("leaf", tint: Color(hex: 0x5b7a6a), size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Planning ahead").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            Text("End of life and after. Open when ready.").font(.meta).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.muted)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(Pressable())
                .glassCard(padding: 14)
            }

            // 6. Anything else.
            Button { store.tab = 3 } label: {
                HStack(spacing: 12) {
                    Image("pebble_think_01").resizable().scaledToFit().frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Still stuck?").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                        Text("Ask Pebble anything").font(.meta).foregroundStyle(Color.muted)
                    }
                    Spacer(minLength: 4)
                    Text("Ask").font(.app(14, .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(height: 34).background(Color.shoalBlue, in: .capsule)
                }
                .pearl(radius: 20, padding: 14)
            }
            .buttonStyle(Pressable())
            .padding(.top, 8)
        }
        .sheet(item: $open) { ResourceSheet(r: $0) }
        .sheet(item: $how) { HowSheet(h: $0) }
    }

    private func supportTile(_ r: Resource, _ title: String) -> some View {
        Button { open = r } label: {
            VStack(alignment: .leading, spacing: 10) {
                iconDot(r.icon, size: 34)
                Text(title).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.78), in: .rect(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(hex: 0x13315d, 0.06)))
            .contentShape(.rect)
        }
        .buttonStyle(Pressable())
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

struct HowSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var h: HowTo
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                iconDot(h.icon, size: 40)
                Text(h.q).font(.title(24)).foregroundStyle(Color.navy)
            }
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(h.steps.enumerated()), id: \.offset) { i, st in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)").font(.app(14, .semibold)).foregroundStyle(Color.shoalBlue)
                            .frame(width: 26, height: 26).background(Color.blueTint, in: .circle)
                        Text(st).font(.body15).foregroundStyle(Color.ink).padding(.top, 3)
                    }
                }
            }
            Spacer(minLength: 0)
            Button("Show me") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { h.go(store) } }
                .buttonStyle(PrimaryButton())
        }
        .padding(24)
        .presentationDetents([.height(330)])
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
                    Text("Opens in your browser.").font(.app(13)).foregroundStyle(Color.muted)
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
            Text("No streaks, no rankings.").font(.meta).foregroundStyle(Color.muted).padding(.horizontal, 4)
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
            case .urgent: "Urgent"; case .request: "Hand-off"; case .done: "Finished"
            case .meds: "Dose given"; case .thanks: "Thank-you"; case .visit: "Nurse visit" } }
        var icon: String { switch self {
            case .urgent: "exclamationmark"; case .request: "arrow.left.arrow.right"; case .done: "checkmark"
            case .meds: "pills"; case .thanks: "heart.fill"; case .visit: "cross.case" } }
    }
    struct Act { var label: String; var primary = false; var run: () -> Void }
    let id: String
    var kind: Kind
    var when: String
    var today = true
    var who: Person?
    var task: CareTask?
    var n: String
    var m: String
    var needs = false
    var acts: [Act] = []
    var open: (() -> Void)?
}

struct NotificationsView: View {
    @Environment(Store.self) private var store
    @State private var thanking: String?

    var body: some View {
        let list = items
        let needs = list.filter(\.needs), rest = list.filter { !$0.needs }
        Page {
            pageTitle("Notifications")
            if list.isEmpty {
                Text("You're all caught up.").font(.body15).foregroundStyle(Color.muted).padding(.top, 20)
            }
            section("Needs you", needs)
            section("Today", rest.filter(\.today))
            section("Earlier", rest.filter { !$0.today })
            Button("Choose what you get") { store.go(.recapSettings) }
                .font(.app(14.5, .semibold)).foregroundStyle(Color.shoalBlue).frame(maxWidth: .infinity).padding(.top, 8)
        }
        .onDisappear { store.seenNotes.formUnion(list.map(\.id)) }
        .fullScreenCover(item: Binding(get: { thanking.map { IdBox(id: $0) } }, set: { thanking = $0?.id })) { ThankFlow(to: $0.id) }
    }

    @ViewBuilder private func section(_ title: String, _ list: [NoteItem]) -> some View {
        if !list.isEmpty {
            SectionH(text: title)
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { k, n in
                    if k > 0 { RowSep() }
                    row(n)
                }
            }
            .glassCard(padding: 12)
        }
    }

    private func row(_ n: NoteItem) -> some View {
        let unread = !store.seenNotes.contains(n.id)
        return HStack(alignment: .top, spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let t = n.task { t.stone(base: 24).frame(width: 40, height: 40).background(Color.white.opacity(0.6), in: .circle) }
                    else if let p = n.who { Avatar(p: p, size: 40) }
                    else { iconDot(n.kind.icon, size: 40) }
                }
                if n.task == nil {
                    Image(systemName: n.kind.icon).font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(n.kind == .thanks ? Color.thanks : n.kind == .urgent ? Color.amber : Color.shoalBlue, in: .circle)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                        .offset(x: 3, y: 3)
                        .accessibilityLabel(n.kind.badge)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(n.n).font(.app(15, unread ? .semibold : .medium)).foregroundStyle(Color.ink).multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    Text(n.when).font(.app(12.5)).foregroundStyle(Color.muted).fixedSize()
                    if unread { Circle().fill(Color.shoalBlue).frame(width: 8, height: 8).accessibilityLabel("New") }
                }
                if !n.m.isEmpty {
                    Text(n.m).font(.app(14)).foregroundStyle(Color.muted).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                if !n.acts.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(Array(n.acts.enumerated()), id: \.offset) { _, a in
                            Button {
                                store.seenNotes.insert(n.id)
                                withAnimation(.snappy) { a.run() }
                            } label: {
                                Text(a.label).font(.app(14, .semibold))
                                    .foregroundStyle(a.primary ? .white : Color.shoalBlue)
                                    .padding(.horizontal, 14).frame(height: 34)
                                    .background(a.primary ? Color.shoalBlue : Color.blueTint, in: .capsule)
                            }
                            .buttonStyle(Pressable())
                        }
                    }
                    .padding(.top, 6)
                }
            }
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
        .onTapGesture { store.seenNotes.insert(n.id); n.open?() }
        .accessibilityElement(children: .contain)
    }

    private var items: [NoteItem] {
        var out: [NoteItem] = []
        for r in store.requests {
            out.append(NoteItem(id: "rq\(r.id)", kind: .request, when: "8:40 AM", who: store.person(r.from),
                                n: "\(store.name(r.from)) asked you to take “\(r.n)”", m: r.note, needs: true,
                                acts: [.init(label: "Take it", primary: true) { store.answer(r, yes: true) },
                                       .init(label: "Not this time") { store.answer(r, yes: false) }]))
        }
        for t in store.active.filter(\.urgent).prefix(2) {
            let mine = t.who == "you" || t.who == nil
            out.append(NoteItem(id: "u\(t.id)", kind: .urgent, when: "Now", task: t, n: "\(t.n) is \(t.dueLabel)",
                                m: t.who == nil ? "No one has it yet" : t.who == "you" ? "It's yours" : "\(store.name(t.who)) has it",
                                needs: mine,
                                acts: t.who == nil ? [.init(label: "Take it", primary: true) { store.take(t.id) },
                                                      .init(label: "Find someone") { store.pebbleHandoff(t.id) }]
                                     : t.who == "you" ? [.init(label: "Hand off") { store.pebbleHandoff(t.id) }] : [],
                                open: { store.go(.task(t.id)) }))
        }
        for t in store.tasks where t.handoff != nil && t.handoff?.pending == false {
            let h = t.handoff!, ok = h.status == .accepted
            out.append(NoteItem(id: "h\(t.id)", kind: ok ? .done : .request, when: h.when.isEmpty ? "Today" : h.when, who: store.person(h.who),
                                n: ok ? "\(store.name(h.who)) said yes to “\(t.n)”" : "\(store.name(h.who)) can't take “\(t.n)”",
                                m: ok ? (h.once ? "Covering it this time" : "It's in \(store.name(h.who))'s jar now") : h.why, needs: !ok,
                                acts: ok ? [.init(label: "Say thanks") { thanking = h.who }] : [.init(label: "Ask someone else", primary: true) { store.pebbleHandoff(t.id) }],
                                open: { store.go(.task(t.id)) }))
        }
        for t in store.tasks where t.handoff?.pending == true && !t.done {
            out.append(NoteItem(id: "p\(t.id)", kind: .request, when: "Just now", task: t, n: "Waiting on \(store.name(t.handoff?.who))",
                                m: "“\(t.n)”", acts: [.init(label: "Cancel") { store.cancelHandoff(t.id) }], open: { store.go(.task(t.id)) }))
        }
        for t in store.tasks where t.done && t.doneAt != nil && t.who != "you" && t.who != nil {
            let thanked = store.thanked.contains(t.id)
            let when = t.doneAt!.components(separatedBy: ",")[0]
            out.append(NoteItem(id: "f\(t.id)", kind: .done, when: when, today: when == "Just now" || when.hasSuffix("M"), who: store.person(t.who),
                                n: "\(store.name(t.who)) finished “\(t.n)”", m: thanked ? "You said thanks" : "", needs: false,
                                acts: thanked ? [] : [.init(label: "Say thanks", primary: true) { store.thanked.insert(t.id); thanking = t.who }],
                                open: { store.go(.task(t.id)) }))
        }
        for d in store.doses.sorted(by: { $0.at > $1.at }).filter({ id in store.meds.first { $0.id == id.med }?.prn == true }).prefix(2) {
            let m = store.meds.first { $0.id == d.med }!, open = store.careUnlocked
            let by = d.by == "you" ? "You" : store.name(d.by), at = d.at.formatted(date: .omitted, time: .shortened)
            out.append(NoteItem(id: "d\(d.id)", kind: .meds, when: at, today: Calendar.current.isDateInToday(d.at), who: store.person(d.by),
                                n: open ? "\(by) gave \(m.amt) of \(m.name.lowercased())" : "\(by) logged a dose",
                                m: open ? "Next dose okay after \(d.at.addingTimeInterval(Double(m.every) * 3600).formatted(date: .omitted, time: .shortened))" : "",
                                open: { store.go(.care(nurse: false)) }))
        }
        for v in store.visits where v.done && !v.note.isEmpty {
            out.append(NoteItem(id: "v\(v.id)", kind: .visit, when: fmtDate(v.at), today: false, n: "Ana checked in after the visit", m: v.note))
        }
        let others = store.people.filter { $0.id != "you" && !$0.invited }
        if store.prefs.little, let a = others.count > 1 ? others[1] : others.first {
            out.append(NoteItem(id: "t1", kind: .thanks, when: "9:15 AM", who: a, n: "\(a.name) thanked you", m: "“Thanks for covering the pharmacy call. I owe you one.”",
                                open: { store.tab = 2 }))
        }
        if store.prefs.little, let b = others.first {
            out.append(NoteItem(id: "t2", kind: .thanks, when: "Yesterday", today: false, who: b, n: "\(b.name) sent you a heart", m: "For picking up groceries"))
        }
        return out
    }
}

private struct IdBox: Identifiable { let id: String }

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
                      sub: "For neighbors, church, or coworkers who want to help.")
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

// MARK: - Something's wrong (from the web, PR #4)
// One screen, one tap from Home. Hospice first, not 911. No Pebble here.

let PHARMACY = (name: "Rexall Pharmacy", line: "(408) 555-0178")

/// Who to call, at the top of Help.
struct UrgentCalls: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL

    var body: some View {
        let call = CallAction(store: store, openURL: openURL)
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "cross.case.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 42, height: 42).background(.white.opacity(0.18), in: .circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Call hospice first").font(.app(19, .semibold)).foregroundStyle(.white)
                        Text("\(HOSPICE.name) · day or night").font(.app(14)).foregroundStyle(.white.opacity(0.8))
                    }
                }
                Button { call(HOSPICE.name, HOSPICE.line) } label: {
                    Label("Call \(HOSPICE.line)", systemImage: "phone.fill").font(.app(17, .semibold)).foregroundStyle(Color.navy)
                        .frame(maxWidth: .infinity).frame(height: 52).background(.white, in: .capsule)
                }
                .buttonStyle(Pressable())
                Text("Not 911. A nurse comes to \(LOVED), the way he wanted.").font(.app(13.5)).foregroundStyle(.white.opacity(0.8))
            }
            .padding(18)
            .background(LinearGradient(colors: [Color(hex: 0x2070d9), Color(hex: 0x13315d)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 24))
            .shadow(color: Color(hex: 0x13315d, 0.2), radius: 16, y: 8)

            SectionH(text: "Then")
            VStack(spacing: 0) {
                if let n = store.nurse {
                    contact(AnyView(RoleDot(role: n.role, name: n.name, size: 40)), n.name, n.role.rawValue, fmtPhone(n.phone), text: true)
                    RowSep()
                }
                contact(AnyView(RoleDot(role: .nurse, name: "Dr. Patel", size: 40)), "Dr. Patel", "Hospice doctor · via hospice", HOSPICE.line)
                RowSep()
                contact(AnyView(dot("cross.vial")), PHARMACY.name, "Meds and supplies", PHARMACY.line)
            }
            .glassCard(padding: 12)

            SectionH(text: "For you")
            VStack(spacing: 0) {
                if let r = store.careTeam.first(where: { $0.role == .social }) {
                    contact(AnyView(RoleDot(role: r.role, name: r.name, size: 40)), r.name, "Social worker", fmtPhone(r.phone), text: true)
                    RowSep()
                }
                contact(AnyView(dot("heart.text.square")), "988 Lifeline", "Call or text, any time", "988", text: true)
            }
            .glassCard(padding: 12)
        }
    }

    private func dot(_ icon: String) -> some View {
        Image(systemName: icon).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.shoalBlue)
            .frame(width: 40, height: 40).background(Color.blueTint, in: .circle)
    }

    private func contact(_ lead: AnyView, _ name: String, _ sub: String, _ line: String, text: Bool = false) -> some View {
        let call = CallAction(store: store, openURL: openURL)
        return HStack(spacing: 12) {
            lead
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                Text(sub).font(.meta).foregroundStyle(Color.muted).lineLimit(1)
            }
            Spacer(minLength: 4)
            if text {
                round("message.fill") { openContact("sms", line, store) }.accessibilityLabel("Text \(name)")
            }
            round("phone.fill") { call(name, line) }.accessibilityLabel("Call \(name)")
        }
        .padding(.vertical, 10)
    }

    private func round(_ icon: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.shoalBlue)
                .frame(width: 40, height: 40).background(Color.blueTint, in: .circle)
        }
        .buttonStyle(Pressable())
    }
}
