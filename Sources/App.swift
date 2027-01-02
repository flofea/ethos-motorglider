import AppKit
import SwiftUI

@MainActor
final class Model: ObservableObject {
    @Published var radio: RadioState = .none
    @Published var installed: [String: Installed] = [:]
    @Published var newest: [String: Package] = [:]
    @Published var busy = false
    @Published var message = ""
    @Published var failed = false
    @Published var oldFolder = false
    @Published var lang = UserDefaults.standard.string(forKey: "lang") ?? "de" {
        didSet { UserDefaults.standard.set(lang, forKey: "lang"); Task { await loadNewest() } }
    }
    private var scanning = false

    var found: Radio? { if case .found(let r) = radio { return r } else { return nil } }

    func outdated(_ w: Widget) -> Bool {
        guard let new = newest[w.id] else { return false }
        guard let old = installed[w.id] else { return true }
        return old.version != new.version.text || (w.perLanguage && old.lang != lang)
    }
    var pending: Int { Widget.all.filter(outdated).count }

    func scan() async {
        if scanning || busy { return }
        scanning = true
        defer { scanning = false }
        let (state, versions, old) = await Task.detached { () -> (RadioState, [String: Installed], Bool) in
            let state = Core.findRadio()
            guard case .found(let r) = state else { return (state, [:], false) }
            var versions: [String: Installed] = [:]
            for w in Widget.all { versions[w.id] = Core.installed(w, on: r) }
            return (state, versions, Core.isDirectory(r.scripts.appendingPathComponent("schalter")))
        }.value
        if busy { return }
        if state != radio { radio = state; if !failed { message = "" } }
        if versions != installed { installed = versions }
        if old != oldFolder { oldFolder = old }
    }

    func loadNewest() async {
        let wanted = lang
        do {
            var found: [String: Package] = [:]
            for w in Widget.all { found[w.id] = try await Core.newest(w, lang: wanted) }
            if wanted == lang { newest = found; if failed { failed = false; message = "" } }
        } catch { if wanted == lang { show(error) } }
    }

    func update() async {
        guard let radio = found, !busy else { return }
        busy = true; failed = false
        do {
            let lang = lang
            let result = try await Task.detached {
                try await Core.updateAll(lang: lang, radio: radio) { text in Task { @MainActor in if self.busy { self.message = text } } }
            }.value
            let count = result.filter { $0.2 == .installed }.count
            message = count == 0 ? "Alles war schon aktuell." : "Fertig. Jetzt auswerfen und den Sender neu starten."
        } catch { show(error) }
        busy = false
        await scan()
    }

    /// Nur für den automatischen Test: aktualisiert aus dem echten Fenster heraus und schreibt das Ergebnis in eine Datei.
    func selfTest() async {
        guard let path = Core.env["XW_SELFTEST"] else { return }
        while found == nil || newest.isEmpty || pending == 0 { try? await Task.sleep(nanoseconds: 200_000_000) }
        await update()
        try? "\(failed ? "FEHLER" : "OK") offen=\(pending) \(message)".write(toFile: path, atomically: true, encoding: .utf8)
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
    let widget: Widget
    var body: some View {
        let old = model.installed[widget.id], new = model.newest[widget.id]
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(widget.title).font(.headline)
                Text(model.found == nil ? "Neueste Version" : "Auf dem Sender: \(old?.version ?? "nicht installiert")")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if let new {
                if model.found == nil || model.outdated(widget) {
                    Text(new.version.text).monospacedDigit()
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.18), in: Capsule())
                } else {
                    Label("Aktuell", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                }
            } else if !model.failed { ProgressView().controlSize(.small) }
        }
        .padding(.vertical, 10)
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
            VStack(spacing: 0) {
                ForEach(Widget.all) { w in
                    Row(model: model, widget: w)
                    if w.id != Widget.all.last?.id { Divider() }
                }
            }
            .padding(.horizontal, 14)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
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
                Spacer()
                Button(model.found != nil && !model.newest.isEmpty && model.pending == 0 ? "Alles aktuell" : "Alle aktualisieren") {
                    Task { await model.update() }
                }
                .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
                .disabled(model.busy || model.found == nil || model.pending == 0)
            }
        }
        .padding(20)
        .frame(width: 460)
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
                    if model.failed || model.newest.isEmpty { Task { await model.loadNewest() } }
                }
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Neu prüfen") { Task { await model.loadNewest(); await model.scan() } }.keyboardShortcut("r")
                Button("Sicherungen im Finder zeigen") { model.showBackups() }
            }
        }
    }
}

/// Ohne Fenster, für den automatischen Test: --install de | --snapshot bild.png
@main
enum Main {
    // Nicht async: Liefe das Fenster innerhalb eines async-Aufrufs, kämen Tasks auf dem MainActor nie dran.
    @MainActor static func main() {
        let args = CommandLine.arguments
        if args.count == 3, args[1] == "--install" {
            Task.detached { await install(args[2]) }
            dispatchMain()
        }
        if args.count == 3, args[1] == "--snapshot" {
            Task { await snapshot(args[2]); exit(0) }
            NSApplication.shared.run()
        }
        UpdaterApp.main()
    }

    static func install(_ lang: String) async {
        guard case .found(let radio) = Core.findRadio() else { print("KEIN EINZELNER SENDER: \(Core.findRadio())"); exit(2) }
        do {
            for (w, v, o) in try await Core.updateAll(lang: lang, radio: radio, progress: { _ in }) { print("\(w.folder) \(v.text) \(o)") }
            exit(0)
        } catch { print("FEHLER: \(error.localizedDescription)"); exit(1) }
    }

    @MainActor static func snapshot(_ path: String) async {
        let model = Model()
        await model.loadNewest()
        await model.scan()
        let view = NSHostingView(rootView: ContentView(model: model).background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        window.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
