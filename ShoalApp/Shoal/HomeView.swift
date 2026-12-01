import SwiftUI

struct HomeView: View {
    @Environment(Store.self) private var store
    @State private var stackOpen = false

    var body: some View {
        let urgent = store.active.filter(\.urgent).sorted { $0.date < $1.date }
        Page(sky: true) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(TODAY.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .font(.app(13, .medium)).foregroundStyle(Color.navy.opacity(0.65))
                    Text("Good morning").font(.title(30)).foregroundStyle(Color.navy)
                }
                Spacer()
                HStack(spacing: 2) {
                    headButton("questionmark.circle", "Help") { store.go(.resources) }
                    headButton("bell", "Notifications", dot: store.unseenCount) { store.go(.notifications) }
                    Button { store.go(.settings) } label: {
                        Avatar(p: store.person("you"), size: 34).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .padding(.top, 6).padding(.bottom, 8)

            NoteStack(urgent: urgent, finished: nil, open: $stackOpen)

            SetupCard()

            // A new account sees just the next step; the week and jars come in once there are tasks.
            if !store.tasks.isEmpty {
                LoadCard()
                JarTile()
                WeekCard()
                if store.kit == true { KitLine() }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func headButton(_ icon: String, _ label: String, dot: Int = 0, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Image(systemName: icon).font(.system(size: 21, weight: .regular)).foregroundStyle(Color.navy)
                .frame(width: 44, height: 44)
                .overlay(alignment: .topTrailing) {
                    if dot > 0 {
                        Text("\(dot)").font(.app(11, .bold)).foregroundStyle(.white).monospacedDigit()
                            .frame(minWidth: 18, minHeight: 18).background(Color.amber, in: .capsule)
                            .overlay(Capsule().strokeBorder(.white, lineWidth: 1.5)).offset(x: -2, y: 4)
                    }
                }
        }
        .accessibilityLabel(dot > 0 ? "\(label), \(dot) new" : label)
    }
}

// Who's carrying what: everyone's jar, and Pebble's one idea for evening it out.
struct LoadCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let ppl = store.mainPeople
        let jarW: CGFloat = ppl.count > 4 ? 300 / CGFloat(ppl.count) : 62
        VStack(alignment: .leading, spacing: 10) {
            Text("Who's carrying what").font(.app(16, .semibold)).foregroundStyle(Color.ink)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(ppl) { p in
                    Button { store.go(.person(p.id)) } label: {
                        VStack(spacing: 4) {
                            Jar(who: p.id, width: jarW, lit: store.kit == true ? store.glow.lit : 1)
                            Text(p.id == "you" ? "You" : p.name).font(.app(13, .semibold)).foregroundStyle(Color.ink)
                            let h = store.load(p.id)
                            Text(p.invited ? "Invited" : "\(h) hr").font(.app(12)).monospacedDigit()
                                .foregroundStyle(h > p.cap ? Color.amber : Color.muted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(Pressable())
                    .accessibilityLabel("\(p.name), \(store.load(p.id)) hours this week")
                }
            }
            if let s = store.evenOut {
                HStack(spacing: 10) {
                    Image("pebble_offer_open_hands").resizable().scaledToFit().frame(width: 30, height: 30)
                    (Text(s.from.isEmpty ? "" : s.from == "you" ? "Your jar is heavy. " : "\(store.name(s.from))'s jar is heavy. ") + Text(s.p.name).bold() + Text(s.from.isEmpty ? " has room for “\(s.task.n)”." : " could take “\(s.task.n)”."))
                        .font(.app(14)).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("Ask") { store.handPick = s.p.id; store.go(.handoff(s.task.id, step: nil)) }
                        .font(.app(14, .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(height: 32).background(Color.shoalBlue, in: .capsule)
                }
                .pearl(radius: 16, padding: 10)
            }
        }
        .homeTile()
    }
}

// The physical kit, as one quiet line. It speaks up only when a stone needs moving or charging.
struct KitLine: View {
    @Environment(Store.self) private var store
    var body: some View {
        let out = store.stones.filter(\.out).count
        let move = store.moveStones.first
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Home kit").font(.title(24)).foregroundStyle(.white)
                    HStack(spacing: 6) {
                        Circle().fill(out > 0 || move != nil ? Color(hex: 0xf6d27c) : Color(hex: 0x6fd08c)).frame(width: 8, height: 8)
                        if let move, let t = store.task(move.key) {
                            Text("Move the \(t.w.label.lowercased()) stone to \(store.name(move.value))'s jar")
                        } else {
                            Text(out > 0 ? "\(plural(out, "stone")) needs charging" : "\(store.stones.count) stones · all in place")
                        }
                    }
                    .font(.app(14, .medium)).foregroundStyle(.white.opacity(0.8))
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.5)).padding(.top, 6)
            }
            KitBase()
            if let move {
                Button("Done, it's moved") { withAnimation(.snappy) { _ = store.moveStones.removeValue(forKey: move.key) }; store.say("Stone paired to \(store.name(move.value))") }
                    .font(.app(15, .semibold)).foregroundStyle(Color(hex: 0x0c1a30))
                    .frame(maxWidth: .infinity, minHeight: 44).background(.white, in: .capsule)
            }
        }
        .padding(18)
        .background(RadialGradient(colors: [Color(hex: 0x1d3a66), Color(hex: 0x0c1a30)], center: .bottom, startRadius: 10, endRadius: 300), in: .rect(cornerRadius: 24))
        .contentShape(.rect)
        .onTapGesture { store.go(.kit) }
    }
}

// The kit as you'd see it on the counter: paired stones glowing on the charging base, any that are off it set apart.
struct KitBase: View {
    @Environment(Store.self) private var store
    var body: some View {
        // The family's live stones, mixed across yellow, ice blue and white, like the jars on the kit page.
        let live = store.mainPeople.flatMap { store.mine($0.id) }.filter { !$0.done }
        let groups = [StoneState.urgent, .progress, .open].map { st in live.filter { $0.state == st } }
        let paired = (0..<7).flatMap { i in groups.compactMap { i < $0.count ? $0[i] : nil } }.prefix(7)
        let off = store.stones.filter(\.out).prefix(1)
        HStack(alignment: .bottom, spacing: 18) {
            ZStack(alignment: .bottom) {
                // The base: a soft lit tray.
                Capsule().fill(LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().strokeBorder(Color(hex: 0x8ec5ff, 0.35), lineWidth: 1))
                    .frame(height: 22)
                    .shadow(color: Color(hex: 0x6fb3ff, 0.35 * store.glow.lit), radius: 14, y: 2)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(paired)) { t in t.stone(base: 26, lit: store.glow.lit) }
                }
                .padding(.bottom, 9)
            }
            .frame(maxWidth: .infinity)
            ForEach(Array(off)) { s in
                VStack(spacing: 6) {
                    Stone(state: .done, w: s.size, base: 28, lit: 0)
                        .overlay(Ellipse().strokeBorder(Color(hex: 0xf6d27c), lineWidth: 1.5).padding(-5))
                    Label("\(s.battery)%", systemImage: "battery.25").font(.app(12, .semibold)).foregroundStyle(Color(hex: 0xf6d27c))
                }
            }
        }
        .padding(.top, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(paired.count) stones on the base, \(off.count) off charging")
    }
}

