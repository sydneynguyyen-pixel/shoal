import SwiftUI

// MARK: - Setup guide, run by Pebble
// Pebble works out which stones go in each jar. You fill one jar at a time (the jar senses each stone),
// then "Pair everything" pairs every stone to its task in one go.

struct KitSetupView: View {
    @Environment(Store.self) private var store
    @State private var step = 0
    @State private var sensed: [String: Int] = [:]   // stones each jar has sensed, by person
    @State private var paired = false
    @State private var pairing = false
    @State private var pairedJars = 0               // jars lit so far while pairing
    @State private var glow = 0.0
    @State private var colors = false
    @State private var plugged = 0                  // bases that have reported in

    // Steps 0–3 are the hardware: do you have a kit, unpack, jars on bases, plug in. `s` is the step after that.
    private let pre = 4
    private var s: Int { step < pre ? -1 : step - pre + (step == pre ? 0 : 1) }

    // Everyone with tasks gets a jar. Their stones: one per open task, biggest first.
    private var jars: [Person] { store.mainPeople.filter { !load($0.id).isEmpty } }
    private func load(_ id: String) -> [CareTask] {
        store.active.filter { $0.who == id }.sorted { $0.w.rawValue > $1.w.rawValue }
    }
    private var total: Int { jars.reduce(0) { $0 + load($1.id).count } }
    private var steps: Int { jars.count + 7 }   // unpack, bases, plug in, plan, one per jar, pair, glow, done
    private var jarIndex: Int? { s >= 2 && s < 2 + jars.count ? s - 2 : nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { if step == 0 { back() } else { withAnimation(.snappy) { step -= 1 } } } label: {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).frame(width: 40, height: 40)
                }
                .accessibilityLabel("Back")
                StepProgress(value: Double(step) / Double(steps)).opacity(step == 0 ? 0 : 1)
                    .accessibilityElement().accessibilityLabel("Step \(step) of \(steps)")
                Button("Skip setup") { close() }.font(.app(15, .semibold)).foregroundStyle(.white.opacity(0.8)).opacity(step == 0 ? 0 : 1).disabled(step == 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Label("Home kit", systemImage: "light.beacon.max").font(.app(13, .semibold)).textCase(.uppercase).tracking(0.8)
                        .foregroundStyle(Color(hex: 0x8ec5ff))
                    page
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 20)
                    .id(step)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            }
            footer.padding(.horizontal, 22).padding(.bottom, 10)
        }
        .background(bg.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $colors) { ColorsSheet() }
        .overlay(alignment: .top) { if let t = store.toast { ToastView(text: t).padding(.top, 4) } }
    }

    private let bg = Color(hex: 0x0c1a30)

    private func next() { withAnimation(.snappy) { step += 1 } }

    // During onboarding the kit is the last stage, so leaving it lands on Home; later it's a cover.
    private func close() {
        if store.onboarded { store.kitSetup = false } else { withAnimation(.smooth(duration: 0.45)) { store.onboarded = true } }
    }
    private func back() { if store.onboarded { store.kitSetup = false } else { store.step(store.kitBack) } }

    private func card<V: View>(_ pad: CGFloat = 16, _ radius: CGFloat = 22, @ViewBuilder _ c: () -> V) -> some View {
        c().padding(pad).background(Color.white.opacity(0.07), in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(.white.opacity(0.08), lineWidth: 1))
    }

    // Stand-in for the base talking to each jar: one jar at a time, about a second each.
    private func pairAll() {
        withAnimation(.snappy) { pairing = true; pairedJars = 0 }
        Task {
            for p in jars {
                try? await Task.sleep(for: .seconds(1.1))
                for t in load(p.id) { store.pair(t.id) }
                withAnimation(.easeOut(duration: 0.5)) { pairedJars += 1 }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.snappy) { paired = true; pairing = false }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private func head(_ title: String, _ sub: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title(32)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            if let sub { Text(sub).font(.app(17)).foregroundStyle(.white.opacity(0.65)).fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func pebbleSays(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image("pebble_think_01").resizable().scaledToFit().frame(width: 52, height: 52)
            Text(text).font(.app(17)).foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(.white.opacity(0.1), in: .rect(cornerRadius: 18))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stage<V: View>(@ViewBuilder _ c: () -> V) -> some View {
        VStack(spacing: 14) { c() }
            .padding(.vertical, 22).padding(.horizontal, 12)
            .frame(maxWidth: .infinity).frame(minHeight: 300)
            .background(RadialGradient(colors: [Color(hex: 0x1d3a66), Color(hex: 0x0e1f3a)], center: .center, startRadius: 10, endRadius: 260), in: .rect(cornerRadius: 26))
    }

    private func pill(_ s: String) -> some View {
        Text(s).font(.app(15, .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 8).background(.white.opacity(0.14), in: .capsule)
    }

    private func counts(_ ts: [CareTask]) -> String {
        Weight.allCases.reversed().compactMap { w in
            let n = ts.filter { $0.w == w }.count
            return n > 0 ? "\(n) \(w.label.lowercased())" : nil
        }.joined(separator: " · ")
    }

    private func jarStones(_ id: String, upTo n: Int? = nil, lit: Bool) -> [JarStone] {
        let ts = load(id)
        return Array(ts.prefix(n ?? ts.count)).map { t in
            lit ? t.jarStone : JarStone(id: t.id, state: .done, w: t.w, dark: t.kind == .repeating)
        }
    }

    private var jarW: CGFloat { min(72, 240 / CGFloat(max(jars.count, 1))) }

    // A jar sitting on its base; the base's light shows it has power.
    private func onBase(_ p: Person, jar: Bool, lit: Bool) -> some View {
        VStack(spacing: 6) {
            VStack(spacing: 0) {
                JarBody(stones: [], width: jarW).opacity(jar ? 1 : 0.15)
                ZStack {
                    Capsule().fill(LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0.08)], startPoint: .top, endPoint: .bottom))
                    Circle().fill(lit ? Color(hex: 0x6fd08c) : .white.opacity(0.25)).frame(width: 5, height: 5)
                        .shadow(color: lit ? Color(hex: 0x6fd08c) : .clear, radius: 4)
                }
                .frame(width: jarW + 10, height: 14)
                .shadow(color: Color(hex: 0x6fb3ff, lit ? 0.5 : 0), radius: 10)
            }
            Text(p.name).font(.app(15, .semibold)).foregroundStyle(.white.opacity(0.9)).lineLimit(1)
        }
    }

    @ViewBuilder private var page: some View {
        if step == 0 {
            head("Do you have a Shoal home kit?", "Jars and stones that glow with each person's tasks.")
            stage {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array([["urgent", "progress", "open"], ["progress", "open", "open", "done"], ["open", "progress"]].enumerated()), id: \.offset) { _, st in
                        SampleJar(states: st, width: 72)
                    }
                }
            }
            Text("You can set it up later from Settings.").font(.app(15)).foregroundStyle(.white.opacity(0.65))
        } else if step == 1 {
            head("Unpack your kit", "One jar and one base for each person.")
            card(16) { VStack(alignment: .leading, spacing: 14) {
                ForEach([("cylinder", "\(jars.count) jars", "For " + ListFormatter.localizedString(byJoining: jars.map { $0.id == "you" ? "you" : $0.name })),
                         ("circle.circle", "\(jars.count) bases", "Each jar sits on its own base"),
                         ("powerplug", "\(jars.count) power cables", "USB-C, one per base"),
                         ("capsule.portrait", "\(store.stones.count) stones", "Small, medium and large")], id: \.1) { r in
                    HStack(spacing: 14) {
                        Image(systemName: r.0).font(.system(size: 20, weight: .medium)).foregroundStyle(Color(hex: 0x8ec5ff)).frame(width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.1).font(.app(17, .semibold)).foregroundStyle(.white)
                            Text(r.2).font(.app(14.5)).foregroundStyle(.white.opacity(0.65))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading) }
            Text("Stick a name label on each jar.").font(.app(15)).foregroundStyle(.white.opacity(0.65))
        } else if step == 2 {
            head("Set each jar on a base", "Put them somewhere you pass every day.")
            stage {
                HStack(alignment: .bottom, spacing: 10) { ForEach(jars) { p in onBase(p, jar: true, lit: false) } }
                pill("Kitchen counter or entryway works well")
            }
        } else if step == 3 {
            let all = plugged >= jars.count
            head(all ? "All bases on" : "Plug in the bases", all ? "Each base lit up green." : "One cable per base. The light turns green.")
            stage {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(jars.enumerated()), id: \.element.id) { i, p in onBase(p, jar: true, lit: i < plugged) }
                }
                if all { pill("✓ \(jars.count) of \(jars.count) connected") } else {
                    HStack(spacing: 8) {
                        ProgressView().tint(.white).controlSize(.small)
                        Text("Looking for bases · \(plugged) of \(jars.count)").font(.app(15, .semibold)).foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8).background(.white.opacity(0.14), in: .capsule)
                }
            }
            .task(id: step) {
                // Stand-in for each base reporting in over Bluetooth once it has power.
                while plugged < jars.count {
                    try? await Task.sleep(for: .seconds(1.0))
                    if Task.isCancelled { return }
                    withAnimation(.easeOut(duration: 0.4)) { plugged += 1 }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
        } else if s == 0 {
            head("Set up your home kit")
            pebbleSays("I planned the stones. One per task, bigger tasks get bigger stones.")
            card(14) { VStack(spacing: 0) {
                ForEach(jars) { p in
                    if p.id != jars.first?.id { Rectangle().fill(.white.opacity(0.1)).frame(height: 1) }
                    HStack(spacing: 12) {
                        Avatar(p: p, size: 46)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(p.name).font(.app(18, .semibold)).foregroundStyle(.white)
                            Text(counts(load(p.id))).font(.app(14.5)).foregroundStyle(.white.opacity(0.65))
                        }
                        Spacer()
                        HStack(spacing: -4) {
                            ForEach(load(p.id).prefix(6)) { t in Stone(state: .open, w: t.w, dark: t.kind == .repeating, base: 22) }
                        }
                    }
                    .padding(.vertical, 12)
                }
            } }
            Text("\(total) stones · your kit has \(store.stones.count)").font(.app(15)).foregroundStyle(.white.opacity(0.65)).frame(maxWidth: .infinity)
        } else if let k = jarIndex {
            let p = jars[k], ts = load(p.id), n = sensed[p.id] ?? 0
            head("Fill \(p.id == "you" ? "your" : "\(p.name)'s") jar", "Jar \(k + 1) of \(jars.count)")
            stage {
                JarBody(stones: jarStones(p.id, upTo: n, lit: false), width: 150)
                    .animation(.spring(duration: 0.4), value: n)
                pill(n >= ts.count ? "✓ All \(ts.count) in" : "Sensed \(n) of \(ts.count)…")
            }
            card(18) { VStack(spacing: 14) {
                ForEach(Weight.allCases.reversed()) { w in
                    let need = ts.filter { $0.w == w }.count
                    if need > 0 {
                        let got = min(need, ts.prefix(n).filter { $0.w == w }.count)
                        HStack(spacing: 12) {
                            Stone(state: .open, w: w, base: 34).frame(width: 50, height: 40)
                            Text("\(need) \(w.label.lowercased())").font(.app(19, .semibold)).foregroundStyle(.white)
                            Spacer()
                            Image(systemName: got >= need ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 26)).foregroundStyle(got >= need ? Color.shoalBlue : .white.opacity(0.3))
                                .contentTransition(.symbolEffect(.replace))
                        }
                    }
                }
            } }
            .task(id: step) {
                // Stand-in for the jar sensing each stone as it drops in.
                while (sensed[p.id] ?? 0) < ts.count {
                    try? await Task.sleep(for: .seconds(0.7))
                    if Task.isCancelled { return }
                    withAnimation(.spring(duration: 0.4)) { sensed[p.id, default: 0] += 1 }
                }
            }
        } else if s == jars.count + 2 {
            head(paired ? "All paired" : pairing ? "Pairing…" : "Pair everything", paired ? "Every stone knows its task." : pairing ? "Keep the jars on the base." : "Pebble matches each stone to its task.")
            stage {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(jars.enumerated()), id: \.element.id) { i, p in
                        VStack(spacing: 6) {
                            JarBody(stones: jarStones(p.id, lit: i < pairedJars), width: jars.count > 4 ? 290 / CGFloat(jars.count) : 72)
                                .opacity(pairing && i == pairedJars ? 0.75 : 1)
                                .phaseAnimator([false, true], trigger: pairing && i == pairedJars) { v, on in v.scaleEffect(on && pairing && i == pairedJars ? 1.04 : 1) }
                                .animation(.easeOut(duration: 0.5), value: pairedJars)
                            Text(p.name).font(.app(15, .semibold)).foregroundStyle(.white.opacity(0.9)).lineLimit(1)
                        }
                    }
                }
                if pairing && !paired {
                    HStack(spacing: 8) {
                        ProgressView().tint(.white).controlSize(.small)
                        Text("Pairing \(pairedJars < jars.count ? (jars[pairedJars].id == "you" ? "your" : jars[pairedJars].name + "'s") : "") stones · \(pairedJars) of \(jars.count) jars")
                            .font(.app(15, .semibold)).foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8).background(.white.opacity(0.14), in: .capsule)
                } else {
                    pill(paired ? "✓ \(total) stones paired" : "\(total) stones ready")
                }
            }
        } else if s == jars.count + 3 {
            head("What the glow means")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach([StoneState.urgent, .progress, .open, .done], id: \.self) { s in
                    card(16, 20) { VStack(alignment: .leading, spacing: 6) {
                        Stone(state: s, base: 44).frame(height: 44)
                        Text(s.short).font(.app(18, .semibold)).foregroundStyle(.white)
                        Text(s.meaning).font(.app(14.5)).foregroundStyle(.white.opacity(0.65))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading) }
                }
            }
            Text("Dark stones are ongoing tasks.").font(.app(15)).foregroundStyle(.white.opacity(0.65))
            Button("Choose your own colors") { colors = true }.font(.app(16, .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50).overlay(Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 1))
        } else {
            head("You're set up")
            stage {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(jars) { p in Jar(who: p.id, width: jars.count > 4 ? 290 / CGFloat(jars.count) : 72) }
                }
                pill("Most days: glance, done")
            }
            pebbleSays("Setup was the heavy part. From here, the jars do the remembering.")
        }
    }

    @ViewBuilder private var footer: some View {
        if step == 0 {
            VStack(spacing: 6) {
                Button("Yes, set it up", action: next).buttonStyle(PrimaryButton())
                Button("No, skip for now") { close() }.font(.app(15, .semibold)).foregroundStyle(.white.opacity(0.75)).frame(height: 40)
            }
        } else if step == 1 {
            Button("Everything's here", action: next).buttonStyle(PrimaryButton())
        } else if step == 2 {
            Button("Jars are on their bases", action: next).buttonStyle(PrimaryButton())
        } else if step == 3 {
            let all = plugged >= jars.count
            Button(all ? "Next" : "Waiting for bases…", action: next).buttonStyle(PrimaryButton(enabled: all)).disabled(!all)
        } else if s == 0 {
            Button("Looks right", action: next).buttonStyle(PrimaryButton())
        } else if let k = jarIndex {
            let p = jars[k], full = (sensed[p.id] ?? 0) >= load(p.id).count
            VStack(spacing: 6) {
                Button(k == jars.count - 1 ? "Done filling" : "Next jar", action: next).buttonStyle(PrimaryButton(enabled: full)).disabled(!full)
                Button("Skip this jar") { sensed[p.id] = load(p.id).count; next() }.font(.app(15, .semibold)).foregroundStyle(.white.opacity(0.75)).frame(height: 36)
            }
        } else if s == jars.count + 2 {
            if paired {
                Button("Next", action: next).buttonStyle(PrimaryButton())
            } else {
                Button(pairing ? "Pairing…" : "Pair everything") { pairAll() }
                    .buttonStyle(PrimaryButton(enabled: !pairing)).disabled(pairing)
            }
        } else if s == jars.count + 3 {
            Button("Next", action: next).buttonStyle(PrimaryButton())
        } else {
            Button("Go to Home") {
                store.setup?.insert("stones")
                store.tab = 0
                close()
            }
            .buttonStyle(PrimaryButton())
        }
    }
}

