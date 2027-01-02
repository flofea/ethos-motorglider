import AppKit
import SwiftUI

@MainActor
final class Model: ObservableObject {
    @Published var repos: [Repo] { didSet { save() } }
    @Published var radio: RadioState = .none
    @Published var installed: [String: Installed] = [:]
    @Published var newest: [String: Package] = [:]
    @Published var problems: [String: String] = [:]
    @Published var loading = false
    @Published var busy = false
    @Published var message = ""
    @Published var failed = false
    @Published var oldFolder = false
    @Published var editing = false
    @Published var lang = UserDefaults.standard.string(forKey: "lang") ?? "de" {
        didSet { UserDefaults.standard.set(lang, forKey: "lang"); Task { await loadNewest() } }
    }
    private var scanning = false
    private var run = 0
    private var loaded = Date.distantPast

    init() {
        let data = UserDefaults.standard.data(forKey: "repos")
        repos = data.flatMap { try? JSONDecoder().decode([Repo].self, from: $0) } ?? Repo.defaults
    }

    private func save() {
        if let data = try? JSONEncoder().encode(repos) { UserDefaults.standard.set(data, forKey: "repos") }
    }

    var found: Radio? { if case .found(let r) = radio { return r } else { return nil } }
    var stale: Bool { Date().timeIntervalSince(loaded) > 600 || !problems.isEmpty }

    func outdated(_ r: Repo) -> Bool {
        guard let new = newest[r.id] else { return false }
        guard let old = installed[r.id] else { return true }
        return old.version != new.version.text || (new.lang != nil && old.lang != nil && old.lang != new.lang)
    }
    var pending: [Repo] { repos.filter(outdated) }

    func scan() async {
        if scanning || busy { return }
        scanning = true
        defer { scanning = false }
        let list = repos
        let (state, versions, old) = await Task.detached { () -> (RadioState, [String: Installed], Bool) in
            let state = Core.findRadio()
            guard case .found(let r) = state else { return (state, [:], false) }
            var versions: [String: Installed] = [:]
            for repo in list { versions[repo.id] = Core.installed(repo, on: r) }
            return (state, versions, Core.isDirectory(r.scripts.appendingPathComponent("schalter")))
        }.value
        if busy || list != repos { return }
        if state != radio { radio = state; if !failed { message = "" } }
        if versions != installed { installed = versions }
        if old != oldFolder { oldFolder = old }
    }

    /// Jedes Repo für sich: ein kaputtes hält die anderen nicht auf.
    func loadNewest() async {
        run += 1
        let mine = run, lang = lang, list = repos
        loading = true
        var found: [String: Package] = [:], bad: [String: String] = [:]
        await withTaskGroup(of: (String, Result<Package, Error>).self) { group in
            for repo in list {
                group.addTask {
                    do { return (repo.id, .success(try await Core.newest(repo.slug, lang: lang))) } catch { return (repo.id, .failure(error)) }
                }
            }
            for await (id, result) in group {
                switch result {
                case .success(let package): found[id] = package
                case .failure(let error): bad[id] = error.localizedDescription
                }
            }
        }
        if mine != run { return }
        newest = found; problems = bad; loading = false; loaded = Date()
    }

    func update(_ list: [Repo]) async {
        guard let radio = found, !busy else { return }
        let jobs = list.compactMap { r in newest[r.id].map { Core.Job(repo: r, package: $0) } }
        if jobs.isEmpty { return }
        busy = true; failed = false; message = ""
        do {
            let result = try await Task.detached {
                try await Core.update(jobs, radio: radio) { text in Task { @MainActor in if self.busy { self.message = text } } }
            }.value
            for done in result { if let i = repos.firstIndex(where: { $0.id == done.repo.id }), repos[i] != done.repo { repos[i] = done.repo } }
            let count = result.filter { $0.outcome == .installed }.count
            let what = result.count == 1 ? result[0].repo.title : "Alles"
            message = count == 0 ? "\(what) war schon aktuell." : "Fertig. Jetzt auswerfen und den Sender neu starten."
        } catch { show(error) }
        busy = false
        await scan()
    }