// The round chevron in a widget's top corner.
struct GoDot: View {
    var dark = false
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
            .foregroundStyle(dark ? .white.opacity(0.7) : Color(hex: 0xa3a9b3))
            .frame(width: 30, height: 30).background(dark ? Color.white.opacity(0.12) : Color(hex: 0xf1f0ec), in: .circle)
    }
}

// A Home widget: frosted white, or night blue for the kit.
struct HomeTile: ViewModifier {
    var dark = false
    func body(content: Content) -> some View {
        content
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if dark {
                    ZStack {
                        LinearGradient(colors: [Color(hex: 0x142a4c), Color(hex: 0x0b1730)], startPoint: .top, endPoint: .bottom)
                        RadialGradient(colors: [Color(hex: 0x2b5288), Color(hex: 0x2b5288, 0)], center: .topLeading, startRadius: 0, endRadius: 190)
                    }
                    .clipShape(.rect(cornerRadius: 26))
                } else {
                    RoundedRectangle(cornerRadius: 26).fill(.white.opacity(0.72))
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(dark ? 0.08 : 0.9)))
            .shadow(color: Color(hex: 0x13315d, 0.12), radius: 13, y: 10)
    }
}
extension View { func homeTile(dark: Bool = false) -> some View { modifier(HomeTile(dark: dark)) } }

