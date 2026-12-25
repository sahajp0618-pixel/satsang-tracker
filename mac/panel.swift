// The quick panel: today's practices, dropping down from the top middle of the screen
// when the cursor goes there. The page keeps the data; this only shows it and passes on clicks.
import Cocoa
import SwiftUI

struct QuickItem: Identifiable {
    let id, name, goal: String
    let check, done: Bool
    let value, step: Int
}

final class QuickModel: ObservableObject {
    @Published var title = ""
    @Published var day = ""
    @Published var streak = ""
    @Published var note = ""
    @Published var done = 0
    @Published var total = 0
    @Published var items: [QuickItem] = []
    @Published var look: [String: Color] = [:]
    @Published var top: CGFloat = 32 // the menu bar or notch covers this much
    @Published var room: CGFloat = 434 // the list scrolls when it needs more than this
    var act: (String, Int) -> Void = { _, _ in }
    var open: () -> Void = {}

    func color(_ name: String) -> Color { look[name] ?? .gray }

    func read(_ value: Any?) {
        guard let d = value as? [String: Any] else { return }
        func text(_ v: Any?) -> String { v as? String ?? "" }
        func number(_ v: Any?) -> Int { Int(min(max((v as? NSNumber)?.doubleValue ?? 0, -1e9), 1e9)) }
        title = text(d["title"]); day = text(d["day"]); streak = text(d["streak"]); note = text(d["note"])
        done = number(d["done"]); total = number(d["total"])
        look = (d["look"] as? [String: String] ?? [:]).mapValues(Self.hex)
        items = (d["items"] as? [[String: Any]] ?? []).map {
            QuickItem(id: text($0["id"]), name: text($0["name"]), goal: text($0["goal"]), check: $0["check"] as? Bool ?? false,
                      done: $0["done"] as? Bool ?? false, value: number($0["value"]), step: number($0["step"]))
        }
    }

    static func hex(_ s: String) -> Color {
        let n = UInt32(s.dropFirst(), radix: 16) ?? 0x888888
        return Color(red: Double(n >> 16 & 255) / 255, green: Double(n >> 8 & 255) / 255, blue: Double(n & 255) / 255)
    }
}

/// Square at the top so it grows out of the notch, round at the bottom.
struct Drop: Shape {
    func path(in r: CGRect) -> Path {
        let c: CGFloat = 26
        return Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
            p.addQuadCurve(to: CGPoint(x: r.maxX - c, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - c), control: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

struct QuickView: View {
    @ObservedObject var m: QuickModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                if m.total > 0 {
                    ZStack {
                        Circle().stroke(m.color("line"), lineWidth: 5)
                        Circle().trim(from: 0, to: CGFloat(m.done) / CGFloat(m.total))
                            .stroke(m.color("accent"), style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                        Text("\(m.done)").font(.system(size: 15, weight: .semibold)).monospacedDigit()
                    }.frame(width: 42, height: 42)
                        .accessibilityElement().accessibilityLabel("\(m.done) of \(m.total) done")
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.title).font(.system(size: 16, weight: .semibold, design: .serif)).lineLimit(1)
                    Text([m.day, m.streak].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 12)).foregroundColor(m.color("muted")).lineLimit(1)
                }
                Spacer(minLength: 0)
                Button("Open") { m.open() }.buttonStyle(Pill(ink: m.color("on"), fill: m.color("accent"))).accessibilityLabel("Open Antardrashti")
            }.padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 10)

