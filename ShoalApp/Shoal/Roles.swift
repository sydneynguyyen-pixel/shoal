import SwiftUI

// "See Shoal as someone else": what the nurse, the trusted circle, a kid and a volunteer each see.
// Matches the web's roles.js. Opens over the app with a bar to switch or go back to your own view.
// Also the tour (web tour.js), as cards that walk through the tabs.

enum Role: String, Identifiable, CaseIterable {
    case main, nurse, trusted, publicCode, kid, volunteer
    var id: String { rawValue }
    var who: String { ["main": "You", "nurse": "Ana", "trusted": "Nora", "publicCode": "Anyone", "kid": "Leo", "volunteer": "A volunteer"][rawValue]! }
    var label: String { ["main": "Main caregiver", "nurse": "Nurse or doula", "trusted": "Trusted circle", "publicCode": "Public code", "kid": "Kid or teen", "volunteer": "Volunteer code"][rawValue]! }
    var sees: String { [
        "main": "The whole plan, every jar, and the care page.",
        "nurse": "Visits, the family's notes, and meds (view only).",
        "trusted": "Her own tasks and light ones she can pick up. No medical details.",
        "publicCode": "A page anyone with the code can open. No account.",
        "kid": "Their own small jobs, in plain words. Never urgent.",
        "volunteer": "Only tasks the family shares. No names, no address.",
    ][rawValue]! }
    var img: String? { self == .main ? "avatar-you" : self == .trusted ? "avatar-nora" : nil }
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

private func whenLabel(_ d: Date) -> String {
    let day = daysFromToday(d) == 0 ? "Today" : daysFromToday(d) == 1 ? "Tomorrow" : d.formatted(.dateTime.weekday(.wide))
    return "\(day) · \(d.formatted(date: .omitted, time: .shortened))"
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
                                    Text(r == .main ? r.label : "\(r.label) · \(r.who)").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                                    Text(r.sees).font(.meta).foregroundStyle(Color.muted)
                                }
                                Spacer(minLength: 4)
                                if current { Image(systemName: "checkmark").foregroundStyle(Color.shoalBlue) }
                            }
                        }
                    }
                } footer: { Text("Everyone helps from their own view. Pick one to see what they see.") }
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
            (Text("Viewing as ") + Text(role.who).bold() + Text(" · \(role.label)"))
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
    @State private var visit: Visit?
    @State private var asking = false

    var body: some View {
        let next = store.visits.first { !$0.done }
        let pill = store.tasks.first { $0.n.lowercased().contains("pill") && !$0.notes.isEmpty }?.notes ?? "The pill box is filled on Sundays."
        Page {
            title("Hi, Ana", eyebrow: "\(LOVED)'s care team · Hospice nurse")
            if let v = next {
                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow(text: "Next visit")
                    Text(whenLabel(v.at)).font(.app(18, .semibold)).foregroundStyle(Color.ink)
                    if let h = v.home {
                        Label("\(store.name(h)) will be home", systemImage: "house").font(.meta).foregroundStyle(Color.muted)
                    } else {
                        Label("No one has said they'll be home yet", systemImage: "exclamationmark.triangle").font(.meta).foregroundStyle(Color(hex: 0x8a5a07))
                    }
                    Button("Check in after the visit") { visit = v }.buttonStyle(PrimaryButton()).padding(.top, 4)
                }
                .glassCard()
            }

            SectionH(text: "This week")
            VStack(spacing: 0) {
                ForEach(store.visits) { v in
                    if v.id != store.visits.first?.id { RowSep() }
                    taskRow(whenLabel(v.at), v.done ? v.note : v.home.map { "\(store.name($0)) will be home" } ?? "No one home yet") {
                        if v.done { Badge(text: "Done") } else { smallButton("Check in", filled: false) { visit = v } }
                    }
                }
            }
            .glassCard(padding: 12)

            SectionH(text: "Notes from the family")
            VStack(spacing: 0) {
                note("mom", "Morning meds at 8. \(LOVED) takes them with applesauce.")
                RowSep()
                note("you", pill)
                RowSep()
                note("bill", "The stair rail is loose. Please use the back door.")
            }
            .glassCard(padding: 12)

            NavigationLink(value: "care") {
                HStack(spacing: 12) {
                    Image(systemName: "cross.case").font(.system(size: 16, weight: .medium)).foregroundStyle(Color.shoalBlue)
                        .frame(width: 38, height: 38).background(Color.blueTint, in: .circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Meds and allergies").font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                        Text("View only").font(.meta).foregroundStyle(Color.muted)
                    }
                    Spacer(); Chevron()
                }
                .contentShape(.rect)
            }
            .buttonStyle(Pressable()).glassCard(padding: 12).padding(.top, 10)

            SectionH(text: "You asked the family for")
            VStack(spacing: 0) {
                ForEach(store.nurseAsks, id: \.self) { id in
                    if let t = store.task(id) {
                        taskRow(t.n, t.done ? "Done" : t.who.map { "\(store.name($0)) has it" } ?? "Waiting for someone") { EmptyView() }
                        RowSep()
                    }
                }
                Button { asking = true } label: {
                    Label("Ask for something", systemImage: "plus").font(.app(15, .semibold)).foregroundStyle(Color.shoalBlue)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12).contentShape(.rect)
                }
                .buttonStyle(Pressable())
            }
            .glassCard(padding: 12)

            seesNote("Ana sees visit times, the notes the family shares, meds and allergies (view only), and what she's asked for. She doesn't see the family's other tasks or who's doing more.")
        }
        .sheet(item: $visit) { VisitSheet(v: $0) }
        .sheet(isPresented: $asking) { AskSheet() }
    }

    private func note(_ who: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Avatar(p: store.person(who), size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.name(who)).font(.app(14, .semibold)).foregroundStyle(Color.ink)
                Text(text).font(.app(14.5)).foregroundStyle(Color.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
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
            FlowChips(items: ["Comfortable today", "Ate a little", "Needs more pillows", "Call me tonight"]) { c in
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

struct AskSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(["Pick up wound-care supplies", "Be home for the bed delivery", "Get more chux pads", "Call me about pain meds"], id: \.self) { n in
                        Button(n) {
                            let id = "ra\(store.tasks.count)\(Int.random(in: 100...999))"
                            store.tasks.append(CareTask(id: id, n: n, who: nil, w: .small, cat: "drive", kind: .once, date: addDays(2),
                                                        notes: "Asked by Ana, the hospice nurse."))
                            store.nurseAsks.append(id)
                            dismiss(); store.say("Added to the family's open tasks")
                        }
                        .font(.app(15.5)).foregroundStyle(Color.ink)
                    }
                } footer: { Text("It shows up in their open tasks, and whoever's free can take it.") }
            }
            .navigationTitle("Ask the family").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Trusted circle

struct TrustedView: View {
    @Environment(Store.self) private var store
    struct Item: Identifiable { let id: String; var n: String; var meta: String; var who: String?; var done = false }
    @State private var yours = [Item(id: "groc", n: "Order groceries for Sat", meta: "due Sat", who: "you")]
    @State private var shared = [
        Item(id: "chair", n: "Pick up shower chair", meta: "due Sat · remote", who: nil),
        Item(id: "drive", n: "Drive to Thursday visit", meta: "Thu 1:30 PM", who: nil),
        Item(id: "ins", n: "Call insurance", meta: "Fri", who: "sam"),
    ]

    var body: some View {
        Page {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Hi Nora").font(.title(32)).foregroundStyle(Color.navy)
                    Text("You're helping \(FAMILY)'s family").font(.body15).foregroundStyle(Color.muted)
                }
                Spacer()
                Avatar(p: store.person("nora"), size: 48)
            }
            .padding(.top, 8)

            if let n = store.thankNotes.first(where: { $0.from == "you" && $0.to == "nora" }) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image("avatar-you").resizable().scaledToFill().frame(width: 28, height: 28).clipShape(.circle)
                        Text("\(FAMILY) says thank you").font(.app(15, .semibold)).foregroundStyle(Color.ink)
                        Spacer()
                        Text("Just now").font(.meta).foregroundStyle(Color.muted)
                    }
                    if let img = n.image {
                        PhotoFill(image: Image(uiImage: img), height: 220)
                    }
                    if let b = n.body { Text("“\(b)”").font(.title(20)).foregroundStyle(Color.navy).fixedSize(horizontal: false, vertical: true) }
                    if let v = n.voice { VoicePill(clip: v) }
                }
                .glassCard(padding: 14)
                .transition(.opacity)
            }

            VStack(spacing: 0) {
                ForEach(yours) { t in
                    if t.id != yours.first?.id { RowSep() }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.n).font(.app(16, .semibold)).foregroundStyle(t.done ? Color.muted : Color.ink).strikethrough(t.done)
                            Text("You · \(t.meta)").font(.meta).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 4)
                        if t.done {
                            Label("Done", systemImage: "checkmark.circle.fill").font(.app(14, .semibold)).foregroundStyle(Color(hex: 0x2e8b57))
                                .transition(.scale.combined(with: .opacity))
                        } else {
                            smallButton("Done") { done(t.id) }
                        }
                    }
                    .padding(.vertical, 10)
                }
            }
            .glassCard(padding: 14)

            SectionH(text: "Shared with you")
            VStack(spacing: 0) {
                ForEach(shared) { t in
                    if t.id != shared.first?.id { RowSep() }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.n).font(.app(15.5, .semibold)).foregroundStyle(Color.ink)
                            Text("\(t.who.map { store.name($0) } ?? "Unassigned") · \(t.meta)").font(.meta).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 4)
                        if let w = t.who { Avatar(p: store.person(w), size: 30) }
                        else { smallButton("Take", filled: false) { take(t.id) } }
                    }
                    .padding(.vertical, 10)
                }
                if shared.isEmpty { Text("Nothing else right now.").font(.meta).foregroundStyle(Color.muted).padding(.vertical, 10) }
            }
            .glassCard(padding: 14)

            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "From \(FAMILY)")
                Text("“Thank you for the groceries last week. \(LOVED) loved the peaches.”")
                    .font(.title(20)).foregroundStyle(Color.navy).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Image("avatar-you").resizable().scaledToFill().frame(width: 26, height: 26).clipShape(.circle)
                    Text(FAMILY).font(.app(14, .semibold)).foregroundStyle(Color.ink)
                }
            }
            .glassCard()
            .padding(.top, 8)

            HStack(spacing: 8) {
                Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(Color.muted)
                Text("You only see what the family shares with you.").font(.app(13.5)).foregroundStyle(Color.muted)
            }
            .frame(maxWidth: .infinity).padding(.top, 14)
        }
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
                Text("No account needed. The family sees your first name only if you share it.").font(.app(13.5)).foregroundStyle(Color.muted)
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
    TourStep(tab: 1, t: "Family", d: "Everyone helping, your trusted circle, and volunteers."),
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