struct TileTop: View {
    var label: String
    var dark = false
    var body: some View {
        HStack {
            Text(label).font(.app(14, .semibold)).foregroundStyle(dark ? Color(hex: 0xf1f5fb) : Color.ink)
            Spacer()
            GoDot(dark: dark)
        }
        .frame(minHeight: 34)
    }
}

struct JarTile: View {
    @Environment(Store.self) private var store
    var body: some View {
        let all = store.mine("you"), left = all.filter { !$0.done }.sorted { $0.date < $1.date }, urg = left.filter(\.urgent).count
        Button { store.paths[4] = []; store.tab = 4 } label: {
            HStack(alignment: .center, spacing: 18) {
                Jar(who: "you", width: 78)
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your jar").font(.title(24)).foregroundStyle(Color.navy)
                        Text(left.isEmpty ? "Nothing left" : "\(plural(left.count, "task")) · \(store.load("you"))h")
                            .font(.app(14)).foregroundStyle(Color.muted)
                    }
                    if let t = left.first {
                        HStack(spacing: 8) {
                            Stone(state: t.state, w: t.w, base: 18).frame(width: 24)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Next").font(.app(11.5, .semibold)).foregroundStyle(urg > 0 ? Color.amber : Color.blueLabel)
                                Text(t.n).font(.app(14.5, .semibold)).foregroundStyle(Color.ink).lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(.white.opacity(0.75), in: .rect(cornerRadius: 14))
                    }
                }
                Spacer(minLength: 0)
                Chevron()
            }
            .padding(18)
            .background(LinearGradient(colors: [Color(hex: 0xe6f1ff), Color(hex: 0xfdfaf4)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white, lineWidth: 1.5))
            .shadow(color: Color(hex: 0x13315d, 0.08), radius: 14, y: 6)
        }
        .buttonStyle(Pressable())
    }
}

struct KitTile: View {
    @Environment(Store.self) private var store
    var body: some View {
        let out = store.stones.filter(\.out).count, on = store.stones.count - out
        Button { store.go(.kit) } label: {
            VStack(alignment: .leading, spacing: 0) {
                TileTop(label: "Home kit", dark: true)
                Spacer(minLength: 14)
                HStack(spacing: 10) {
                    KitRing(f: Double(on) / Double(max(1, store.stones.count)), size: 46, line: 4, tint: Color(hex: 0x7fb1ff))
                    (Text("\(on)").font(.app(34, .semibold)).foregroundStyle(Color(hex: 0xf1f5fb))
                     + Text("/\(store.stones.count)").font(.app(17, .medium)).foregroundStyle(Color(hex: 0xd6e2f3, 0.66)))
                        .tracking(-0.7).monospacedDigit()
                }
                Text(out > 0 ? "\(plural(out, "stone")) off power" : "Glow \(store.glow == .on ? "on" : store.glow == .dim ? "dim" : "off") · charging")
                    .font(.app(12.5, out > 0 ? .semibold : .regular))
                    .foregroundStyle(out > 0 ? Color(hex: 0xf5c47e) : Color(hex: 0xd6e2f3, 0.66)).padding(.top, 4)
            }
            .frame(minHeight: 118, alignment: .top)
            .homeTile(dark: true)
        }
        .buttonStyle(Pressable())
    }
}