// MARK: - Home kit

// Readings sit flat on the background (nothing to tap). Tiles are things you change. Rarely used things are rows at the bottom.
// The kit is a device screen, so it is dark night blue, like the room the jars sit in.
struct KitView: View {
    @Environment(Store.self) private var store
    @State private var colors = false
    @State private var pairing = false
    @State private var nightSheet = false

    private let bg = Color(hex: 0x0c1a30)
    private let card = Color.white.opacity(0.07)

    var body: some View {
        @Bindable var store = store
        let out = store.stones.filter(\.out)
        let total = store.stones.count
        let charging = total - out.count
        let avg = Int((Double(store.stones.reduce(0) { $0 + $1.battery }) / Double(max(total, 1))).rounded())
        let paired = store.stones.filter { $0.task != nil }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Home kit").font(.title(32)).foregroundStyle(.white)
                HStack(spacing: 6) { Circle().fill(Color(hex: 0x6fd08c)).frame(width: 8, height: 8); Text("Base connected") }
                    .font(.app(13.5, .medium)).foregroundStyle(.white.opacity(0.75))

                ForEach(out) { s in
                    Button { store.go(.stone(s.id)) } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                KitRing(f: Double(s.battery) / 100, size: 34, line: 3, tint: Color(hex: 0xf6d27c))
                                Text("!").font(.app(14, .bold)).foregroundStyle(Color(hex: 0xf6d27c))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(s.label) is \(s.task == nil ? "off the base" : "out of its jar")").font(.app(15, .semibold)).foregroundStyle(.white)
                                Text("\(s.battery)% · not charging").font(.meta).foregroundStyle(.white.opacity(0.65))
                            }
                            Spacer()
                            Text("Find").font(.app(13.5, .semibold)).foregroundStyle(bg)
                                .padding(.horizontal, 14).frame(height: 30).background(.white, in: .capsule)
                        }
                        .padding(14).background(card, in: .rect(cornerRadius: 20))
                    }
                    .buttonStyle(Pressable())
                }

                VStack(spacing: 16) {
                    HStack {
                        Text("Glow").font(.app(13, .semibold)).foregroundStyle(.white.opacity(0.7))
                        Spacer()
                        Picker("Glow", selection: Binding(get: { store.glow }, set: { g in
                            withAnimation(.easeInOut(duration: 0.5)) { store.glow = g }
                            store.say(g == .on ? "Stones glow" : g == .dim ? "Stones dimmed" : "Glow off. Colors still show in the app.")
                        })) {
                            Text("On").tag(Glow.on); Text("Dim").tag(Glow.dim); Text("Off").tag(Glow.off)
                        }
                        .pickerStyle(.segmented).frame(width: 180)
                    }
                    FamilyShelf(width: 70, lit: store.glow.lit, dark: true)
                }
                .padding(16)
                .background(RadialGradient(colors: [Color(hex: 0x1d3a66), Color(hex: 0x10223f)], center: .bottom, startRadius: 10, endRadius: 300), in: .rect(cornerRadius: 26))
                .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.08)))

                HStack {
                    reading(Double(charging) / Double(total), "\(charging)", "/\(total)", "charging")
                    reading(Double(avg) / 100, "\(avg)", "%", "avg battery", low: avg < 30)
                    reading(Double(store.spares.count) / Double(total), "\(store.spares.count)", "", "spares ready")
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Night hours").font(.app(13, .semibold)).foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Toggle("Night hours", isOn: $store.night.animation(.snappy)).labelsHidden().scaleEffect(0.8).frame(width: 44)
                        }
                        if store.night {
                            HStack(alignment: .firstTextBaseline, spacing: 3) {
                                Text(hourText(store.nightFrom).0).font(.app(28, .semibold)).foregroundStyle(.white)
                                Text(hourText(store.nightFrom).1).font(.app(13, .semibold)).foregroundStyle(.white.opacity(0.7))
                            }
                            Text("until \(hourText(store.nightTo).0) \(hourText(store.nightTo).1)").font(.meta).foregroundStyle(.white.opacity(0.65))
                            Button { nightSheet = true } label: { HStack(spacing: 4) { Text("Change"); Image(systemName: "chevron.right") } }
                                .font(.app(13, .semibold)).foregroundStyle(Color(hex: 0x8cc4f6))
                        } else {
                            Text("Off").font(.app(28, .semibold)).foregroundStyle(.white)
                            Text("Stones glow all night").font(.meta).foregroundStyle(.white.opacity(0.65))
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
                    .padding(14).background(card, in: .rect(cornerRadius: 22))

                    Button { colors = true } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack { Text("Stone colors").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.7)); Spacer(); Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.5)) }
                            HStack(spacing: 6) { ForEach(COLOR_STATES, id: \.self) { s in Stone(state: s, w: .small, base: 28) } }.frame(height: 30)
                            Text(store.colors.summary).font(.app(12.5)).foregroundStyle(.white.opacity(0.65)).multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
                        .padding(14).background(card, in: .rect(cornerRadius: 22))
                    }
                    .buttonStyle(Pressable())
                }

                VStack(spacing: 0) {
                    row("All stones", "\(paired) paired · \(total - paired) spare") { store.go(.stones) }
                    Divider().overlay(.white.opacity(0.1))
                    row("Pair a stone", nil) { pairing = true }
                    Divider().overlay(.white.opacity(0.1))
                    row("Setup guide", nil) { store.kitSetup = true }
                }
                .padding(.horizontal, 14).background(card, in: .rect(cornerRadius: 22))

                Button("Stop using the kit") {
                    store.kit = false
                    store.paths[store.tab] = []
                    store.tab = 0
                    store.say("Kit off. Your stones and jars stay in the app.")
                }
                .font(.app(15, .semibold)).foregroundStyle(.white.opacity(0.7)).frame(maxWidth: .infinity).padding(.top, 6)
            }
            .padding(.horizontal, 20).padding(.bottom, 30)
        }
        .background(bg.ignoresSafeArea())
        .toolbarBackground(bg, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $colors) { ColorsSheet() }
        .sheet(isPresented: $pairing) { PairSheet().presentationDetents([.medium, .large]) }
        .sheet(isPresented: $nightSheet) { NightSheet().presentationDetents([.height(360)]).presentationBackground { AppBackground() } }
    }

    private func reading(_ f: Double, _ val: String, _ unit: String, _ lab: String, low: Bool = false) -> some View {
        VStack(spacing: 6) {
            ZStack {
                KitRing(f: f, size: 72, line: 5, tint: low ? Color(hex: 0xf6d27c) : Color(hex: 0x8cc4f6))
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(val).font(.app(20, .semibold))
                    Text(unit).font(.app(11, .semibold)).foregroundStyle(.white.opacity(0.6))
                }
                .foregroundStyle(.white)
            }
            Text(lab).font(.app(12)).foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
    }

    private func row(_ t: String, _ m: String?, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.app(15.5, .semibold)).foregroundStyle(.white)
                    if let m { Text(m).font(.meta).foregroundStyle(.white.opacity(0.6)) }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.4))
            }
            .padding(.vertical, 14)
        }
        .buttonStyle(Pressable())
    }
}