    /// Gibt einen Fehlertext zurück oder nil, wenn das Repo jetzt in der Liste steht.
    func add(_ input: String) async -> String? {
        guard let slug = Repo.slug(from: input) else { return "Bitte als besitzer/name oder als GitHub-Link eingeben." }
        if repos.contains(where: { $0.id == slug.lowercased() }) { return "\(slug) steht schon in der Liste." }
        do {
            let (repo, package) = try await Core.inspect(slug, lang: lang)
            if let other = repos.first(where: { $0.folder.lowercased() == repo.folder.lowercased() }) {
                return "\(slug) nutzt denselben Ordner wie \(other.title) (\(repo.folder)). Entferne erst \(other.slug)."
            }
            if repos.contains(where: { $0.id == repo.id }) { return nil }
            repos.append(repo)
            newest[repo.id] = package
            await scan()
            return nil
        } catch { return error.localizedDescription }
    }

    func remove(_ repo: Repo) {
        repos.removeAll { $0.id == repo.id }
        newest[repo.id] = nil; problems[repo.id] = nil; installed[repo.id] = nil
    }

    func reset() {
        repos = Repo.defaults
        Task { await loadNewest(); await scan() }
    }

    /// Nur für den automatischen Test: erst ein Widget, dann alle, aus dem echten Fenster heraus.
    func selfTest() async {
        guard let path = Core.env["XW_SELFTEST"] else { return }
        while found == nil || newest.count < repos.count || pending.isEmpty { try? await Task.sleep(nanoseconds: 200_000_000) }
        await update([repos[1]])
        let single = "\(failed ? "FEHLER" : "OK") einzeln=\(repos[1].folder) offen=\(pending.map(\.folder).joined(separator: ","))"
        try? single.write(toFile: path + ".1", atomically: true, encoding: .utf8)
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        await update(pending)
        try? "\(single)\n\(failed ? "FEHLER" : "OK") alle offen=\(pending.count) \(message)".write(toFile: path, atomically: true, encoding: .utf8)
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        editing = true
    }

    func eject() {
        guard let radio = found else { return }
        do {
            for volume in radio.volumes where FileManager.default.fileExists(atPath: volume.path) {
                try NSWorkspace.shared.unmountAndEjectDevice(at: volume)
            }
            failed = false; self.radio = .none; installed = [:]; oldFolder = false
            message = "Ausgeworfen. Du kannst das Kabel abziehen."
        } catch { show(error) }
    }

    func showBackups() {
        try? FileManager.default.createDirectory(at: Core.backupRoot, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Core.backupRoot)
    }

    private func show(_ error: Error) { failed = true; message = error.localizedDescription }
}

struct Row: View {
    @ObservedObject var model: Model
    let repo: Repo
    var body: some View {
        let old = model.installed[repo.id], new = model.newest[repo.id], problem = model.problems[repo.id]
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(repo.title).font(.headline)
                Text(problem ?? (model.found == nil ? "Neueste Version" : "Auf dem Sender: \(old?.version ?? "nicht installiert")"))
                    .font(.callout).foregroundStyle(problem == nil ? Color.secondary : Color.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if let new {
                if model.found != nil && !model.outdated(repo) {
                    Label("Aktuell", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Text(new.version.text).monospacedDigit().lineLimit(1)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.18), in: Capsule())
                    if model.found != nil {
                        Button(old == nil ? "Installieren" : "Aktualisieren") { Task { await model.update([repo]) } }
                            .disabled(model.busy)
                    }
                }
            } else if problem == nil { ProgressView().controlSize(.small) }
        }
        .padding(.vertical, 10)
    }
}

struct RepoEditor: View {
    @ObservedObject var model: Model
    @State var input = ""
    @State var checking = false
    @State var problem = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Repos").font(.title3.weight(.semibold))
            Text("Die App holt aus jedem Repo das neueste Release. Entfernen löscht nur den Eintrag hier, auf dem Sender bleibt das Widget.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Rows(count: model.repos.count) {
                ForEach(model.repos) { repo in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(repo.title).font(.headline)
                            Text(repo.slug).font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Entfernen") { model.remove(repo) }
                    }
                    .padding(.vertical, 8)
                    if repo.id != model.repos.last?.id { Divider() }
                }
            }
            HStack {
                TextField("besitzer/name oder GitHub-Link", text: $input).textFieldStyle(.roundedBorder).onSubmit(add)
                if checking { ProgressView().controlSize(.small) }
                Button("Hinzufügen", action: add).disabled(checking || input.isEmpty)
            }
            if !problem.isEmpty { Text(problem).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Button("Vorbelegung wiederherstellen") { problem = ""; model.reset() }.disabled(model.repos == Repo.defaults || checking)
                Spacer()
                Button("Fertig") { model.editing = false }.keyboardShortcut(.cancelAction).controlSize(.large)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func add() {
        if checking || input.isEmpty { return }
        checking = true; problem = ""
        Task {
            if let text = await model.add(input) { problem = text } else { input = "" }
            checking = false
        }
    }
}

