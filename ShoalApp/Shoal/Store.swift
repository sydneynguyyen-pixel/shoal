import SwiftUI
import Observation

enum Route: Hashable {
    case task(String)
    case handoff(String, step: Int?)
    case person(String)
    case newTask
    case care(nurse: Bool)
    case loved
    case kit, stones, stone(Int), month
    case setup(String)
    case careTeam, skill(String)
    case resources, recap, recapSettings, notifications, volunteerCode, thanks, inviteText, myJar, settings, trusted
}

struct ThankAsk: Identifiable { let id: String; let task: String }

enum FirstStage: Int { case splash, signin, verify, intro, welcome, about, people, tasks, calendar, plan, colors, pebble, kit }
enum Glow: String, CaseIterable { case on, dim, off
    var lit: Double { self == .on ? 1 : self == .dim ? 0.45 : 0 }
}

// A real stone from the kit. It charges in a jar or on the base; one that's "out" is running down.
struct KitStone: Identifiable, Hashable {
    let id: Int
    var size: Weight
    var battery: Int
    var task: String?
    var out = false
    var label: String { String(format: "Stone %02d", id) }
}

func demoStones() -> [KitStone] {
    let batt = [82, 64, 91, 18, 77, 55, 100, 12, 69, 88, 73, 95, 60, 47, 84, 70, 93, 66, 79, 90, 58, 86, 75, 97, 81, 68, 92, 74, 87, 63, 99, 71, 85, 78, 94, 67]
    let size = [2, 1, 2, 1, 3, 2, 1, 2, 3, 1, 2, 1, 2, 3, 3, 2, 1, 2, 3, 1, 2, 3, 1, 2, 2, 1, 3, 2, 1, 2, 3, 1, 2, 1, 2, 3]
    var stones = (1...36).map { i in KitStone(id: i, size: Weight(rawValue: size[i - 1])!, battery: batt[i - 1], out: i == 4) }
    // Six stones already paired, like the web demo.
    let tasks = demoTasks()
    for who in ["mom", "mom", "bill", "bill", "bill", "sam"] {
        guard let t = tasks.first(where: { t in t.who == who && !t.done && !stones.contains { $0.task == t.id } }) else { continue }
        let free = stones.filter { $0.task == nil }
        guard let s = free.min(by: { abs($0.size.rawValue - t.w.rawValue) < abs($1.size.rawValue - t.w.rawValue) }) else { continue }
        stones[s.id - 1].task = t.id
    }
    return stones
}

// Everything Pebble changed, with how to undo it.
enum PebbleUndo: Hashable { case task(String), step(String, String), who(String, String?) }
struct PebbleEntry: Identifiable, Hashable {
    let id = UUID()
    var what: String
    var how: String = "You said yes"
    var undo: PebbleUndo?
    var undone = false
}

enum CheckIn: String { case fine, stretched, onBreak }

@MainActor @Observable
final class Store {
    var people: [Person] = DEMO_PEOPLE
    var tasks: [CareTask] = demoTasks()
    var pebbleOn = true
    var ringOn = false
    var checkIn: CheckIn?
    var heldOpen = false
    var thanked: Set<String> = []
    var thankAfter: ThankAsk?        // someone finished a task: offer to thank them
    var thankNotes: [ThankNote] = ThankNote.seed
    var dismissed: Set<String> = []
    var seenNotes: Set<String> = []   // notifications already looked at
    var moveStones: [String: String] = [:]   // task id → whose jar its stone should move to
    var pebbleLog: [PebbleEntry] = []
    var costTasks: [String: String] = [:]   // program id → the task "Make a task" added
    var toast: String?
    var sheetToasts = 0   // sheets showing the toast themselves
    var day: Date = TODAY
    var requests: [Request] = [Request(id: "r1", from: "mom", n: "Call the pharmacy", note: "They'll only talk to the main contact.")]
    var toldFamily = false
    var handPick: String?   // Pebble's pick, made before Hand off opens
    var handReplies = 0     // one-person hand-offs alternate yes and no, so both paths can be shown