func hourText(_ h: Int) -> (String, String) {
    let hh = h % 12 == 0 ? 12 : h % 12
    return ("\(hh)", h < 12 ? "AM" : "PM")
}

// A thin progress ring. It fills in from empty when it first draws.
struct KitRing: View {
    var f: Double
    var size: CGFloat
    var line: CGFloat
    var tint: Color
    @State private var shown = false
    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.18), lineWidth: line)
            Circle().trim(from: 0, to: shown ? max(0, min(1, f)) : 0)
                .stroke(tint, style: .init(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { shown = true } }
    }
}

struct NightSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Night hours").font(.title(26)).foregroundStyle(Color.navy)
            Text("Stones stop glowing overnight, then come back on.").font(.body15).foregroundStyle(Color.muted)
            Text("Turn off at").font(.app(14, .semibold)).foregroundStyle(Color.sectionInk)
            HStack(spacing: 8) { ForEach([21, 22, 23], id: \.self) { h in chip(h, on: store.nightFrom == h) { store.nightFrom = h } } }
            Text("Back on at").font(.app(14, .semibold)).foregroundStyle(Color.sectionInk)
            HStack(spacing: 8) { ForEach([6, 7, 8], id: \.self) { h in chip(h, on: store.nightTo == h) { store.nightTo = h } } }
            Button("Done") { dismiss() }.buttonStyle(PrimaryButton()).padding(.top, 6)
        }
        .padding(24)
    }

    private func chip(_ h: Int, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Text("\(hourText(h).0) \(hourText(h).1)").font(.app(14, .semibold)).foregroundStyle(on ? .white : Color.ink)
                .padding(.horizontal, 14).frame(height: 36)
                .background(on ? Color.navy : .white.opacity(0.85), in: .capsule)
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// Pairs a spare stone to any task that doesn't have one.
struct PairSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var only: Int? = nil   // a specific stone, from its page
    var body: some View {
        let list = store.active.filter { store.stoneOf($0.id) == nil }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pair a stone").font(.title(26)).foregroundStyle(Color.navy)
                    Text("Pick a task. Then hold the stone to your phone.").font(.body15).foregroundStyle(Color.muted)
                    if list.isEmpty { Text("Every task has a stone.").font(.body15).foregroundStyle(Color.muted).padding(.top, 10) }
                    VStack(spacing: 0) {
                        ForEach(list.prefix(8)) { t in
                            if t.id != list.first?.id { RowSep() }
                            Button { pair(t) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.n).font(.app(15, .semibold)).foregroundStyle(Color.ink).multilineTextAlignment(.leading)
                                    Text("\(store.name(t.who)) · \(t.w.label.lowercased()) stone").font(.meta).foregroundStyle(Color.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 11).contentShape(.rect)
                            }
                            .buttonStyle(Pressable())
                        }
                    }
                    .glassCard(padding: 12)
                }
                .padding(20)
            }
            .background(AppBackground())
            .safeAreaInset(edge: .bottom) {
                Button("Cancel") { dismiss() }.buttonStyle(PrimaryButton())
                    .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 6)
            }
        }
    }

    private func pair(_ t: CareTask) {
        if let id = only, let j = store.stones.firstIndex(where: { $0.id == id }) {
            store.stones[j].task = t.id
            store.say("\(store.stones[j].label) paired to “\(t.n)”")
        } else if let s = store.pair(t.id) {
            store.say("\(s.label) paired · \(s.size.label.lowercased())")
        } else {
            store.say("All \(store.stones.count) stones are in use")
        }
        dismiss()
    }
}