struct PeopleTile: View {
    @Environment(Store.self) private var store
    var body: some View {
        let helpers = store.people.filter { $0.id != "you" }, invited = helpers.filter(\.invited).count
        Button { store.tab = 2 } label: {
            VStack(alignment: .leading, spacing: 0) {
                TileTop(label: "People")
                Spacer(minLength: 14)
                HStack(spacing: -8) {
                    ForEach(helpers.prefix(4)) { p in Avatar(p: p, size: 36).overlay(Circle().strokeBorder(.white, lineWidth: 2)) }
                }
                Text("\(helpers.count - invited) helping\(invited > 0 ? " · \(invited) invited" : "")")
                    .font(.app(12.5)).foregroundStyle(Color.muted).padding(.top, 4)
            }
            .frame(minHeight: 118, alignment: .top)
            .homeTile()
        }
        .buttonStyle(Pressable())
    }
}

// The urgent task and a finished one, as iOS-style banners. Two stack up; tap to fan them out.
struct NoteStack: View {
    @Environment(Store.self) private var store
    var urgent: [CareTask]
    var finished: CareTask?
    @Binding var open: Bool

    private struct Note: Identifiable { let id: String; let kind: Int }
    @State private var reviewing = false

    var body: some View {
        let notes: [Note] = (store.visitNote.map { [Note(id: "v" + $0.id.uuidString, kind: 2)] } ?? []) + (urgent.first.map { store.dismissed.contains("u" + $0.id) ? [] : [Note(id: "u" + $0.id, kind: 0)] } ?? [])
            + (finished.map { [Note(id: $0.id, kind: 1)] } ?? [])
        if !notes.isEmpty {
            let stacked = notes.count > 1 && !open
            VStack(alignment: .trailing, spacing: 8) {
                ZStack(alignment: .top) {
                    if stacked {
                        RoundedRectangle(cornerRadius: 22).fill(.white.opacity(0.42))
                            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.8)))
                            .scaleEffect(x: 0.95).offset(y: 9)
                    }
                    if stacked {
                        banner(notes[0]).allowsHitTesting(false)
                            .overlay(Color.clear.contentShape(.rect).onTapGesture { withAnimation(.spring(duration: 0.45, bounce: 0.2)) { open = true } })
                            .accessibilityAddTraits(.isButton).accessibilityHint("Shows \(notes.count) notifications")
                    }
                }
                if !stacked {
                    ForEach(notes) { n in banner(n).transition(.move(edge: .top).combined(with: .opacity)) }
                    if notes.count > 1 {
                        Button("Show less") { withAnimation(.spring(duration: 0.45, bounce: 0.2)) { open = false } }
                            .font(.app(12.5, .semibold)).foregroundStyle(Color.navy)
                            .padding(.horizontal, 12).padding(.vertical, 5).background(.white.opacity(0.6), in: .capsule)
                    }
                }
            }
            .padding(.bottom, stacked ? 18 : 10)
        }
    }

    @ViewBuilder private func banner(_ n: Note) -> some View {
        let warm = Color(hex: 0xf6d27c)
        if n.kind == 2, let v = store.visitNote {
            row(tint: nil, title: "\(v.from)'s visit note has \(plural(v.tasks.count, "thing")) to add",
                body: v.asks.isEmpty ? "Pebble found them. You decide." : "And \(plural(v.asks.count, "thing")) to ask her about",
                cta: "Review", thumb: AnyView(Image("pebble_offer_open_hands").resizable().scaledToFit().frame(width: 28, height: 28)),
                action: { reviewing = true }, clear: { store.visitNote = nil })
                .sheet(isPresented: $reviewing) { VisitNoteSheet() }
        } else if n.kind == 0, let u = urgent.first {
            row(tint: warm, title: u.n, body: "\(u.dueLabel.prefix(1).uppercased() + u.dueLabel.dropFirst()) · \(store.name(u.who))\(urgent.count > 1 ? " · +\(urgent.count - 1) urgent" : "")",
                cta: "View", thumb: AnyView(u.stone(base: 24)), action: { store.go(.task(u.id)) }, clear: { store.dismissed.insert(n.id) })
        } else if let f = finished, let p = store.person(f.who) {
            row(tint: nil, title: "\(p.name) finished \(f.n)", body: f.doneAt ?? "Today", cta: "Thank",
                thumb: AnyView(Avatar(p: p, size: 28)),
                action: { store.thanked.insert(f.id); store.say("Sent \(p.name) a thank-you") }, clear: { store.dismissed.insert(f.id) })
        }
    }

    private func row(tint: Color?, title: String, body: String, cta: String, thumb: AnyView, action: @escaping () -> Void, clear: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            thumb.frame(width: 40, height: 40)
                .background((tint?.opacity(0.22) ?? .white.opacity(0.55)), in: .circle)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.app(16, .semibold)).foregroundStyle(Color.ink).lineLimit(2)
                Text(body).font(.app(14)).foregroundStyle(tint == nil ? Color(hex: 0x22262e, 0.6) : Color(hex: 0x8a5a07)).lineLimit(2)
            }
            Spacer(minLength: 4)
            Button(cta, action: action)
                .font(.app(14, .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(Color.shoalBlue, in: .capsule)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 22).fill(tint.map { $0.opacity(0.16) } ?? .white.opacity(0.5)).background(.ultraThinMaterial, in: .rect(cornerRadius: 22)))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.85)))
        .shadow(color: Color(hex: 0x13315d, 0.12), radius: 12, y: 8)
        .contentShape(.rect)
        .onTapGesture(perform: action)
        .overlay(alignment: .topTrailing) {
            Button { withAnimation(.snappy) { clear() } } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(hex: 0x22262e, 0.65))
                    .frame(width: 22, height: 22)
                    .background(.white, in: .circle)
                    .overlay(Circle().strokeBorder(Color(hex: 0x13315d, 0.08)))
                    .shadow(color: Color(hex: 0x13315d, 0.12), radius: 3, y: 1)
                    .frame(width: 44, height: 44).contentShape(.rect)   // bigger tap area than it looks
            }
            .buttonStyle(Pressable())
            .offset(x: 14, y: -14)
            .accessibilityLabel("Dismiss")
        }
        .contextMenu { Button("Clear", systemImage: "xmark", action: clear) }
    }
}

