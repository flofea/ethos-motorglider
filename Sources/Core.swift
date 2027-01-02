import Foundation

/// Ein Widget: Repo bei GitHub, Aufbau des ZIP-Namens und Ordner auf dem Sender.
struct Widget: Identifiable, Sendable {
    let title: String, repo: String, folder: String, prefix: String
    let perLanguage: Bool
    var id: String { folder }
    func suffix(_ lang: String) -> String { perLanguage ? "-\(lang).zip" : ".zip" }

    static let all = [
        Widget(title: "XMotorGlider", repo: "ethos-xmotorglider", folder: "xmotorglider", prefix: "xmotorglider-", perLanguage: true),
        Widget(title: "XColorValue", repo: "ethos-xcolorvalue", folder: "xcolorvalue", prefix: "ethos-xcolorvalue-", perLanguage: false),
        Widget(title: "XSwitchMap", repo: "ethos-xswitchmap", folder: "xswitchmap", prefix: "xswitchmap-", perLanguage: true),
    ]
}

struct Failure: LocalizedError {
    let text: String
    init(_ text: String) { self.text = text }
    var errorDescription: String? { text }
}

/// 27.1.0-dev7 < 27.1.0-RC1 < 27.1.0
struct Version: Comparable, Sendable {
    let text: String
    let key: [Int]
    init?(_ text: String) {
        let pattern = #"^(\d+)\.(\d+)\.(\d+)(?:-(dev|RC|rc)(\d+))?$"#
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        func part(_ i: Int) -> String? { Range(m.range(at: i), in: text).map { String(text[$0]) } }
        let stage = part(4).map { $0 == "dev" ? 1 : 2 } ?? 3
        self.text = text
        key = [1, 2, 3].map { Int(part($0) ?? "") ?? 0 } + [stage, Int(part(5) ?? "") ?? 0]
    }
    static func == (a: Version, b: Version) -> Bool { a.key == b.key }
    static func < (a: Version, b: Version) -> Bool { a.key.lexicographicallyPrecedes(b.key) }
}

struct Package: Sendable { let version: Version; let url: URL }
struct Installed: Equatable, Sendable { let version: String; let lang: String? }

struct Radio: Equatable, Sendable {
    let scripts: URL
    let volumes: [URL]
    var name: String { scripts.deletingLastPathComponent().lastPathComponent }
}

enum RadioState: Equatable, Sendable { case none, several, found(Radio) }
enum Outcome: Sendable { case installed, current }

enum Core {
    static var fm: FileManager { .default }
    static let env = ProcessInfo.processInfo.environment
    static let api = env["XW_API"] ?? "https://api.github.com/repos/flofea"
    static let backupRoot = fm.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/X-Widgets/Sicherungen")

    // MARK: Sender

    static func findRadio() -> RadioState {
        let names = (try? fm.contentsOfDirectory(atPath: "/Volumes")) ?? []
        var byMarker: [String: [URL]] = [:]
        var volumes: [URL] = []
        for name in names.sorted() {
            let volume = URL(fileURLWithPath: "/Volumes/\(name)")
            if (try? fm.destinationOfSymbolicLink(atPath: volume.path)) != nil { continue }
            for marker in ["sdcard", "radio", "flash"]
            where fm.fileExists(atPath: volume.appendingPathComponent("\(marker).cpuid").path) {
                byMarker[marker, default: []].append(volume)
                if !volumes.contains(volume) { volumes.append(volume) }
            }
        }
        if byMarker.values.contains(where: { $0.count > 1 }) { return .several }
        for marker in ["sdcard", "radio", "flash"] {
            if let volume = byMarker[marker]?.first {
                let scripts = volume.appendingPathComponent("scripts")
                if isDirectory(scripts) { return .found(Radio(scripts: scripts, volumes: volumes)) }
            }
        }
        return .none
    }