// MARK: - All stones

struct StonesView: View {
    @Environment(Store.self) private var store
    @State private var filter = "all"
    @State private var pairing = false

    var body: some View {
        let paired = store.stones.filter { $0.task != nil }.count
        let keep: (KitStone) -> Bool = { s in filter == "unpaired" ? s.task == nil : filter == "out" ? s.out : true }
        var groups: [(String, [KitStone])] = []
        let out = store.stones.filter { $0.out && keep($0) }
        if !out.isEmpty { groups.append(("Not charging", out)) }
        for p in store.mainPeople {
            let l = store.stones.filter { !$0.out && store.inJar($0) && store.task($0.task!)?.who == p.id && keep($0) }
            if !l.isEmpty { groups.append((p.id == "you" ? "In your jar" : "In \(p.name)'s jar", l)) }
        }
        let base = store.stones.filter { !$0.out && !store.inJar($0) && keep($0) }
        if !base.isEmpty { groups.append(("On the base", base)) }

        return Page {
            Text("Stones").font(.title()).foregroundStyle(Color.navy)
            Text("\(store.stones.count) stones · \(paired) paired").font(.body15).foregroundStyle(Color.muted)
            HStack(spacing: 8) {
                chip("All", "all")
                chip("Unpaired \(store.stones.count - paired)", "unpaired")
                chip("Not charging \(store.stones.filter(\.out).count)", "out")
            }
            if groups.isEmpty { Text("No stones here.").font(.body15).foregroundStyle(Color.muted).padding(.top, 10) }
            ForEach(groups, id: \.0) { g in
                SectionH(text: g.0)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(g.1) { s in card(s) }
                }
            }
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Pair a stone") { pairing = true } } }
        .sheet(isPresented: $pairing) { PairSheet().presentationDetents([.medium, .large]) }
    }