            if !m.note.isEmpty { Text(m.note).font(.system(size: 13)).padding(.horizontal, 18).padding(.bottom, 20) }
            if !m.items.isEmpty {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) { ForEach(m.items) { row($0) } }.padding(.horizontal, 18).padding(.bottom, 14)
                }.frame(height: min(CGFloat(m.items.count) * 42 + 14, m.room))
            }
        }
        .padding(.top, m.top).frame(width: 380)
        .foregroundColor(m.color("ink"))
        .background(Drop().fill(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.08), .init(color: m.color("bg"), location: 0.3)], startPoint: .top, endPoint: .bottom)))
        .overlay(Drop().stroke(m.color("line").opacity(0.7), lineWidth: 1))
    }

    func row(_ i: QuickItem) -> some View {
        HStack(spacing: 8) {
            Text(i.name).font(.system(size: 13.5, weight: .medium)).lineLimit(1).truncationMode(.tail)
            Text(i.goal).font(.system(size: 11.5)).foregroundColor(m.color("muted")).lineLimit(1).fixedSize()
            Spacer(minLength: 4)
            if i.check {
                Button { m.act(i.id, 0) } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(i.done ? m.color("accent") : .clear)
                        RoundedRectangle(cornerRadius: 8).stroke(i.done ? m.color("accent") : m.color("muted"), lineWidth: 1.2)
                        if i.done { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundColor(m.color("on")) }
                    }.frame(width: 28, height: 28).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(i.name).accessibilityValue(i.done ? "Done" : "Not done")
            } else {
                HStack(spacing: 0) {
                    step("minus", "Less \(i.name)") { m.act(i.id, -i.step) }.disabled(i.value == 0).opacity(i.value == 0 ? 0.45 : 1)
                    Text("\(i.value)").font(.system(size: 13, weight: .semibold)).monospacedDigit().frame(minWidth: 34)
                    step("plus", "More \(i.name)") { m.act(i.id, i.step) }
                }.background(RoundedRectangle(cornerRadius: 8).fill(m.color("card")))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(i.done ? m.color("accent") : m.color("line"), lineWidth: 1.2))
            }
        }.frame(height: 42)
            .overlay(alignment: .top) { Rectangle().fill(m.color("line").opacity(0.55)).frame(height: 1) }
    }

    func step(_ icon: String, _ label: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { Image(systemName: icon).font(.system(size: 11, weight: .semibold)).frame(width: 30, height: 28).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityLabel(label)
    }
}

struct Pill: ButtonStyle {
    let ink, fill: Color
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 12, weight: .semibold)).foregroundColor(ink).padding(.horizontal, 13).padding(.vertical, 6)
            .background(Capsule().fill(fill)).opacity(c.isPressed ? 0.75 : 1)
    }
}

/// Buttons work on the first click, without bringing the app forward.
final class QuickHost: NSHostingView<QuickView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class QuickPanel {
    let model = QuickModel()
    private let ask: (String, @escaping (Any?) -> Void) -> Void
    private let panel: NSPanel
    private let host: QuickHost
    private var timer: Timer?
    private var awake: NSObjectProtocol?
    private var inside = 0, outside = 0
    private var spot = NSRect.zero // where the cursor opened it
    private(set) var isOpen = false

    init(ask: @escaping (String, @escaping (Any?) -> Void) -> Void, openApp: @escaping () -> Void) {
        self.ask = ask
        host = QuickHost(rootView: QuickView(m: model))
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.contentView = host
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.isExcludedFromWindowsMenu = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.setAccessibilityLabel("Antardrashti quick panel")
        model.act = { [weak self] id, step in
            guard let key = try? JSONEncoder().encode(id) else { return }
            self?.ask("widgetAct(\(String(decoding: key, as: UTF8.self)),\(step))") { self?.show($0) }
        }
        model.open = { [weak self] in self?.close(); openApp() }
    }

    /// Checks where the cursor is a few times a second. This needs no permission, unlike watching other apps' input.
    func watch(_ on: Bool) {
        #if TESTING
        if acting { return }
        #endif
        guard on != (timer != nil) else { return }
        timer?.invalidate(); timer = nil
        if let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
        guard on else { return close() }
        awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Quick panel")
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick(NSEvent.mouseLocation, pressed: NSEvent.pressedMouseButtons != 0) }
        t.tolerance = 0.05
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// The notch, or a thin strip in the middle of the top edge on screens without one.
    static func zone(_ s: NSScreen) -> NSRect {
        let f = s.frame
        if s.safeAreaInsets.top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea, r.minX > l.maxX {
            let h = s.safeAreaInsets.top
            return NSRect(x: l.maxX, y: f.maxY - h, width: r.minX - l.maxX, height: h + 2)
        }
        return NSRect(x: f.midX - 110, y: f.maxY - 4, width: 220, height: 6)
    }