    static func isDirectory(_ url: URL) -> Bool {
        var dir: ObjCBool = false
        return fm.fileExists(atPath: url.path, isDirectory: &dir) && dir.boolValue
    }

    static func installed(_ widget: Widget, on radio: Radio) -> Installed? {
        let dir = radio.scripts.appendingPathComponent(widget.folder)
        guard let main = try? String(contentsOf: dir.appendingPathComponent("main.lua"), encoding: .utf8) else { return nil }
        if let info = try? String(contentsOf: dir.appendingPathComponent("build_info.lua"), encoding: .utf8),
           let version = capture(#"version = "([^"]+)""#, info) {
            return Installed(version: version, lang: capture(#"lang = "([^"]+)""#, info))
        }
        return Installed(version: capture(#"local scriptVersion\s*=\s*"([^"]+)""#, main) ?? "unbekannt", lang: nil)
    }

    static func capture(_ pattern: String, _ text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    // MARK: GitHub

    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        let assets: [Asset]
    }

    private static func check(_ response: URLResponse, _ what: String) throws {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 403 || code == 429 { throw Failure("GitHub bremst gerade wegen zu vieler Abfragen. In einer Stunde geht es wieder.") }
        if code != 200 { throw Failure("GitHub antwortet für \(what) mit Fehler \(code).") }
    }

    static func newest(_ widget: Widget, lang: String) async throws -> Package {
        guard let url = URL(string: "\(api)/\(widget.repo)/releases?per_page=100") else { throw Failure("Ungültige Adresse.") }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        // nur für den Test bei GitHub Actions, dort teilen sich viele Rechner das Abfragelimit
        if let token = env["XW_TOKEN"] { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, widget.title)
        let suffix = widget.suffix(lang)
        let packages = try JSONDecoder().decode([Release].self, from: data).flatMap(\.assets).compactMap { asset -> Package? in
            guard asset.name.hasPrefix(widget.prefix), asset.name.hasSuffix(suffix),
                  asset.name.count > widget.prefix.count + suffix.count,
                  let v = Version(String(asset.name.dropFirst(widget.prefix.count).dropLast(suffix.count))) else { return nil }
            return Package(version: v, url: asset.browser_download_url)
        }
        guard let best = packages.max(by: { $0.version < $1.version }) else {
            throw Failure("Kein passendes ZIP für \(widget.title) gefunden.")
        }
        return best
    }

    /// Lädt und prüft ein Paket, gibt den fertigen Widget-Ordner im Temp-Ordner zurück.
    static func download(_ widget: Widget, _ package: Package, to temp: URL) async throws -> URL {
        let (file, response) = try await URLSession.shared.download(from: package.url)
        defer { try? fm.removeItem(at: file) }
        try check(response, widget.title)
        let out = temp.appendingPathComponent(widget.folder)
        try fm.createDirectory(at: out, withIntermediateDirectories: true)
        let unzip = Process()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", file.path, out.path]
        try unzip.run()
        unzip.waitUntilExit()
        let source = out.appendingPathComponent(widget.folder)
        let manifest = out.appendingPathComponent("ethos_lua_manifest.json")
        guard unzip.terminationStatus == 0,
              fm.fileExists(atPath: source.appendingPathComponent("main.lua").path),
              fm.fileExists(atPath: manifest.path) else {
            throw Failure("Das ZIP von \(widget.title) ist defekt oder anders aufgebaut.")
        }
        // Manifest und Lizenz liegen neben dem Ordner und kommen mit auf den Sender.
        try fm.copyItem(at: manifest, to: source.appendingPathComponent("ethos_lua_manifest.json"))
        let license = out.appendingPathComponent("LICENSE")
        if fm.fileExists(atPath: license.path) { try fm.copyItem(at: license, to: source.appendingPathComponent("LICENSE")) }
        return source
    }

    // MARK: Kopieren

    /// Relative Pfade aller Dateien, ohne das, was Sender (.luac) und Mac (._*, .DS_Store) selbst anlegen.
    static func files(_ root: URL) throws -> Set<String> {
        var result = Set<String>()
        for path in try fm.subpathsOfDirectory(atPath: root.path) {
            let name = (path as NSString).lastPathComponent
            if name.hasPrefix("._") || name == ".DS_Store" || name.hasSuffix(".luac") { continue }
            if !isDirectory(root.appendingPathComponent(path)) { result.insert(path) }
        }
        return result
    }

    static func same(_ a: URL, _ b: URL) throws -> Bool {
        let names = try files(a)
        guard names == (try files(b)) else { return false }
        for name in names
        where try Data(contentsOf: a.appendingPathComponent(name)) != Data(contentsOf: b.appendingPathComponent(name)) { return false }
        return true
    }

    /// Kopiert nur Inhalte, damit auf der FAT-Karte keine ._-Dateien aus Mac-Attributen entstehen.
    static func copyTree(_ source: URL, _ target: URL) throws {
        try fm.createDirectory(at: target, withIntermediateDirectories: true)
        for path in try fm.subpathsOfDirectory(atPath: source.path).sorted() {
            let from = source.appendingPathComponent(path), to = target.appendingPathComponent(path)
            if isDirectory(from) { try fm.createDirectory(at: to, withIntermediateDirectories: true) }
            else { try Data(contentsOf: from).write(to: to) }
        }
    }

    static func install(_ widget: Widget, from source: URL, on radio: Radio, backup: URL) throws -> Outcome {
        let target = radio.scripts.appendingPathComponent(widget.folder)
        let saved = backup.appendingPathComponent(widget.folder)
        let existed = fm.fileExists(atPath: target.path)
        if existed {
            if try same(source, target) { return .current }
            try copyTree(target, saved)
            guard try same(target, saved) else { throw Failure("Sicherung von \(widget.title) fehlgeschlagen. Am Widget wurde nichts geändert.") }
        }
        do {
            if existed { try fm.removeItem(at: target) }
            try copyTree(source, target)
            guard try same(source, target) else { throw Failure("Kopie unvollständig") }
        } catch {
            let reason = error.localizedDescription
            try? fm.removeItem(at: target)
            guard existed else { throw Failure("\(widget.title) ließ sich nicht kopieren: \(reason)") }
            do { try copyTree(saved, target) } catch {
                throw Failure("\(widget.title) ließ sich nicht kopieren: \(reason) Der alte Stand liegt nur noch in den Sicherungen.")
            }
            throw Failure("\(widget.title) ließ sich nicht kopieren: \(reason) Der alte Stand ist wieder drauf.")
        }
        return .installed
    }

    /// Erst alles laden und prüfen, dann erst den Sender anfassen.
    static func updateAll(lang: String, radio: Radio, progress: @Sendable (String) async -> Void) async throws -> [(Widget, Version, Outcome)] {
        let temp = fm.temporaryDirectory.appendingPathComponent("x-widgets-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: temp) }
        var ready: [(Widget, Package, URL)] = []
        do {
            for widget in Widget.all {
                await progress("Lade \(widget.title) …")
                let package = try await newest(widget, lang: lang)
                ready.append((widget, package, try await download(widget, package, to: temp)))
            }
        } catch {
            throw Failure("\(error.localizedDescription) Am Sender wurde nichts geändert.")
        }
        guard findRadio() == .found(radio) else { throw Failure("Der Sender ist nicht mehr da. Es wurde nichts geändert.") }
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd_HHmmss"
        let backup = backupRoot.appendingPathComponent(stamp.string(from: Date()))
        var result: [(Widget, Version, Outcome)] = []
        for (widget, package, source) in ready {
            await progress("Kopiere \(widget.title) …")
            result.append((widget, package.version, try install(widget, from: source, on: radio, backup: backup)))
        }
        sync()
        return result
    }
}
