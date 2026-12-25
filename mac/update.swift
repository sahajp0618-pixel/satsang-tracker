// Updates: asks GitHub whether a newer release exists and, when the person agrees, downloads it, checks it and swaps it in.
// The request carries nothing about the person or their records.
import Cocoa
import CryptoKit

struct Release { let version, notes, digest: String; let size: Int; let disk: URL }

final class Updater {
    static let home = "https://github.com/sahajp0618-pixel/satsang-tracker/releases"
    static var current: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }

    private(set) var found: Release?
    var tell: (Release) -> Void = { _ in }
    private var timer: Timer?
    private var busy = false

    #if TESTING // a stand-in for GitHub
    private let feed = URL(string: ProcessInfo.processInfo.environment["SATSANG_TEST_FEED"] ?? "http://127.0.0.1:9/none")!
    private let from = "http://127.0.0.1:"
    #else
    private let feed = URL(string: "https://api.github.com/repos/sahajp0618-pixel/satsang-tracker/releases/latest")!
    private let from = Updater.home + "/download/"
    #endif

    static func newer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }

    /// Looks soon after opening and then a few times a day.
    func watch(_ on: Bool) {
        guard on != (timer != nil) else { return }
        timer?.invalidate(); timer = nil
        guard on else { return }
        look()
        let t = Timer(timeInterval: 6 * 3600, repeats: true) { [weak self] _ in self?.look() }
        t.tolerance = 1800; RunLoop.main.add(t, forMode: .common); timer = t
    }

    private func look() { check { [weak self] r, _ in if let r = r { self?.tell(r) } } }

    func check(_ done: @escaping (Release?, String?) -> Void) {
        var ask = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        ask.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        ask.setValue("Antardrashti", forHTTPHeaderField: "User-Agent")
        URLSession(configuration: .ephemeral).dataTask(with: ask) { data, reply, _ in
            var release: Release?, problem: String? = "Couldn't reach GitHub. Check your internet connection and try again."
            if (reply as? HTTPURLResponse)?.statusCode == 200, let data = data, let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let tag = d["tag_name"] as? String {
                problem = nil
                let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                let file = (d["assets"] as? [[String: Any]] ?? []).first { $0["name"] as? String == "Antardrashti.dmg" }
                if Self.newer(version, than: Self.current), let f = file, let link = f["browser_download_url"] as? String, link.hasPrefix(self.from), let url = URL(string: link),
                   let digest = f["digest"] as? String, digest.hasPrefix("sha256:"), let size = f["size"] as? Int {
                    let news = (d["body"] as? String ?? "").components(separatedBy: .newlines).first { $0.hasPrefix("New in ") } ?? ""
                    release = Release(version: version, notes: news, digest: String(digest.dropFirst(7)).lowercased(), size: size, disk: url)
                }
            }
            DispatchQueue.main.async { self.found = release ?? (problem == nil ? nil : self.found); done(release, problem) }
        }.resume()
    }

    /// Answers nil once the new version is in place, or what went wrong. The old version stays until the new one has passed every check.
    func install(_ done: @escaping (String?) -> Void) {
        guard let r = found else { return done("There's no update waiting.") }
        guard !busy else { return done("The update is already on its way.") }
        let here = Bundle.main.bundleURL
        guard !here.path.contains("/AppTranslocation/"), !here.path.hasPrefix("/Volumes/"), FileManager.default.isWritableFile(atPath: here.deletingLastPathComponent().path) else {
            return done("Antardrashti can't replace itself from where it is. Move it to your Applications folder, or download the new version yourself.")
        }
        busy = true
        func end(_ problem: String?) { DispatchQueue.main.async { self.busy = false; done(problem) } }
        URLSession(configuration: .ephemeral).downloadTask(with: r.disk) { file, reply, _ in
            guard let file = file, (reply as? HTTPURLResponse)?.statusCode == 200 else { return end("The download didn't finish. Check your internet connection and try again.") }
            do { try self.swap(file, r, here); end(nil) } catch { end((error as? Problem)?.text ?? "The update couldn't be put in place. Your current version is untouched.") }
        }.resume()
    }

    private struct Problem: Error { let text: String }

    private func swap(_ file: URL, _ r: Release, _ here: URL) throws {
        let fm = FileManager.default
        let bad = Problem(text: "The download didn't match the published version, so it wasn't installed. Your current version is untouched.")
        let data = try Data(contentsOf: file, options: .mappedIfSafe)
        guard data.count == r.size, SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == r.digest else { throw bad }

        let work = fm.temporaryDirectory.appendingPathComponent("antardrashti-\(UUID().uuidString)"), disk = work.appendingPathComponent("disk"), dmg = work.appendingPathComponent("new.dmg")
        try fm.createDirectory(at: disk, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }
        try fm.moveItem(at: file, to: dmg)
        try run("/usr/bin/hdiutil", "attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", disk.path, dmg.path)
        defer { try? run("/usr/bin/hdiutil", "detach", "-force", disk.path) }

        let near = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: here, create: true), fresh = near.appendingPathComponent("Antardrashti.app")
        defer { try? fm.removeItem(at: near) }
        try run("/usr/bin/ditto", disk.appendingPathComponent("Antardrashti.app").path, fresh.path)
        let info = NSDictionary(contentsOf: fresh.appendingPathComponent("Contents/Info.plist"))
        guard info?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier, info?["CFBundleShortVersionString"] as? String == r.version else { throw bad }
        try run("/usr/bin/codesign", "--verify", "--strict", "--deep", fresh.path)
        _ = try fm.replaceItemAt(here, withItemAt: fresh)
    }

    private func run(_ tool: String, _ args: String...) throws {
        let p = Process(); p.executableURL = URL(fileURLWithPath: tool); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Problem(text: "The new version couldn't be opened, so it wasn't installed. Your current version is untouched.") }
    }

    /// Quits, waits for this copy to be gone, then opens the new one.
    func restart() {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "n=0; while kill -0 \"$1\" 2>/dev/null && [ $n -lt 100 ]; do sleep 0.1; n=$((n+1)); done; exec /usr/bin/open \"$2\"", "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundleURL.path]
        do { try p.run(); NSApp.terminate(nil) } catch {}
    }
}