    func tick(_ p: NSPoint, pressed: Bool) {
        if isOpen {
            let near = panel.frame.insetBy(dx: -14, dy: -14).contains(p) || spot.contains(p)
            outside = near || pressed ? 0 : outside + 1
            if outside >= 4 { close() }
        } else if !pressed, let s = NSScreen.screens.first(where: { Self.zone($0).contains(p) }) {
            inside += 1
            if inside >= 2 { open(on: s) } // a short pause, so passing by doesn't open it
        } else { inside = 0 }
    }

    func open(on s: NSScreen) {
        guard !isOpen else { return }
        isOpen = true; inside = 0; outside = 0; spot = Self.zone(s)
        let bar = max(s.safeAreaInsets.top, s.frame.maxY - s.visibleFrame.maxY)
        model.room = max(200, min(s.frame.height * 0.62, 42 * 14 + 14))
        model.top = s.safeAreaInsets.top > 0 ? bar : max(bar, 10)
        ask("widgetData()") { [weak self] value in
            guard let self = self, self.isOpen else { return }
            guard let d = value as? [String: Any], d["on"] as? Bool == true else { self.isOpen = false; return }
            self.model.read(value)
            self.place(on: s)
            let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, end = self.panel.frame
            self.panel.alphaValue = 0
            if !calm { self.panel.setFrameOrigin(NSPoint(x: end.minX, y: end.minY + 24)) }
            self.panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { c in
                c.duration = calm ? 0.1 : 0.2
                c.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.panel.animator().alphaValue = 1
                if !calm { self.panel.animator().setFrame(end, display: true) }
            }
        }
    }

    private func place(on s: NSScreen) {
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        panel.setFrame(NSRect(x: s.frame.midX - size.width / 2, y: s.frame.maxY - size.height, width: size.width, height: size.height), display: true)
    }

    private func show(_ value: Any?) { model.read(value) }

    func close() {
        guard isOpen else { return }
        isOpen = false; inside = 0
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.14
            panel.animator().alphaValue = 0
        }
        let t = Timer(timeInterval: 0.18, repeats: false) { [weak self] _ in if self?.isOpen == false { self?.panel.orderOut(nil) } }
        RunLoop.main.add(t, forMode: .common)
    }

    #if TESTING
    private var acting = false
    /// Acts out a visit by the cursor, without moving the real one, and prints what happened.
    func testPicture(to url: URL) {
        guard let s = NSScreen.main else { return }
        watch(false); acting = true
        func wait(_ t: Double) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }
        let z = Self.zone(s), on = NSPoint(x: z.midX, y: z.midY), away = NSPoint(x: s.frame.minX + 40, y: s.frame.minY + 200)
        tick(on, pressed: false); tick(away, pressed: false); print("passing by opens:", isOpen)
        tick(on, pressed: true); tick(on, pressed: true); tick(on, pressed: true); print("dragging opens:", isOpen)
        tick(away, pressed: false); tick(on, pressed: false); tick(on, pressed: false); wait(0.7)
        print("hovering opens:", isOpen, "zone:", z, "panel:", panel.frame, "on screen:", panel.isVisible, "top edge:", panel.frame.maxY == s.frame.maxY)
        if let r = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: r)
            try? r.representation(using: .png, properties: [:])?.write(to: url)
        }
        if let c = model.items.first(where: { $0.check }), let n = model.items.first(where: { !$0.check }) {
            let was = model.done
            model.act(c.id, 0); wait(0.3); model.act(n.id, n.step); wait(0.3)
            print("tick:", c.value, "->", model.items.first { $0.id == c.id }!.value, "count:", n.value, "->", model.items.first { $0.id == n.id }!.value, "done:", was, "->", model.done)
        }
        tick(NSPoint(x: panel.frame.midX, y: panel.frame.midY), pressed: false); print("stays while inside:", isOpen)
        for _ in 0..<4 { tick(away, pressed: false) }
        wait(0.4); print("leaving closes:", !isOpen, "hidden:", !panel.isVisible)
    }
    #endif
}