/// Grau hinterlegte Liste, ab sieben Zeilen zum Scrollen.
struct Rows<Content: View>: View {
    let count: Int
    @ViewBuilder let content: Content
    var body: some View {
        Group {
            if count == 0 { Text("Keine Repos eingetragen.").foregroundStyle(.secondary).padding(.vertical, 14).frame(maxWidth: .infinity) }
            else if count > 6 { ScrollView { VStack(spacing: 0) { content }.padding(.horizontal, 14) }.frame(height: 340) }
            else { VStack(spacing: 0) { content }.padding(.horizontal, 14) }
        }
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct ContentView: View {
    @ObservedObject var model: Model

    private var radioText: (String, String) {
        switch model.radio {
        case .none: return ("Kein Sender gefunden", "Per USB anschließen und am Sender den Speichermodus wählen.")
        case .several: return ("Mehrere Sender gefunden", "Bitte nur einen anschließen.")
        case .found(let r): return ("Sender verbunden", r.name)
        }
    }
    private var allCurrent: Bool {
        model.found != nil && !model.repos.isEmpty && model.pending.isEmpty && model.newest.count == model.repos.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: model.found == nil ? "cable.connector.slash" : "cable.connector")
                    .font(.title2).frame(width: 30)
                    .foregroundStyle(model.found == nil ? Color.secondary : Color.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(radioText.0).font(.title3.weight(.semibold))
                    Text(radioText.1).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if model.found != nil { Button("Auswerfen") { model.eject() }.disabled(model.busy) }
            }
            Rows(count: model.repos.count) {
                ForEach(model.repos) { repo in
                    Row(model: model, repo: repo)
                    if repo.id != model.repos.last?.id { Divider() }
                }
            }
            if model.oldFolder {
                Text("Der alte Ordner scripts/schalter (Vorgänger von XSwitchMap) liegt noch auf dem Sender und kann weg.")
                    .font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: 8) {
                if model.busy { ProgressView().controlSize(.small) }
                Text(model.message.isEmpty ? " " : model.message)
                    .font(.callout).foregroundStyle(model.failed ? Color.red : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Picker("Sprache", selection: $model.lang) {
                    Text("Deutsch").tag("de")
                    Text("English").tag("en")
                }
                .fixedSize().disabled(model.busy)
                Button("Repos …") { model.editing = true }.disabled(model.busy)
                Spacer()
                Text(Core.appVersion).font(.caption).foregroundStyle(.tertiary)
                Button(allCurrent ? "Alles aktuell" : "Alle aktualisieren") { Task { await model.update(model.pending) } }
                    .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
                    .disabled(model.busy || model.found == nil || model.pending.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 500)
        .sheet(isPresented: $model.editing) { RepoEditor(model: model) }
    }
}

struct UpdaterApp: App {
    @StateObject private var model = Model()
    var body: some Scene {
        Window("X-Widgets Updater", id: "main") {
            ContentView(model: model)
                .task { await model.loadNewest() }
                .task { while !Task.isCancelled { await model.scan(); try? await Task.sleep(nanoseconds: 2_000_000_000) } }
                .task { await model.selfTest() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    if model.stale && !model.loading && !model.busy { Task { await model.loadNewest() } }
                }
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("Über X-Widgets Updater") {
                    NSApplication.shared.orderFrontStandardAboutPanel(options: [.applicationVersion: Core.appVersion, .version: ""])
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Repos …") { model.editing = true }.keyboardShortcut(",").disabled(model.busy)
            }
            CommandGroup(replacing: .newItem) {
                Button("Neu prüfen") { Task { await model.loadNewest(); await model.scan() } }.keyboardShortcut("r").disabled(model.busy)
                Button("Sicherungen im Finder zeigen") { model.showBackups() }
            }
        }
    }
}

/// Ohne Fenster, für den automatischen Test:
/// --check | --install de [besitzer/name] | --add eingabe | --snapshot bild.png [repos]
@main
enum Main {
    // Nicht async: Liefe das Fenster innerhalb eines async-Aufrufs, kämen Tasks auf dem MainActor nie dran.
    @MainActor static func main() {
        setvbuf(stdout, nil, _IONBF, 0)
        let args = Array(CommandLine.arguments.dropFirst())
        switch args.first {
        case "--check": selfCheck(); exit(0)
        case "--install" where args.count >= 2:
            Task.detached { await install(args[1], args.count > 2 ? args[2] : nil) }
            dispatchMain()
        case "--add" where args.count == 2:
            Task { @MainActor in
                let model = Model(), before = model.repos
                let problem = await model.add(args[1])
                print(problem.map { "ABGELEHNT: \($0)" } ?? "DRIN: \(model.repos.last!)")
                model.repos = before
                exit(0)
            }
            dispatchMain()
        case "--snapshot" where args.count >= 2:
            Task { await snapshot(args[1], editor: args.count > 2); exit(0) }
            NSApplication.shared.run()
        default: UpdaterApp.main()
        }
    }

    static func install(_ lang: String, _ slug: String?) async {
        guard case .found(let radio) = Core.findRadio() else { print("KEIN EINZELNER SENDER: \(Core.findRadio())"); exit(2) }
        do {
            var jobs: [Core.Job] = []
            var list = Repo.defaults
            if let slug { list = [Repo(slug: slug, title: slug, folder: "")] }
            for repo in list {
                jobs.append(Core.Job(repo: repo, package: try await Core.newest(repo.slug, lang: lang)))
            }
            let done = try await Core.update(jobs, radio: radio, progress: { _ in })
            guard done.count == list.count else { print("FEHLER: nur \(done.count) von \(list.count) bearbeitet"); exit(3) }
            for d in done {
                let now = Core.installed(d.repo, on: radio)
                print("\(d.repo.folder) \(d.package.version.text) \(d.outcome) erkannt=\(now?.version ?? "nichts")")
            }
            exit(0)
        } catch { print("FEHLER: \(error.localizedDescription)"); exit(1) }
    }

    static func selfCheck() {
        func expect(_ ok: Bool, _ what: String) { if !ok { print("PRÜFUNG FEHLGESCHLAGEN: \(what)"); exit(1) } }
        func v(_ s: String) -> Version { Version(in: s)! }
        expect(v("a-27.1.0-dev12-de.zip") < v("27.1.0-RC1") && v("27.1.0-RC1") < v("27.1.0") && v("27.1.0") < v("v27.2"), "Reihenfolge")
        expect(v("x-27.1.0-dev7-de.zip").text == "27.1.0-dev7" && v("x-27.1.0-de.zip").text == "27.1.0", "Versionstext")
        for s in ["a/b", " https://github.com/a/b ", "github.com/a/b.git", "https://github.com/a/b/releases?x=1"] { expect(Repo.slug(from: s) == "a/b", s) }
        for s in ["a", "", "https://example.com/a/b", "a/..", "a b/c", "http://x"] { expect(Repo.slug(from: s) == nil, "abgelehnt: \(s)") }
        expect(Core.matches("lib/a.lua", "lib/*") && !Core.matches("lib/x/a.lua", "lib/*") && Core.matches("Lib/x/a.lua", "lib/**")
               && Core.matches("main.lua", "main.lua") && !Core.matches("x/main.lua", "main.lua"), "Muster")
        func release(_ tag: String, _ names: [String]) -> Core.Release {
            Core.Release(tag_name: tag, assets: names.map { .init(name: $0, browser_download_url: URL(string: "https://h/\($0)")!) })
        }
        func picked(_ r: [Core.Release], _ lang: String) -> String? { Core.pick(r, lang: lang)?.url.lastPathComponent }
        let two = [release("1", ["w-1.0.0-de.zip", "w-1.0.0-en.zip"]), release("2", ["w-1.1.0-en.zip", "w-1.1.0-de.zip", "info.json"])]
        expect(picked(two, "de") == "w-1.1.0-de.zip" && picked(two, "en") == "w-1.1.0-en.zip", "Sprache")
        expect(picked([release("v2.0", ["w.zip"]), release("v1.0", ["w.zip"])], "de") == "w.zip", "Version aus Tag")
        expect(Core.pick([release("neu", ["b.zip"]), release("alt", ["a.zip"])], lang: "de")?.version.text == "neu", "ohne Nummer")
        expect(picked([release("1", [])], "de") == nil, "ohne ZIP")
        print("PRÜFUNG OK")
    }

    @MainActor static func snapshot(_ path: String, editor: Bool) async {
        let model = Model()
        await model.loadNewest()
        await model.scan()
        let root = editor ? AnyView(RepoEditor(model: model)) : AnyView(ContentView(model: model))
        let view = NSHostingView(rootView: root.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        window.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