struct WeekCard: View {
    @Environment(Store.self) private var store
    @State private var all = false
    var body: some View {
        let week = (0..<7).map { addDays($0, to: monday) }
        let counts = week.map { d in store.active.filter { $0.occurs(on: d) }.count }
        let mx = max(1, counts.max() ?? 1)
        let heavyN = counts.max() ?? 0
        let heavy = week[counts.firstIndex(of: heavyN) ?? 0]
        let today = store.active.filter { $0.occurs(on: store.day) }
        VStack(alignment: .leading, spacing: 0) {
            Text("This week").font(.app(14, .semibold)).foregroundStyle(Color.ink).frame(minHeight: 34)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(week.enumerated()), id: \.offset) { i, d in
                    let on = Calendar.current.isDate(d, inSameDayAs: store.day)
                    let isToday = Calendar.current.isDate(d, inSameDayAs: TODAY)
                    let hasUrgent = store.active.contains { $0.urgent && $0.occurs(on: d) }
                    Button { withAnimation(.snappy) { store.day = d; all = false } } label: {
                        VStack(spacing: 4) {
                            VStack(spacing: 6) {
                                if hasUrgent { Stone(state: .urgent, w: .small, base: 18) }
                                RoundedRectangle(cornerRadius: 9)
                                    .fill(on ? Color(hex: 0x418ef3) : counts[i] == heavyN && heavyN > 0 ? Color(hex: 0x418ef3, 0.3) : Color(hex: 0x6e737c, 0.18))
                                    .frame(width: 30, height: max(8, CGFloat(counts[i]) / CGFloat(mx) * 84))
                                    .shadow(color: on ? Color(hex: 0x418ef3, 0.5) : .clear, radius: 7, y: 6)
                            }
                            .frame(height: 104, alignment: .bottom)
                            Text(String(dayKey(d).prefix(1)).uppercased()).font(.app(12, on ? .bold : .semibold))
                                .foregroundStyle(on ? Color.ink : isToday ? Color.shoalBlue : Color.muted).padding(.top, 4)
                            Text("\(Calendar.current.component(.day, from: d))").font(.app(15, on ? .bold : .semibold)).monospacedDigit()
                                .foregroundStyle(on ? Color.ink : isToday ? Color.shoalBlue : Color.ink)
                        }
                        .padding(.bottom, 6)
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                    }
                    .buttonStyle(Pressable())
                    .accessibilityLabel("\(DAY_FULL[dayKey(d)]!) \(Calendar.current.component(.day, from: d)), \(plural(counts[i], "task"))\(hasUrgent ? ", one is urgent" : "")")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.top, 6)
            Text(heavyN > 0 ? "\(DAY_FULL[dayKey(heavy)]!) is the heavy day · \(plural(heavyN, "task"))" : store.tasks.isEmpty ? "Nothing planned yet" : "A light week")
                .font(.app(13.5)).foregroundStyle(Color.muted).padding(.horizontal, 4).padding(.top, 6).padding(.bottom, 8)
            Text("\(Calendar.current.isDate(store.day, inSameDayAs: TODAY) ? "Today" : DAY_FULL[dayKey(store.day)]!), \(store.day.formatted(.dateTime.month(.abbreviated).day()))".uppercased())
                .font(.app(13, .semibold)).tracking(0.78).foregroundStyle(Color.muted).padding(.horizontal, 4).padding(.top, 6)
            if today.isEmpty {
                Text("Nothing on \(DAY_FULL[dayKey(store.day)]!).").font(.meta).foregroundStyle(Color.muted).padding(.vertical, 12)
            } else {
                let shown = all ? today : Array(today.prefix(3))
                ForEach(shown) { t in
                    if t.id != shown.first?.id { RowSep() }
                    TaskLine(t: t)
                }
                if today.count > 3 {
                    Button(all ? "Show less" : "\(today.count - 3) more") { withAnimation(.snappy) { all.toggle() } }
                        .font(.app(13.5, .semibold)).foregroundStyle(Color.shoalBlue).padding(.top, 10)
                }
            }
        }
        .homeTile()
    }

    private var monday: Date { addDays(-((Calendar.current.component(.weekday, from: TODAY) + 5) % 7)) }
}

// Pebble's one suggestion on Home, on pearl.
struct PebbleHomeCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        if store.pebbleOn, let t = store.active.first(where: { $0.who == nil }) {
            let pick = store.pebblePick(t)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    Image("pebble_think_01").resizable().scaledToFit().frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Eyebrow(text: "Pebble noticed", color: .pearlInk)
                        Text("“\(t.n)” still needs someone.").font(.app(15, .semibold)).foregroundStyle(Color.ink)
                        if let pick { Text("\(pick.p.name) has \(pick.why).").font(.meta).foregroundStyle(Color.muted) }
                    }
                }
                HStack(spacing: 8) {
                    PearlChip(label: "Find someone") { store.pebbleHandoff(t.id) }
                    Button("Take it") { store.take(t.id) }.font(.app(14, .semibold)).padding(.horizontal, 10)
                }
            }
            .pearl()
        }
    }
}