    // Dad's care page. Locked for primary caregivers, relocks after 5 minutes.
    var meds: [Med] = demoMeds()
    var doses: [Dose] = demoDoses()
    var careKey: [CareNote] = demoKey()
    var needs: [CareNote] = demoNeeds()
    var likes: [Likes] = demoLikes()
    var careUnlockedAt: Date?
    var pin = "1234"
    var pinSetting = false   // choosing a new PIN on the care page

    // First open: splash, sign in, intro, then three onboarding steps.
    var onboarded = false
    var first: FirstStage = .splash
    var kitBack: FirstStage = .plan   // where Back goes from the kit setup during onboarding
    var phone = ""
    var lovedName = LOVED
    var careStage = "final"
    var conditions: Set<String> = []
    var colors = StoneColors.shoal
    // The Home checklist. nil when onboarding was skipped.
    var setup: Set<String>?
    var setupHidden = false
    var setupTasks: [String] = []
    var sample = true        // showing the sample family, not a new account
    var calendars: Set<String> = []
    var monthSkipped = false

    // The Shoal kit. nil until the family says whether they have one.
    var kit: Bool?
    var stones: [KitStone] = demoStones()
    var glow: Glow = .on
    var night = true
    var nightFrom = 22
    var nightTo = 7
    var kitSetup = false

    // Thank-yous and recaps, the volunteer code, and "See Shoal as someone else" (Extras.swift, Roles.swift).
    var prefs = Prefs()
    var volunteerShared: [VolTask] = demoVolTasks()
    var role: Role?          // nil is your own view
    var visits: [Visit] = demoVisits()
    var careTeam: [TeamMember] = demoTeam()   // nurse, doula, aide, social worker (CareTeam.swift)
    var skills: [Skill] = demoSkills()         // medical how-tos the nurse checks
    var visitQs: [VisitQ] = demoQs()           // the family's questions for the next visit
    var visitNote: VisitNote?                  // Pebble's read of the nurse's last visit note, waiting for a yes
    var trustedPaused = false
    var volJoined = false
    var volName = ""
    var tourStep: Int?

    // One navigation path per tab, so each tab keeps its place.
    var tab = 0
    var paths: [[Route]] = [[], [], [], [], []]
    // The Home kit page is dark night blue, so the status bar and tab bar go dark while it's on top.
    var onDarkPage: Bool { paths[tab].last == .kit }

    func go(_ r: Route) { paths[tab].append(r) }
    func back() { if !paths[tab].isEmpty { paths[tab].removeLast() } }

