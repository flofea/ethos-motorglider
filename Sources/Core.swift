import CryptoKit
import Foundation

/// Ein Repo bei GitHub mit einem Ethos-Paket. Titel und Ordner stammen aus dem Manifest im ZIP.
struct Repo: Identifiable, Codable, Equatable, Sendable {
    let slug: String  // besitzer/name
    var title: String
    var folder: String
    var id: String { slug.lowercased() }

    static let defaults = [
        Repo(slug: "flofea/ethos-xmotorglider", title: "XMotorGlider", folder: "xmotorglider"),
        Repo(slug: "flofea/ethos-xcolorvalue", title: "XColorValue", folder: "xcolorvalue"),
        Repo(slug: "flofea/ethos-xswitchmap", title: "XSwitchMap", folder: "xswitchmap"),
    ]

    /// Nimmt "besitzer/name" oder einen GitHub-Link, auch auf eine Unterseite wie /releases.
    static func slug(from input: String) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let r = text.range(of: #"^(https?://)?(www\.)?github\.com/"#, options: [.regularExpression, .caseInsensitive]) { text.removeSubrange(r) }
        else if text.contains("://") { return nil }
        let parts = text.split(whereSeparator: { "/?#".contains($0) }).map(String.init)
        guard parts.count >= 2 else { return nil }
        let name = parts[1].hasSuffix(".git") ? String(parts[1].dropLast(4)) : parts[1]
        let slug = "\(parts[0])/\(name)"
        guard slug.range(of: #"^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil, name != ".", name != ".." else { return nil }
        return slug
    }
}

struct Failure: LocalizedError {
    let text: String
    init(_ text: String) { self.text = text }
    var errorDescription: String? { text }
}

/// 27.1.0-dev7 < 27.1.0-RC1 < 27.1.0. Sucht die Versionsnummer in einem ZIP-Namen oder Tag.
struct Version: Comparable, Sendable {
    let text: String
    let key: [Int]
    init?(in string: String) {
        let pattern = #"(\d+)\.(\d+)(?:\.(\d+))?(?:[-._]?(alpha|beta|dev|rc)[-.]?(\d*))?"#
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let m = re.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)) else { return nil }
        func part(_ i: Int) -> String? { Range(m.range(at: i), in: string).map { String(string[$0]) } }
        let stage = part(4).flatMap { ["dev": 0, "alpha": 1, "beta": 2, "rc": 3][$0.lowercased()] } ?? 4
        text = part(0) ?? ""
        key = [1, 2, 3].map { Int(part($0) ?? "") ?? 0 } + [stage, Int(part(5) ?? "") ?? 0]
    }
    /// Für Repos ohne lesbare Nummer: gilt als älteste Version, angezeigt wird der Tag.
    init(tag: String) { text = tag; key = [0, 0, 0, 0, 0] }
    static func == (a: Version, b: Version) -> Bool { a.key == b.key }
    static func < (a: Version, b: Version) -> Bool { a.key.lexicographicallyPrecedes(b.key) }
}