    private func chip(_ l: String, _ id: String) -> some View {
        Button { withAnimation(.snappy) { filter = id } } label: {
            Text(l).font(.app(13.5, .semibold)).foregroundStyle(filter == id ? .white : Color.ink)
                .padding(.horizontal, 12).frame(height: 32).background(filter == id ? Color.shoalBlue : .white.opacity(0.85), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(filter == id ? .isSelected : [])
    }

    private func card(_ s: KitStone) -> some View {
        let t = s.task.flatMap(store.task)
        return Button { store.go(.stone(s.id)) } label: {
            VStack(spacing: 5) {
                Group {
                    if let t { Stone(state: t.state, w: s.size, dark: t.kind == .repeating, base: 30) } else { Stone(state: .open, w: s.size, base: 30).opacity(0.45) }
                }
                .frame(height: 34)
                HStack(spacing: 3) {
                    Text(String(format: "%02d", s.id)).font(.app(14, .semibold)).foregroundStyle(Color.ink)
                    Text(s.size.label.prefix(1)).font(.app(10.5, .bold)).foregroundStyle(Color.muted)
                        .padding(.horizontal, 4).background(Color(hex: 0xeef1f5), in: .rect(cornerRadius: 4))
                }
                Text(t?.n ?? "Not paired").font(.app(11)).foregroundStyle(Color.muted).lineLimit(1)
                Text(s.out ? "\(s.battery)%" : "⚡ \(s.battery)%").font(.app(11, .semibold)).foregroundStyle(s.out ? Color.alert : Color.shoalBlue)
            }
            .frame(maxWidth: .infinity).glassCard(radius: 18, padding: 10)
        }
        .buttonStyle(Pressable())
        .accessibilityLabel("\(s.label), \(t?.n ?? "not paired"), \(s.battery) percent")
    }
}

// MARK: - One stone

struct StoneDetailView: View {
    @Environment(Store.self) private var store
    var id: Int
    @State private var blink = false
    @State private var pairing = false

    var body: some View {
        if let s = store.stones.first(where: { $0.id == id }) {
            let t = s.task.flatMap(store.task)
            let st = t?.state ?? .open
            Page {
                VStack(spacing: 12) {
                    Group {
                        if let t { Stone(state: st, w: s.size, dark: t.kind == .repeating, base: 110) } else { Stone(state: .open, w: s.size, base: 110).opacity(0.45) }
                    }
                    .opacity(blink ? 0.2 : 1)
                    .frame(height: 200).frame(maxWidth: .infinity)
                    .background(RadialGradient(colors: [Color(hex: 0x1d3a66), Color(hex: 0x0e1f3a)], center: .center, startRadius: 10, endRadius: 220), in: .rect(cornerRadius: 26))
                    Text(s.label).font(.title()).foregroundStyle(Color.navy)
                    Text("\(store.place(s)) · last seen 2 min ago").font(.meta).foregroundStyle(Color.muted)
                    HStack(spacing: 8) {
                        badge(t == nil ? "Spare" : st == .done ? "Resting" : "Glowing · \(st.short.lowercased())", amber: st == .urgent && t != nil)
                        badge(s.out ? "▮ \(s.battery)% · about \(plural(max(1, Int((Double(s.battery) / 25).rounded())), "day")) left" : "⚡ \(s.battery)% · charging", amber: s.out)
                    }
                }
                .frame(maxWidth: .infinity)
                if s.out {
                    HStack(spacing: 10) {
                        Stone(state: .done, w: .small, base: 18)
                        Text("Put it back in a jar to charge.").font(.app(13.5)).foregroundStyle(Color.ink)
                    }
                    .glassCard(padding: 12)
                }
                Button("Make it blink to find it") { blinkIt(s) }.buttonStyle(GhostButton())
                SectionH(text: "Paired to")
                if let t {
                    TaskLine(t: t).glassCard(padding: 12)
                } else {
                    Button { pairing = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus").font(.system(size: 15, weight: .bold)).foregroundStyle(Color.shoalBlue).frame(width: 36, height: 36).background(Color.blueTint, in: .rect(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Pair it to a task").font(.app(15, .semibold)).foregroundStyle(Color.ink)
                                Text("It glows as soon as it's paired").font(.meta).foregroundStyle(Color.muted)
                            }
                            Spacer(); Chevron()
                        }
                        .glassCard(padding: 12)
                    }
                    .buttonStyle(Pressable())
                }
                SectionH(text: "About")
                VStack(spacing: 10) {
                    about("Model", "Shoal Stone")
                    about("Size", "\(s.size.label) · for \(s.size.label.lowercased()) tasks")
                    about("Generation", "Gen 1 · 2026")
                    about("Colorway", (t.map { $0.kind == .once } ?? (s.id % 3 != 0)) ? "Light · for one-time tasks" : "Dark · for ongoing tasks")
                }
                .glassCard()
                if t != nil {
                    Button("Unpair this stone", role: .destructive) {
                        if let j = store.stones.firstIndex(where: { $0.id == id }) { store.stones[j].task = nil; store.back(); store.say("Stone unpaired. Keep it on the base as a spare.") }
                    }
                    .font(.app(15, .semibold)).frame(maxWidth: .infinity).padding(.top, 6)
                }
            }
            .sheet(isPresented: $pairing) { PairSheet(only: id).presentationDetents([.medium, .large]) }
        }
    }

    private func badge(_ s: String, amber: Bool) -> some View {
        Text(s).font(.app(12.5, .semibold)).foregroundStyle(amber ? Color(hex: 0x8a5d0c) : Color.ink)
            .padding(.horizontal, 10).padding(.vertical, 5).background(amber ? Color(hex: 0xf6d27c, 0.3) : .white.opacity(0.85), in: .capsule)
    }

    private func about(_ k: String, _ v: String) -> some View {
        HStack { Text(k).foregroundStyle(Color.muted); Spacer(); Text(v).fontWeight(.semibold).foregroundStyle(Color.ink) }.font(.app(14))
    }

    private func blinkIt(_ s: KitStone) {
        store.say("\(s.label) is blinking")
        Task {
            for _ in 0..<6 {
                withAnimation(.easeInOut(duration: 0.3)) { blink.toggle() }
                try? await Task.sleep(for: .seconds(0.45))
            }
            blink = false
        }
    }
}