    func say(_ s: String) {
        withAnimation(.snappy) { toast = s }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.5))
            if toast == s { withAnimation(.snappy) { toast = nil } }
        }
    }

    // The sample family: months of tasks, people, care notes and paired stones. Used until onboarding starts,
    // and again when onboarding is skipped.
    func loadDemo() {
        people = DEMO_PEOPLE; tasks = demoTasks(); checkIn = nil; heldOpen = false
        thanked = []; dismissed = []; seenNotes = []; moveStones = [:]; pebbleLog = []; costTasks = [:]; toldFamily = false; handReplies = 0
        requests = [Request(id: "r1", from: "mom", n: "Call the pharmacy", note: "They'll only talk to the main contact.")]
        meds = demoMeds(); doses = demoDoses(); careKey = demoKey(); needs = demoNeeds(); likes = demoLikes()
        stones = demoStones(); setupTasks = []; sample = true
        resetExtras(); volunteerShared = demoVolTasks()
    }

    // A new account: just you. Everything else comes from onboarding and the Home checklist.
    func loadFresh() {
        people = DEMO_PEOPLE.filter { $0.id == "you" }.map { var p = $0; p.best = ""; p.know = []; p.contact = ""; return p }; tasks = []; checkIn = nil; heldOpen = false
        thanked = []; dismissed = []; seenNotes = []; moveStones = [:]; pebbleLog = []; costTasks = [:]; toldFamily = false; handReplies = 0
        requests = []
        meds = []; doses = []; careKey = []; needs = []; likes = []
        stones = demoStones().map { var s = $0; s.task = nil; return s }; setupTasks = []; sample = false; calendars = []
        resetExtras(); volunteerShared = []
    }

    // Settings switch: jump between a new account and the full sample family without leaving the app.
    func useAccount(sample on: Bool) {
        guard on != sample else { return }
        withAnimation(.smooth(duration: 0.35)) {
            if on {
                LOVED = "Dad"; lovedName = "Dad"; loadDemo(); setup = nil
                if kit == nil { kit = true }
            } else {
                loadFresh(); setup = []; setupHidden = false
            }
            paths = [[], [], [], [], []]
        }
        syncWidgets()
        say(on ? "Showing the full family" : "Showing a new account")
    }

    func reset() {
        LOVED = "Dad"
        loadDemo()
        paths = [[], [], [], [], []]; tab = 0; day = TODAY
        careUnlockedAt = nil; pin = "1234"; pinSetting = false
        onboarded = false; first = .splash; phone = ""; lovedName = "Dad"; careStage = "final"; conditions = []
        colors = .shoal; setup = nil; setupHidden = false; setupTasks = []; calendars = []; monthSkipped = false
        kit = nil; glow = .on; night = true; nightFrom = 22; nightTo = 7; kitSetup = false
        role = nil; tourStep = nil
        syncWidgets()
    }

    // MARK: lookups

    func person(_ id: String?) -> Person? { people.first { $0.id == id } }
    func name(_ id: String?) -> String { person(id)?.name ?? "Unassigned" }
    func task(_ id: String) -> CareTask? { tasks.first { $0.id == id } }
    func idx(_ id: String) -> Int? { tasks.firstIndex { $0.id == id } }
    func mine(_ id: String) -> [CareTask] { tasks.filter { $0.who == id } }
    var active: [CareTask] { tasks.filter { !$0.done } }
    var mainPeople: [Person] { people.filter { $0.tier == .main } }

    func load(_ id: String) -> Int { mine(id).filter { !$0.done }.reduce(0) { $0 + $1.w.hours } }
    func room(_ p: Person) -> Int { p.cap - load(p.id) }

    // Who a task is open to. Small tasks reach the trusted circle; kids only if marked.
    func openTo(_ t: CareTask) -> [Tier] { t.open ?? (t.w == .small ? [.main, .trusted] : [.main]) }
    func canTake(_ p: Person, _ t: CareTask) -> Bool {
        guard openTo(t).contains(p.tier) else { return false }
        let near = !t.remote && ["drive", "there", "cook"].contains(t.cat)
        return !(near && p.remote)
    }

    // MARK: Pebble

    func pebblePick(_ t: CareTask) -> (p: Person, why: String)? {
        guard pebbleOn else { return nil }
        let near = !t.remote && ["drive", "there", "cook"].contains(t.cat)
        let ok = people.filter { $0.id != "you" && !$0.invited && $0.id != t.who && canTake($0, t) && room($0) >= t.w.hours }
        guard let p = ok.max(by: { room($0) < room($1) }) else { return nil }
        return (p, "\(plural(room(p), "hour")) of room this week\(near && !p.remote ? ", and close by" : "")")
    }

    func pebbleNote(_ t: CareTask, step: String? = nil) -> String {
        let due = t.kind == .once ? t.dueLabel : repeatLabel(t.days).replacingOccurrences(of: "Every", with: "every")
        let minutes = ["20 minutes", "an hour or so", "a few hours"][t.w.rawValue - 1]
        if let step { return "Could you take “\(step.lowercased())” for “\(t.n)”? It's \(due). Thank you!" }
        return "Could you take this one? It's \(due) and takes about \(minutes). Thank you!"
    }

    var stretchedSuggestion: (task: CareTask, p: Person)? {
        guard pebbleOn else { return nil }
        for t in mine("you").filter({ !$0.done && !$0.urgent }) {
            if let x = pebblePick(t) { return (t, x.p) }
        }
        return nil
    }

    // Opens Hand off with Pebble's pick already made.
    func pebbleHandoff(_ id: String, step: Int? = nil) {
        if let t = task(id) { handPick = pebblePick(t)?.p.id }
        go(.handoff(id, step: step))
    }

    // MARK: actions

    func toggleDone(_ id: String) {
        guard let i = idx(id) else { return }
        tasks[i].done.toggle()
        tasks[i].doneAt = tasks[i].done ? "Just now" : nil
        say(tasks[i].done ? "Nice. That stone goes dim." : "Back on the list.")
        let t = tasks[i]
        if t.done, let w = t.who, w != "you", !thanked.contains(t.id) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.thankAfter = ThankAsk(id: w, task: t.id) }
        }
    }

    func take(_ id: String) {
        guard let i = idx(id) else { return }
        tasks[i].who = "you"
        say("It's yours now.")
    }

    func toggleStep(_ id: String, _ s: Int) {
        guard let i = idx(id), tasks[i].steps.indices.contains(s) else { return }
        tasks[i].steps[s].done.toggle()
    }

    func addStep(_ id: String, _ name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard let i = idx(id), !n.isEmpty else { return }
        tasks[i].steps.append(Step(n: n, who: tasks[i].who))
    }

    func setNotes(_ id: String, _ text: String) {
        guard let i = idx(id) else { return }
        tasks[i].notes = text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func takeStep(_ id: String, _ s: Int) {
        guard let i = idx(id), tasks[i].steps.indices.contains(s) else { return }
        tasks[i].steps[s].who = "you"
    }

    func names(_ ids: [String]) -> String { andList(ids.map { name($0) }) }

    // A hand-off is a request. The task stays put until they say yes, and everyone sees how it went.
    func sendHandoff(_ id: String, to: [String], note: String, step: Int?, byPebble: Bool, once: Bool = false) {
        guard let i = idx(id) else { return }
        let t = tasks[i]
        if byPebble && !note.isEmpty { pebbleDid("Wrote the note asking for help with “\(t.n)”", how: "You checked it and sent the request") }
        let taker = to.first { person($0)?.tier == .main } ?? to.first
        if let s = step, t.steps.indices.contains(s) {
            tasks[i].steps[s].ask = to
            say("Asked \(names(to)) about “\(t.steps[s].n)”")
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(4))
                guard let j = idx(id), tasks[j].steps.indices.contains(s), tasks[j].steps[s].who == nil else { return }
                tasks[j].steps[s].who = taker
                tasks[j].steps[s].ask = nil
                push("\(name(taker)) took a step", "“\(tasks[j].steps[s].n)” for \(tasks[j].n)", task: id, thanks: true)
            }
            return
        }
        let able = people.filter { $0.id != t.who && canTake($0, t) }
        let many = to.count > 1
        let all = many && able.allSatisfy { to.contains($0.id) }
        tasks[i].handoff = Handoff(to: to, note: note, all: all, once: once)
        let stay = t.who == "you" ? "with you" : "with \(name(t.who))"
        say(many ? "Asked \(all ? "everyone" : names(to)). It stays \(stay) until someone says yes."
                 : "Asked \(name(to.first)). It stays \(stay) until \(name(to.first)) says yes.")
        // The prototype answers for them. One person: yes first, then no.
        // Several people: someone always says yes, and the rest are told it's covered.
        if !many { handReplies += 1 }
        let yes = many || handReplies % 2 == 1
        let who = many ? taker : to.first
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard let j = idx(id), tasks[j].handoff?.pending == true else { return }
            tasks[j].handoff?.status = yes ? .accepted : .declined
            tasks[j].handoff?.when = "Just now"
            tasks[j].handoff?.taker = who
            guard yes else {
                tasks[j].handoff?.why = "Can't this week. I'm traveling until Sunday."
                push("\(name(who)) can't take “\(tasks[j].n)”", "Can't this week. I'm traveling until Sunday.", task: id)
                return
            }
            if once {
                // Covering once: nothing moves, in the app or in the jars.
                tasks[j].cover = who
                push("\(name(who)) is covering “\(tasks[j].n)”", "Just this once. Its stone stays in your jar.", task: id, thanks: true)
            } else {
                tasks[j].who = who
                // A real change of owner: the stone should move jars too.
                if kit == true, let who {
                    moveStones[id] = who
                    push("\(name(who)) took “\(tasks[j].n)”", "Move its stone to \(name(who))'s jar. Pebble pairs it when it lands.", task: id, thanks: true)
                } else {
                    push("\(name(who)) took “\(tasks[j].n)”", many ? "The others were told it's covered." : "It's in \(name(who))'s jar now.", task: id, thanks: true)
                }
            }
        }
    }

    func leaveOpen(_ id: String) {
        guard let i = idx(id) else { return }
        tasks[i].who = nil
        tasks[i].handoff = nil
        say("It glows white for whoever is free")
    }

    func cancelHandoff(_ id: String) {
        guard let i = idx(id) else { return }
        tasks[i].handoff = nil
        say("Request canceled")
    }

    func answer(_ r: Request, yes: Bool) {
        requests.removeAll { $0.id == r.id }
        if yes {
            tasks.append(CareTask(id: "r\(tasks.count)", n: r.n, who: "you", w: .small, cat: "phone", kind: .once, date: addDays(1), notes: r.note))
            say("It's in your jar. \(name(r.from)) will see you took it.")
        } else {
            say("\(name(r.from)) will find someone else.")
        }
    }

    func addTask(_ t: CareTask) {
        tasks.append(t)
        // Like the web: back to your jar if it's yours, otherwise Home, where everyone's jars are.
        back()
        if t.who != "you" { paths[0] = []; tab = 0 }
        say("Saved. Its \(t.w.label.lowercased()) stone is in \(t.who == nil ? "the open pile" : t.who == "you" ? "your jar" : name(t.who) + "'s jar").")
    }

    func move(_ id: String, to who: String) {
        guard let i = idx(id) else { return }
        let from = tasks[i].who
        tasks[i].who = who
        say("Moved from \(name(from)) to \(name(who))")
    }

    // MARK: Pebble log

    func pebbleDid(_ what: String, how: String = "You said yes", undo: PebbleUndo? = nil) {
        pebbleLog.insert(PebbleEntry(what: what, how: how, undo: undo), at: 0)
    }

    func undoPebble(_ e: PebbleEntry) {
        guard let k = pebbleLog.firstIndex(where: { $0.id == e.id }) else { return }
        switch e.undo {
        case .task(let id): tasks.removeAll { $0.id == id }; for j in stones.indices where stones[j].task == id { stones[j].task = nil }
        case .step(let id, let n): if let i = idx(id) { tasks[i].steps.removeAll { $0.n == n } }
        case .who(let id, let who): if let i = idx(id) { tasks[i].who = who }
        case nil: break
        }
        pebbleLog[k].undone = true
        say("Undone")
    }

    // MARK: Setup checklist

    func setupDone(_ id: String) {
        setup?.insert(id)
        paths[tab] = []
        let n = setupCount, total = countedSteps.count
        say(n == total ? "All set up" : "\(n) of \(total) done")
    }
    var countedSteps: [SetupStep] { SETUP_STEPS.filter { !$0.optional || kit == true } }
    var shownSteps: [SetupStep] { SETUP_STEPS.filter { !$0.optional || kit != false } }
    var setupCount: Int { countedSteps.filter { setup?.contains($0.id) == true }.count }

    // MARK: Kit

    func stoneOf(_ taskId: String) -> KitStone? { stones.first { $0.task == taskId } }
    // A task gets a free stone its own size, or the closest size left.
    func freeStone(_ w: Weight) -> KitStone? {
        stones.filter { $0.task == nil }.min { abs($0.size.rawValue - w.rawValue) < abs($1.size.rawValue - w.rawValue) }
    }
    @discardableResult func pair(_ taskId: String) -> KitStone? {
        guard stoneOf(taskId) == nil, let t = task(taskId), let s = freeStone(t.w), let j = stones.firstIndex(of: s) else { return stoneOf(taskId) }
        stones[j].task = taskId
        return stones[j]
    }
    func inJar(_ s: KitStone) -> Bool { guard let t = s.task.flatMap(task), let w = t.who else { return false }; return person(w)?.tier == .main }
    func place(_ s: KitStone) -> String {
        if s.out { return "\(s.task == nil ? "Off the base" : "Out of its jar") · not charging" }
        if inJar(s), let t = s.task.flatMap(task) { return "In \(t.who == "you" ? "your" : name(t.who) + "'s") jar · charging" }
        return "On the base · charging"
    }
    var spares: [KitStone] { stones.filter { !$0.out && !inJar($0) } }

    // MARK: Monthly check-in

    // Patterns are raised once a month, with everyone, never as a nudge to one person.
    var monthNotes: [(st: StoneState, n: String, m: String)] {
        var out: [(StoneState, String, String)] = []
        for p in mainPeople where room(p) < 0 {
            out.append((.urgent, "\(p.name) is carrying more than the room they set", "About \(load(p.id)) hours a week · their rings say about \(p.cap)"))
        }
        let open = active.filter { $0.who == nil }
        if !open.isEmpty { out.append((.open, "\(plural(open.count, "task")) still \(open.count == 1 ? "has" : "have") no one", "They glow \(colors.name(.open)) in the shared jar")) }
        let late = active.filter { $0.kind == .once && daysFromToday($0.date) < 0 }
        out.append(late.isEmpty ? (.progress, "Nothing slipped past its date", "Everyone kept the plan going")
                                : (.urgent, "\(plural(late.count, "task")) ran past \(late.count == 1 ? "its" : "their") date", "Worth a look together"))
        return out
    }

    // One move that evens things out: from whoever is most over their room to whoever has the most.
    var monthMove: (t: CareTask, from: Person, to: Person)? {
        guard let from = mainPeople.filter({ room($0) < 0 }).min(by: { room($0) < room($1) }) else { return nil }
        let tos = mainPeople.filter { $0.id != from.id && room($0) > 0 }.sorted { room($0) > room($1) }
        for t in mine(from.id).filter({ !$0.done && !$0.urgent }).sorted(by: { $0.w.rawValue < $1.w.rawValue }) {
            for p in tos where room(p) >= t.w.hours && canTake(p, t) && (!p.remote || t.remote) { return (t, from, p) }
        }
        return nil
    }
}

struct SetupStep: Identifiable { let id: String; let t: String; let m: String; var needs: String? = nil; var optional = false }
let SETUP_STEPS = [
    SetupStep(id: "tasks", t: "Add what needs doing", m: "About 5 min"),
    SetupStep(id: "calendar", t: "Bring in your calendar", m: "About 1 min · so tasks land on free time"),
    SetupStep(id: "schedule", t: "Put tasks on the calendar", m: "About 3 min", needs: "tasks"),
    SetupStep(id: "split", t: "Choose who does what", m: "About 3 min · then send the plan", needs: "tasks"),
    SetupStep(id: "stones", t: "Connect a Shoal kit", m: "Optional · real jars and glowing stones at home", needs: "tasks", optional: true),
]

// The bell's count: things that need you and that you haven't opened yet.
extension Store {
    var alertIds: [String] {
        var ids = requests.map { "rq\($0.id)" }
        ids += active.filter(\.urgent).prefix(2).filter { $0.who == "you" || $0.who == nil }.map { "u\($0.id)" }
        ids += tasks.filter { $0.handoff?.status == .declined }.map { "h\($0.id)" }
        ids += tasks.filter { $0.done && $0.doneAt != nil && $0.who != "you" && $0.who != nil && !thanked.contains($0.id) }.map { "f\($0.id)" }
        return ids
    }
    var unseenCount: Int { alertIds.filter { !seenNotes.contains($0) }.count }
}

// Pebble's one idea for spreading the load: from the heaviest jar to whoever has the most room.
extension Store {
    // from is "" when no jar is over its limit.
    var evenOut: (task: CareTask, p: Person, from: String)? {
        guard pebbleOn else { return nil }
        let heavy = mainPeople.filter { !$0.invited && load($0.id) > $0.cap }.sorted { load($0.id) - $0.cap > load($1.id) - $1.cap }
        for h in heavy {
            for t in mine(h.id).filter({ !$0.done && !$0.urgent && $0.handoff == nil }) {
                if let x = pebblePick(t) { return (t, x.p, h.id) }
            }
        }
        return stretchedSuggestion.map { ($0.task, $0.p, "") }
    }
}
