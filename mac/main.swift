// Antardrashti for Mac: a window around index.html.
// The page does all the work. This file keeps its data on disk, saves exports,
// opens files and links, schedules reminders, shows the quick panel (panel.swift), installs updates (update.swift), and asks macOS to confirm the owner for a forgotten PIN.
import Cocoa
import LocalAuthentication
import ServiceManagement
import UserNotifications
import WebKit

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandlerWithReply, UNUserNotificationCenterDelegate {
    var window: NSWindow!
    var web: WKWebView!
    lazy var quick = QuickPanel(
        ask: { [weak self] script, then in self?.web.evaluateJavaScript(script) { value, _ in then(value) } },
        unlock: { [weak self] pin, then in
            self?.web.callAsyncJavaScript("return await widgetUnlock(pin)", arguments: ["pin": pin], in: nil, in: .page) { then(try? $0.get()) }
        },
        openApp: { [weak self] in self?.showWindow() })
    var quickOn = false
    let updater = Updater()
    let page = Bundle.main.url(forResource: "index", withExtension: "html")!

    lazy var dataFile: URL = {
        #if TESTING
        let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SATSANG_TEST_DIR"]!)
        #else
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Satsang Tracker") // the app's first name; kept so existing data still opens
        #endif
        return dir.appendingPathComponent("tracker.json")
    }()

    func applicationDidFinishLaunching(_ note: Notification) {
        buildMenu()
        if updater.moveIn() { return }
        #if !TESTING
        UNUserNotificationCenter.current().delegate = self
        #endif
        let config = WKWebViewConfiguration()
        config.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "satsang")
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsMagnification = true

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 820),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Antardrashti"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 400, height: 520)
        window.contentView = web
        window.center()
        window.setFrameAutosaveName("main")
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(web)
        NSApp.activate(ignoringOtherApps: true)
        loadPage()
        updater.tell = { [weak self] r in self?.newVersion(r) }
    }

    /// Shows the message in the app and, once for each version, as a notification if those are allowed.
    func newVersion(_ r: Release) {
        quick.model.update = true
        web.callAsyncJavaScript("updateFound(v)", arguments: ["v": ["version": r.version, "notes": r.notes]], in: nil, in: .page)
        #if !TESTING
        guard UserDefaults.standard.string(forKey: "toldAbout") != r.version else { return }
        notificationState(ask: false) { state in
            guard state == "on" else { return }
            UserDefaults.standard.set(r.version, forKey: "toldAbout")
            let c = self.content(["title": "Antardrashti \(r.version) is ready", "body": "Open the app and choose Update now."])
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "update", content: c, trigger: nil))
        }
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { window != nil && !quickOn } // closing the "Move to Applications?" question isn't the end

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { showWindow() }
        return true
    }

    @objc func showWindow() {
        guard window != nil else { return }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: Data

    func loadPage() { web.loadFileURL(page, allowingReadAccessTo: page) }

    /// Hands the saved data to the page before its own script runs.
    func injectSaved() {
        var literal = "null"
        if FileManager.default.fileExists(atPath: dataFile.path) {
            if let data = try? Data(contentsOf: dataFile),
               (try? JSONSerialization.jsonObject(with: data)) is [String: Any],
               let text = String(data: data, encoding: .utf8),
               let quoted = try? JSONEncoder().encode(text) {
                literal = String(decoding: quoted, as: UTF8.self)
            } else {
                // Never write over a file we couldn't read: set it aside first.
                let aside = dataFile.deletingLastPathComponent()
                    .appendingPathComponent("tracker-unreadable-\(Int(Date().timeIntervalSince1970)).json")
                do { try FileManager.default.moveItem(at: dataFile, to: aside) } catch {
                    fail("Your saved data can't be opened", "Nothing was changed. The file is \(dataFile.path).")
                    exit(1)
                }
                fail("Your saved data couldn't be read", "It was kept as \(aside.lastPathComponent) in Library/Application Support/Satsang Tracker. The tracker will start fresh, and you can restore a backup.")
            }
        }
        let scripts = web.configuration.userContentController
        scripts.removeAllUserScripts()
        scripts.addUserScript(WKUserScript(source: "window.__satsangSaved = \(literal);", injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    func fail(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
    }

    // MARK: Messages from the page

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler reply: @escaping (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.path == page.path,
              let body = message.body as? [String: Any], let cmd = body["cmd"] as? String else {
            return reply(nil, "Not allowed")
        }
        switch cmd {
        case "save":
            guard let json = body["json"] as? String else { return reply(nil, "Nothing to save") }
            do {
                try FileManager.default.createDirectory(at: dataFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(json.utf8).write(to: dataFile, options: .atomic)
                reply(true, nil)
            } catch { reply(nil, error.localizedDescription) }
        case "export":
            guard let name = body["filename"] as? String, let text = body["base64"] as? String,
                  let data = Data(base64Encoded: text) else { return reply(nil, "Nothing to save") }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = name
            panel.beginSheetModal(for: window) { answer in
                guard answer == .OK, let url = panel.url else { return reply(false, nil) }
                do { try data.write(to: url, options: .atomic); reply(true, nil) } catch { reply(nil, error.localizedDescription) }
            }
        case "authenticate":
            // Touch ID, Apple Watch or the Mac's password. macOS shows the prompt and only tells us yes or no.
            let context = LAContext()
            var problem: NSError?
            guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &problem) else {
                return reply(nil, problem?.localizedDescription ?? "Not available")
            }
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "reset your tracker PIN") { ok, _ in
                DispatchQueue.main.async { reply(ok, nil) }
            }
        case "remind":
            let requests = reminderRequests(body["items"] as? [[String: Any]] ?? [])
            #if TESTING // describe the schedule instead of touching this Mac's notifications
            reply(requests.map { r -> String in
                let t = r.trigger as! UNCalendarNotificationTrigger
                return "\(r.identifier) w\(t.dateComponents.weekday!) \(t.dateComponents.hour!):\(t.dateComponents.minute!) \(t.repeats) \(t.nextTriggerDate() != nil) \(r.content.body)"
            }.joined(separator: "|"), nil)
            #else
            notificationState(ask: body["ask"] as? Bool == true && !requests.isEmpty) { state in
                let center = UNUserNotificationCenter.current()
                center.getPendingNotificationRequests { pending in
                    DispatchQueue.main.async {
                        // Clear the old schedule, but not a test that is about to appear.
                        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0 != "test" && $0 != "update" })
                        guard state == "on" else { return reply(state, nil) }
                        var failed = false
                        let group = DispatchGroup()
                        for r in requests {
                            group.enter()
                            center.add(r) { error in DispatchQueue.main.async { if error != nil { failed = true }; group.leave() } }
                        }
                        group.notify(queue: .main) { reply(failed ? "error" : "on", nil) }
                    }
                }
            }
            #endif
        case "notifyTest":
            notificationState(ask: true) { state in
                guard state == "on" else { return reply(state, nil) }
                let r = UNNotificationRequest(identifier: "test", content: self.content(body), trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
                UNUserNotificationCenter.current().add(r) { error in DispatchQueue.main.async { reply(error == nil ? "on" : "error", nil) } }
            }
        case "widget":
            quickOn = body["on"] as? Bool ?? false
            quick.watch(quickOn, rest: body["rest"] as? Bool ?? false)
            reply(true, nil)
        case "updates": // look for new versions now and then; "check" looks right away
            updater.watch(body["on"] as? Bool ?? false)
            func answer(_ r: Release?) -> [String: String] { r.map { ["current": Updater.current, "version": $0.version, "notes": $0.notes] } ?? ["current": Updater.current] }
            guard body["check"] as? Bool == true else { return reply(answer(updater.found), nil) }
            updater.check { r, problem in
                self.quick.model.update = r != nil
                if let p = problem { return reply(nil, p) }
                reply(answer(r), nil)
            }
        case "install":
            updater.install { problem in reply(problem == nil ? true : nil, problem) }
        case "restart":
            reply(true, nil)
            updater.restart()
        case "releases":
            NSWorkspace.shared.open(URL(string: Updater.home + "/latest")!)
            reply(true, nil)
        case "login": // whether macOS opens the app when the person signs in; changes only when they press the switch
            do {
                if let on = body["set"] as? Bool { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                let now = SMAppService.mainApp.status
                if now == .requiresApproval, body["set"] as? Bool == true { SMAppService.openSystemSettingsLoginItems() }
                reply(now == .enabled ? "on" : now == .requiresApproval ? "blocked" : "off", nil)
            } catch { reply(nil, error.localizedDescription) }
        case "icon": // the Dock icon while the app is open; an empty picture goes back to the app's own
            let png = Data(base64Encoded: body["png"] as? String ?? "") ?? Data()
            NSApp.applicationIconImage = png.isEmpty ? nil : NSImage(data: png)
            reply(true, nil)
        case "notifySettings":
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")")!)
            reply(true, nil)
        default:
            reply(nil, "Unknown request")
        }
    }

    // MARK: Reminders

    func content(_ item: [String: Any]) -> UNNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = item["title"] as? String ?? "Antardrashti"
        c.body = item["body"] as? String ?? ""
        c.sound = .default
        return c
    }

    /// One weekly repeating request for each reminder and day. The page counts days from Sunday = 0, macOS from Sunday = 1.
    func reminderRequests(_ items: [[String: Any]]) -> [UNNotificationRequest] {
        items.flatMap { item -> [UNNotificationRequest] in
            let time = (item["time"] as? String ?? "").split(separator: ":").compactMap { Int($0) }
            guard let id = item["id"] as? String, let days = item["days"] as? [Int], time.count == 2,
                  (0..<24).contains(time[0]), (0..<60).contains(time[1]) else { return [] }
            return days.filter { (0...6).contains($0) }.map { day in
                let at = DateComponents(hour: time[0], minute: time[1], weekday: day + 1)
                return UNNotificationRequest(identifier: "\(id)-\(day)", content: content(item), trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: true))
            }
        }
    }

    /// Answers "on", "denied" or "ask" (not decided yet). Only shows the macOS prompt when `ask` is true.
    func notificationState(ask: Bool, then: @escaping (String) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .denied: DispatchQueue.main.async { then("denied") }
            case .notDetermined:
                guard ask else { return DispatchQueue.main.async { then("ask") } }
                center.requestAuthorization(options: [.alert, .sound]) { ok, _ in DispatchQueue.main.async { then(ok ? "on" : "denied") } }
            default: DispatchQueue.main.async { then("on") }
            }
        }
    }

    // Show reminders even while the app is in front.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        showWindow()
        done()
    }

    // MARK: Web view

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        if url.isFileURL, url.path == page.path {
            if action.targetFrame?.isMainFrame == true { injectSaved() } // also covers Reload
            return decisionHandler(.allow)
        }
        if ["https", "http"].contains(url.scheme), action.navigationType == .linkActivated { NSWorkspace.shared.open(url) }
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, ["https", "http"].contains(url.scheme) { NSWorkspace.shared.open(url) }
        return nil
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.beginSheetModal(for: window) { completionHandler($0 == .OK ? panel.urls : nil) }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { loadPage() }

    #if TESTING
    // Test build only: runs a script in the page, writes its result and a picture, then quits.
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let env = ProcessInfo.processInfo.environment, dir = URL(fileURLWithPath: env["SATSANG_TEST_DIR"]!)
        let js = try! String(contentsOfFile: env["SATSANG_TEST_JS"]!, encoding: .utf8)
        webView.callAsyncJavaScript(js, arguments: [:], in: nil, in: .page) { result in
            print(result)
            var e: NSError?
            print("canAuthenticate:", LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &e))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if let tiff = NSApp.applicationIconImage.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                    try? png.write(to: dir.appendingPathComponent("dock.png"))
                }
                if env["SATSANG_TEST_CLOSED"] != nil { self.window.close(); print("window closed:", !self.window.isVisible) }
                self.quick.testPicture(to: dir.appendingPathComponent("panel.png"))
                webView.takeSnapshot(with: nil) { image, _ in
                    if let tiff = image?.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                        try? png.write(to: dir.appendingPathComponent("shot.png"))
                    }
                    exit(0)
                }
            }
        }
    }
    #endif

    // MARK: Menu

    func buildMenu() {
        let bar = NSMenu()
        func menu(_ title: String, _ items: [(String, Selector, String)?]) -> NSMenu {
            let m = NSMenu(title: title), holder = NSMenuItem()
            for item in items {
                if let (name, action, key) = item { m.addItem(withTitle: name, action: action, keyEquivalent: key) } else { m.addItem(.separator()) }
            }
            holder.submenu = m
            bar.addItem(holder)
            return m
        }
        _ = menu("Antardrashti", [
            ("About Antardrashti", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""), nil,
            ("Hide Antardrashti", #selector(NSApplication.hide(_:)), "h"), ("Show All", #selector(NSApplication.unhideAllApplications(_:)), ""), nil,
            ("Quit Antardrashti", #selector(NSApplication.terminate(_:)), "q")])
        _ = menu("Edit", [
            ("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"), nil,
            ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
            ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")])
        NSApp.windowsMenu = menu("Window", [
            ("Show Antardrashti", #selector(showWindow), "0"),
            ("Close", #selector(NSWindow.performClose(_:)), "w"), ("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            ("Zoom", #selector(NSWindow.performZoom(_:)), "")])
        NSApp.mainMenu = bar
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