struct Package: Sendable { let version: Version; let lang: String?; let url: URL }
struct Installed: Equatable, Codable, Sendable { let version: String; let lang: String? }
/// Ein geladenes und geprüftes Paket im Temp-Ordner.
struct Staged: Sendable { let title: String; let folder: String; let source: URL }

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
    static let api = env["XW_API"] ?? "https://api.github.com/repos"
    static let appVersion = Bundle.main.object(forInfoDictionaryKey: "XWVersion") as? String ?? ""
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

    static func installed(_ repo: Repo, on radio: Radio) -> Installed? {
        let dir = radio.scripts.appendingPathComponent(repo.folder)
        let main = try? Data(contentsOf: dir.appendingPathComponent("main.lua"))
        guard main != nil || fm.fileExists(atPath: dir.appendingPathComponent("main.luac").path) else { return nil }
        if let known = known(dir) { return known }
        if let info = try? String(contentsOf: dir.appendingPathComponent("build_info.lua"), encoding: .utf8),
           let version = capture(#"version = "([^"]+)""#, info) {
            return Installed(version: version, lang: capture(#"lang = "([^"]+)""#, info))
        }
        if let version = capture(#"local scriptVersion\s*=\s*"([^"]+)""#, String(decoding: main ?? Data(), as: UTF8.self)) {
            return Installed(version: version, lang: nil)
        }
        return manifestVersion(dir)
    }

    private static func known(_ dir: URL) -> Installed? {
        guard let print = fingerprint(dir), let data = UserDefaults.standard.data(forKey: "stand-\(print)") else { return nil }
        return try? JSONDecoder().decode(Installed.self, from: data)
    }

    private static func manifestVersion(_ dir: URL) -> Installed {
        let data = try? Data(contentsOf: dir.appendingPathComponent(manifestName))
        let version = data.flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) }?.version
        return Installed(version: version ?? "unbekannt", lang: nil)
    }

    /// Kennung des Stands auf der Karte. Darüber merkt sich die App Version und Sprache von Paketen, die das selbst nicht verraten.
    static func fingerprint(_ dir: URL) -> String? {
        var hash = SHA256(), any = false
        for name in ["main.lua", "main.luac", "build_info.lua", manifestName] {
            if name == "main.luac", any { continue }  // übersetzt der Sender selbst
            guard let data = try? Data(contentsOf: dir.appendingPathComponent(name)) else { continue }
            any = true
            hash.update(data: Data(name.utf8)); hash.update(data: data)
        }
        return any ? hash.finalize().prefix(12).map { String(format: "%02x", $0) }.joined() : nil
    }

    static func remember(_ package: Package, folder: String, on radio: Radio) {
        guard let print = fingerprint(radio.scripts.appendingPathComponent(folder)),
              let data = try? JSONEncoder().encode(Installed(version: package.version.text, lang: package.lang)) else { return }
        UserDefaults.standard.set(data, forKey: "stand-\(print)")
    }

    static func capture(_ pattern: String, _ text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    // MARK: GitHub

    struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        let tag_name: String
        let assets: [Asset]
    }

    static let manifestName = "ethos_lua_manifest.json"
    struct Manifest: Decodable { let name: String; let version: String; let folder: String; let files: [String] }

    private static func check(_ response: URLResponse, _ what: String) throws {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 403 || code == 429 { throw Failure("GitHub bremst gerade wegen zu vieler Abfragen. In einer Stunde geht es wieder.") }
        if code == 404 { throw Failure("\(what) gibt es bei GitHub nicht, oder das Repo ist privat.") }
        if code != 200 { throw Failure("GitHub antwortet für \(what) mit Fehler \(code).") }
    }

    static func newest(_ slug: String, lang: String) async throws -> Package {
        guard let url = URL(string: "\(api)/\(slug)/releases?per_page=100") else { throw Failure("Ungültige Adresse.") }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        // nur für den Test bei GitHub Actions, dort teilen sich viele Rechner das Abfragelimit
        if let token = env["XW_TOKEN"], !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, slug)
        guard let package = pick(try JSONDecoder().decode([Release].self, from: data), lang: lang) else {
            throw Failure("\(slug) hat kein Release mit einem ZIP.")
        }
        return package
    }

    /// Höchste Version; darin die gewünschte Sprache, sonst ohne Sprache, sonst Englisch, sonst das erste ZIP.
    static func pick(_ releases: [Release], lang: String) -> Package? {
        var best: (package: Package, rank: Int)?
        for release in releases {
            for asset in release.assets where asset.name.lowercased().hasSuffix(".zip") {
                let own = capture(#"[-_.]([a-z]{2})\.zip$"#, asset.name).flatMap { $0 == "rc" ? nil : $0 }
                let rank = own == lang ? 3 : own == nil ? 2 : own == "en" ? 1 : 0
                let version = Version(in: asset.name) ?? Version(in: release.tag_name) ?? Version(tag: release.tag_name)
                if let b = best, version < b.package.version || (version == b.package.version && rank <= b.rank) { continue }
                best = (Package(version: version, lang: own, url: asset.browser_download_url), rank)
            }
        }
        return best?.package
    }

    /// Lädt ein Paket und legt genau die Dateien bereit, die das Manifest nennt.
    static func download(_ slug: String, _ package: Package, to temp: URL) async throws -> Staged {
        let (file, response) = try await URLSession.shared.download(from: package.url)
        defer { try? fm.removeItem(at: file) }
        try check(response, slug)
        let out = temp.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: out, withIntermediateDirectories: true)
        let unzip = Process()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", file.path, out.path]
        try unzip.run()
        unzip.waitUntilExit()
        guard unzip.terminationStatus == 0 else { throw Failure("Das ZIP von \(slug) ist defekt.") }
        return try stage(out, slug: slug, to: temp.appendingPathComponent(UUID().uuidString))
    }

    static func stage(_ out: URL, slug: String, to target: URL) throws -> Staged {
        guard let data = try? Data(contentsOf: out.appendingPathComponent(manifestName)),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data),
              manifest.folder.range(of: #"^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$"#, options: .regularExpression) != nil else {
            throw Failure("Das ZIP von \(slug) ist kein Ethos-Paket (gültiges \(manifestName) fehlt).")
        }
        let source = target.appendingPathComponent(manifest.folder)
        try fm.createDirectory(at: source, withIntermediateDirectories: true)
        var chosen = [manifestName: manifestName]
        if fm.fileExists(atPath: out.appendingPathComponent("LICENSE").path) { chosen["LICENSE"] = "LICENSE" }
        for path in try fm.subpathsOfDirectory(atPath: out.path) where manifest.files.contains(where: { matches(path, $0) }) {
            let type = try fm.attributesOfItem(atPath: out.appendingPathComponent(path).path)[.type] as? FileAttributeType
            guard type == .typeRegular else { continue }  // keine Ordner und keine Verknüpfungen
            var parts = path.split(separator: "/").map(String.init)
            if parts.count > 1, parts[0].lowercased() == manifest.folder.lowercased() { parts.removeFirst() }
            chosen[path] = parts.joined(separator: "/")
        }
        guard chosen.values.contains(where: { ["main.lua", "main.luac"].contains($0.lowercased()) }) else {
            throw Failure("Im ZIP von \(slug) fehlt main.lua.")
        }
        for (from, name) in chosen {
            let to = source.appendingPathComponent(name)
            try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
            try write(Data(contentsOf: out.appendingPathComponent(from)), to: to)
        }
        return Staged(title: manifest.name, folder: manifest.folder, source: source)
    }

    /// Muster aus dem Manifest: "main.lua", "lib/*" (eine Ebene), "gfx/**" (alles darunter). Groß und klein egal.
    static func matches(_ path: String, _ pattern: String) -> Bool {
        let path = path.lowercased(), pattern = pattern.lowercased()
        if pattern == "**" { return true }
        if pattern.hasSuffix("/**") { return path.hasPrefix(pattern.dropLast(2)) }
        return fnmatch(pattern, path, FNM_PATHNAME) == 0
    }

    // MARK: Kopieren

    /// Relative Pfade aller Dateien, ohne das, was der Mac selbst anlegt (._*, .DS_Store).
    static func files(_ root: URL) throws -> Set<String> {
        var result = Set<String>()
        for path in try fm.subpathsOfDirectory(atPath: root.path) {
            let name = (path as NSString).lastPathComponent
            if name.hasPrefix("._") || name == ".DS_Store" { continue }
            if !isDirectory(root.appendingPathComponent(path)) { result.insert(path) }
        }
        return result
    }

    /// Schreibt nur den Inhalt, damit auf der FAT-Karte keine ._-Dateien aus Mac-Attributen entstehen.
    static func write(_ data: Data, to url: URL) throws {
        func check(_ ok: Bool) throws { if !ok { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) } }
        let fd = open(url.path, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
        try check(fd >= 0)
        do {
            try data.withUnsafeBytes { raw in
                var done = 0
                while done < raw.count {
                    let n = Darwin.write(fd, raw.baseAddress! + done, raw.count - done)
                    try check(n > 0)
                    done += n
                }
            }
        } catch { close(fd); throw error }
        try check(close(fd) == 0)
    }

    /// Was sich ändern muss, damit `target` denselben Inhalt hat wie `source`.
    struct Changes {
        var write: [String] = [], remove: [String] = []
        var isEmpty: Bool { write.isEmpty && remove.isEmpty }
    }

    static func changes(from source: URL, to target: URL) throws -> Changes {
        let new = try files(source)
        let old = fm.fileExists(atPath: target.path) ? try files(target) : []
        var c = Changes()
        // .luac, die nicht zum Paket gehören, hat der Sender übersetzt: kein Grund für ein Update.
        c.remove = old.subtracting(new).filter { !$0.hasSuffix(".luac") }.sorted()
        for name in new.sorted() {
            if old.contains(name), try Data(contentsOf: source.appendingPathComponent(name)) == Data(contentsOf: target.appendingPathComponent(name)) { continue }
            c.write.append(name)
        }
        return c
    }

    static func apply(_ c: Changes, from source: URL, to target: URL, step: (Int) throws -> Void = { _ in }) throws {
        // Erst löschen, das schafft Platz. Alte .luac übersetzt der Sender beim nächsten Start neu.
        for name in c.remove { try fm.removeItem(at: target.appendingPathComponent(name)) }
        let wanted = try files(source)
        if let all = try? fm.subpathsOfDirectory(atPath: target.path) {
            for path in all where path.hasSuffix(".luac") && !wanted.contains(path) { try? fm.removeItem(at: target.appendingPathComponent(path)) }
            for path in all.sorted().reversed() { rmdir(target.appendingPathComponent(path).path) }  // entfernt nur leere Ordner
        }
        try fm.createDirectory(at: target, withIntermediateDirectories: true)
        var made = Set<String>()
        for (i, name) in c.write.enumerated() {
            try step(i)
            let to = target.appendingPathComponent(name)
            let dir = to.deletingLastPathComponent()
            if made.insert(dir.path).inserted { try fm.createDirectory(at: dir, withIntermediateDirectories: true) }
            try write(Data(contentsOf: source.appendingPathComponent(name)), to: to)
        }
    }

    /// Reicht der Platz? Auf FAT belegt jede Datei ganze Blöcke.
    static func checkSpace(_ c: Changes, source: URL, target: URL, radio: Radio, title: String) throws {
        var info = statfs()
        guard statfs(radio.scripts.path, &info) == 0 else { return }
        let unit = max(Int(info.f_bsize), 512), free = Int(info.f_bavail) * Int(info.f_bsize)
        func size(_ url: URL) -> Int {
            let bytes = ((try? fm.attributesOfItem(atPath: url.path))?[.size] as? NSNumber)?.intValue ?? 0
            return (bytes + unit - 1) / unit * unit
        }
        let needed = c.write.reduce(0) { $0 + size(source.appendingPathComponent($1)) }
        let freed = (c.write + c.remove).reduce(0) { $0 + size(target.appendingPathComponent($1)) }
        if needed - freed + 1_000_000 > free {
            throw Failure("Auf der Karte ist zu wenig Platz für \(title). An diesem Widget wurde nichts geändert.")
        }
    }

    static func install(_ package: Staged, on radio: Radio, backup: URL, progress: (Int, Int) -> Void) throws -> Outcome {
        let source = package.source, title = package.title
        let target = radio.scripts.appendingPathComponent(package.folder)
        let saved = backup.appendingPathComponent(package.folder)
        let existed = fm.fileExists(atPath: target.path)
        let todo = try changes(from: source, to: target)
        if todo.isEmpty { return .current }
        try checkSpace(todo, source: source, target: target, radio: radio, title: title)
        if existed {
            try apply(changes(from: target, to: saved), from: target, to: saved)
            guard try changes(from: target, to: saved).isEmpty else {
                throw Failure("Sicherung von \(title) fehlgeschlagen. Am Widget wurde nichts geändert.")
            }
        }
        let failAt = env["XW_FAILAT"].flatMap { Int($0) }  // nur für den Test
        do {
            try apply(todo, from: source, to: target) { i in
                if i == failAt { throw Failure("Testabbruch.") }
                if i % 20 == 0 { progress(i, todo.write.count) }
            }
            guard try changes(from: source, to: target).isEmpty else { throw Failure("Kopie unvollständig.") }
        } catch {
            let reason = error.localizedDescription
            guard existed else {
                try? fm.removeItem(at: target)
                throw Failure("\(title) ließ sich nicht kopieren: \(reason)")
            }
            do {
                try apply(changes(from: saved, to: target), from: saved, to: target)
                guard try changes(from: saved, to: target).isEmpty else { throw Failure("") }
            } catch {
                throw Failure("\(title) ließ sich nicht kopieren: \(reason) Der alte Stand liegt in den Sicherungen (Menü Ablage).")
            }
            throw Failure("\(title) ließ sich nicht kopieren: \(reason) Der alte Stand ist wieder drauf.")
        }
        return .installed
    }

    struct Job: Sendable { let repo: Repo; let package: Package }
    struct Done: Sendable { let repo: Repo; let package: Package; let outcome: Outcome }

    /// Erst alles laden und prüfen, dann erst den Sender anfassen.
    static func update(_ jobs: [Job], radio: Radio, progress: @escaping @Sendable (String) -> Void) async throws -> [Done] {
        let temp = fm.temporaryDirectory.appendingPathComponent("x-widgets-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: temp) }
        var ready: [(Job, Staged)] = []
        do {
            for job in jobs {
                progress("Lade \(job.repo.title) …")
                let staged = try await download(job.repo.slug, job.package, to: temp)
                if let other = ready.first(where: { $0.1.folder.lowercased() == staged.folder.lowercased() }) {
                    throw Failure("\(job.repo.slug) und \(other.0.repo.slug) wollen beide in den Ordner \(staged.folder).")
                }
                ready.append((job, staged))
            }
        } catch {
            throw Failure("\(error.localizedDescription) Am Sender wurde nichts geändert.")
        }
        guard findRadio() == .found(radio) else { throw Failure("Der Sender ist nicht mehr da. Es wurde nichts geändert.") }
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd_HHmmss"
        let backup = backupRoot.appendingPathComponent(stamp.string(from: Date()))
        var result: [Done] = []
        for (job, staged) in ready {
            progress("Kopiere \(staged.title) …")
            let outcome = try install(staged, on: radio, backup: backup) { i, n in
                progress("Kopiere \(staged.title) … \(i) von \(n) Dateien")
            }
            remember(job.package, folder: staged.folder, on: radio)
            result.append(Done(repo: Repo(slug: job.repo.slug, title: staged.title, folder: staged.folder), package: job.package, outcome: outcome))
        }
        sync()
        return result
    }

    /// Prüft ein neues Repo: Release mit ZIP vorhanden, Manifest gültig. Liefert Titel und Ordner.
    static func inspect(_ slug: String, lang: String) async throws -> (Repo, Package) {
        let package = try await newest(slug, lang: lang)
        let temp = fm.temporaryDirectory.appendingPathComponent("x-widgets-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: temp) }
        let staged = try await download(slug, package, to: temp)
        return (Repo(slug: slug, title: staged.title, folder: staged.folder), package)
    }
}
