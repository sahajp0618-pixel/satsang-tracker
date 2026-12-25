// The quick panel: the notch comes alive when the cursor gets close, then opens into
// today's practices. The page keeps the data; this only shows it and passes on clicks.
import Cocoa
import SwiftUI

// MARK: - Motion

/// Springs after BeUI's Dynamic Island (21st.dev/@starc007): the shell settles firmly, what's inside a little more loosely.
enum Motion {
    static let shell = Animation.spring(response: 0.62, dampingFraction: 0.8)
    static let content = Animation.spring(response: 0.62, dampingFraction: 0.7)
    static let close = Animation.spring(response: 0.4, dampingFraction: 0.95)
    static let leave = Animation.easeOut(duration: 0.09)
    static let mouse = Animation.interpolatingSpring(mass: 0.3, stiffness: 200, damping: 15)
    static let press = Animation.interpolatingSpring(mass: 0.6, stiffness: 500, damping: 30)
    static let swap = Animation.interpolatingSpring(mass: 0.55, stiffness: 460, damping: 24)
    static var calm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
}

// MARK: - Shape

/// A quarter turn without a seam. A circular fillet jumps from flat to fully bent, which the eye reads as an edge.
/// Here the bend starts at zero, grows to its tightest halfway round and eases back to zero (curvature 6t(1-t)),
/// so it meets the straight sides with matching curvature. Runs from (0,0) heading right to (1,1) heading down.
enum Corner {
    static let curves: [(CGPoint, CGPoint, CGPoint)] = {
        let parts = 10, fine = 200, n = parts * fine
        func turn(_ t: Double) -> Double { .pi / 2 * t * t * (3 - 2 * t) }
        var x = 0.0, y = 0.0, points = [(0.0, 0.0)]
        for i in 0..<n {
            let a = turn((Double(i) + 0.5) / Double(n)); x += cos(a); y += sin(a)
            if (i + 1) % fine == 0 { points.append((x, y)) }
        }
        let handle = Double(fine) / 3, size = x
        return (0..<parts).map { i in
            let a = turn(Double(i) / Double(parts)), b = turn(Double(i + 1) / Double(parts)), p = points[i], q = points[i + 1]
            return (CGPoint(x: (p.0 + handle * cos(a)) / size, y: (p.1 + handle * sin(a)) / size),
                    CGPoint(x: (q.0 - handle * cos(b)) / size, y: (q.1 - handle * sin(b)) / size), CGPoint(x: q.0 / size, y: q.1 / size))
        }
    }()

    static func add(_ p: inout Path, back: Bool = false, _ at: (CGPoint) -> CGPoint) {
        if back {
            for i in curves.indices.reversed() {
                p.addCurve(to: at(i == 0 ? .zero : curves[i - 1].2), control1: at(curves[i].1), control2: at(curves[i].0))
            }
        } else { for c in curves { p.addCurve(to: at(c.2), control1: at(c.0), control2: at(c.1)) } }
    }
}

/// Hangs from the top edge, flaring into it on both sides, with seamless corners below.
struct Island: Shape {
    var width, height, flare, corner, lean: CGFloat
    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>> {
        get { .init(.init(width, height), .init(flare, .init(corner, lean))) }
        set { width = newValue.first.first; height = newValue.first.second; flare = newValue.second.first; corner = newValue.second.second.first; lean = newValue.second.second.second }
    }
    func path(in r: CGRect) -> Path {
        let h = max(0, height), w = max(0, width), f = max(0, min(flare, h / 2)), b = max(0, min(corner, h - f, w / 2)), mid = r.midX + lean, l = mid - w / 2, t = r.minY
        return Path { p in
            guard h > 0.5, w > 0.5 else { return }
            let top = { (u: CGPoint) in CGPoint(x: l - f + f * u.x, y: t + f * u.y) }
            let low = { (u: CGPoint) in CGPoint(x: l + b * u.y, y: t + h - b + b * u.x) }
            func flip(_ q: CGPoint) -> CGPoint { CGPoint(x: 2 * mid - q.x, y: q.y) }
            p.move(to: top(.zero))
            Corner.add(&p, top)
            p.addLine(to: low(.zero)); Corner.add(&p, low)
            p.addLine(to: flip(low(CGPoint(x: 1, y: 1)))); Corner.add(&p, back: true) { flip(low($0)) }
            p.addLine(to: flip(top(CGPoint(x: 1, y: 1)))); Corner.add(&p, back: true) { flip(top($0)) }
            p.closeSubpath()
        }
    }
}

// MARK: - Data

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
    @Published var notch = CGSize(width: 185, height: 32) // zero height on screens without one
    @Published var bar: CGFloat = 36
    @Published var room: CGFloat = 480 // the list scrolls when it needs more than this
    @Published var open = false
    @Published var near: CGFloat = 0 // 0 far away, 1 touching
    @Published var lean: CGFloat = 0
    @Published var bump: CGFloat = 0
    @Published var window: CGFloat = 600
    var up = true // which way a changing number rolls
    var act: (String, Int) -> Void = { _, _ in }
    var openApp: () -> Void = {}

    static let row: CGFloat = 46
    var columns: Int { items.count > 4 ? 2 : 1 }
    var perColumn: Int { (items.count + columns - 1) / columns }
    var listHeight: CGFloat { min(CGFloat(perColumn) * Self.row, room) }
    var size: CGSize { // when open
        CGSize(width: columns == 2 ? 580 : 420, height: bar + 44 + (items.isEmpty ? 34 : listHeight) + 18)
    }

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

// MARK: - View

/// Arrives out of focus, a little small and high, and springs into place; leaves quickly.
struct Arrive: ViewModifier {
    let on: Bool, order: Int
    func body(content: Content) -> some View {
        let calm = Motion.calm
        content.opacity(on ? 1 : 0).scaleEffect(on || calm ? 1 : 0.9, anchor: .top).offset(y: on || calm ? 0 : -8).blur(radius: on || calm ? 0 : 5)
            .animation(calm ? .easeOut(duration: 0.15) : on ? Motion.content.delay(0.04 + Double(order) * 0.022) : Motion.leave, value: on)
    }
}

struct QuickView: View {
    @ObservedObject var m: QuickModel

    var shape: Island {
        let n = m.near, b = m.bump
        if m.open { return Island(width: m.size.width + 8 * b, height: m.size.height + 6 * b, flare: 26, corner: 54, lean: 0) }
        if m.notch.height > 0 { return Island(width: m.notch.width + 20 * n, height: m.notch.height + 9 * n, flare: 8 * n, corner: 14 + 6 * n, lean: m.lean) }
        return Island(width: 130 + 50 * n, height: 13 * n, flare: 5 * n, corner: 9 * n, lean: m.lean)
    }

    var body: some View {
        // Black where it meets the notch, warming into the palette with a faint lit edge below.
        let end = UnitPoint(x: 0.5, y: m.size.height / max(1, m.window))
        ZStack(alignment: .top) {
            shape.fill(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.35), .init(color: m.open ? m.color("bg") : .black, location: 1)], startPoint: .top, endPoint: end))
                .overlay(shape.stroke(LinearGradient(stops: [.init(color: .clear, location: 0.2), .init(color: .white.opacity(m.open ? 0.2 : 0), location: 1)], startPoint: .top, endPoint: end), lineWidth: 1))
                .shadow(color: .black.opacity(m.open ? 0.5 : 0), radius: 24, y: 10)
            content.frame(width: m.size.width, height: m.size.height, alignment: .top).mask(alignment: .top) {
                shape.frame(width: m.size.width + 60, height: m.size.height + 20)
            }.allowsHitTesting(m.open)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundColor(m.color("ink")).environment(\.colorScheme, .dark)
    }

    var content: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) { // either side of the notch
                if m.total > 0 {
                    ZStack {
                        Circle().stroke(m.color("line"), lineWidth: 3)
                        Circle().trim(from: 0, to: CGFloat(m.done) / CGFloat(m.total))
                            .stroke(m.color("accent"), style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                    }.frame(width: 17, height: 17).scaleEffect(1 + 0.18 * m.bump)
                    HStack(spacing: 4) {
                        Ticker(value: m.done, up: m.up)
                        Text(m.done == m.total ? "of \(m.total), all done" : "of \(m.total)").foregroundColor(m.color("muted"))
                    }.font(.system(size: 12.5, weight: .semibold)).accessibilityElement(children: .combine)
                }
                Spacer(minLength: m.notch.width)
                Button("Open") { m.openApp() }.buttonStyle(Pill(ink: m.color("on"), fill: m.color("accent"))).accessibilityLabel("Open Antardrashti")
            }.padding(.horizontal, 26).frame(height: m.bar).modifier(Arrive(on: m.open, order: 0))

            HStack(alignment: .firstTextBaseline) {
                Text(m.title).font(.system(size: 18, weight: .semibold, design: .serif)).lineLimit(1)
                Spacer(minLength: 12)
                Text([m.day, m.streak].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 12)).foregroundColor(m.color("muted")).lineLimit(1).fixedSize()
            }.padding(.horizontal, 26).frame(height: 44).modifier(Arrive(on: m.open, order: 1))

            if m.items.isEmpty {
                Text(m.note).font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 26).modifier(Arrive(on: m.open, order: 2))
            } else {
                ScrollView(showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(0..<m.columns, id: \.self) { c in
                            VStack(spacing: 0) {
                                ForEach(Array(m.items.enumerated()).filter { $0.offset / max(1, m.perColumn) == c }, id: \.element.id) { n, item in
                                    Row(m: m, i: item).modifier(Arrive(on: m.open, order: 2 + n % m.perColumn + c))
                                }
                            }.frame(maxWidth: .infinity)
                        }
                    }.padding(.horizontal, 16)
                }.frame(height: m.listHeight)
            }
        }
    }
}

struct Row: View {
    @ObservedObject var m: QuickModel
    let i: QuickItem
    @State private var over = false

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(i.name).font(.system(size: 13.5, weight: .medium)).lineLimit(1).truncationMode(.tail)
                if !i.goal.isEmpty { Text(i.goal).font(.system(size: 11)).foregroundColor(m.color("muted")).lineLimit(1) }
            }
            Spacer(minLength: 4)
            if i.check {
                Tick(on: i.done, accent: m.color("accent"), ink: m.color("on"), edge: m.color("muted"))
            } else {
                HStack(spacing: 0) {
                    step("minus", "Less \(i.name)") { m.act(i.id, -i.step) }.disabled(i.value == 0).opacity(i.value == 0 ? 0.4 : 1)
                    Ticker(value: i.value, up: m.up).font(.system(size: 13, weight: .semibold)).frame(minWidth: 32)
                    step("plus", "More \(i.name)") { m.act(i.id, i.step) }
                }.background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.white.opacity(0.07)))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(i.done ? m.color("accent") : .white.opacity(0.1), lineWidth: 1.3))
            }
        }.padding(.horizontal, 10).frame(height: QuickModel.row - 4)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(over ? 0.06 : 0)))
            .contentShape(Rectangle())
            .onTapGesture { if i.check { m.act(i.id, 0) } }
            .onHover { h in withAnimation(.easeOut(duration: 0.14)) { over = h } }
            .help(i.name).padding(.vertical, 2)
            .modifier(CheckLabel(i: i) { m.act(i.id, 0) })
    }

    func step(_ icon: String, _ label: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { Image(systemName: icon).font(.system(size: 11, weight: .bold)).frame(width: 30, height: 28).contentShape(Rectangle()) }
            .buttonStyle(Squish()).accessibilityLabel(label)
    }
}

/// VoiceOver reads a whole tick row as one checkbox.
struct CheckLabel: ViewModifier {
    let i: QuickItem, go: () -> Void
    func body(content: Content) -> some View {
        if i.check {
            content.accessibilityElement(children: .ignore).accessibilityLabel(i.name).accessibilityValue(i.done ? "Done" : "Not done").accessibilityAddTraits(.isButton).accessibilityAction { go() }
        } else { content }
    }
}

/// The box fills from its middle and the check draws itself.
struct Tick: View {
    let on: Bool, accent, ink, edge: Color
    var body: some View {
        let box = RoundedRectangle(cornerRadius: 9, style: .continuous)
        ZStack {
            box.strokeBorder(edge.opacity(on ? 0 : 0.8), lineWidth: 1.4)
            box.fill(accent).scaleEffect(on ? 1 : 0.3).opacity(on ? 1 : 0)
            Path { p in p.move(to: CGPoint(x: 8, y: 14.5)); p.addLine(to: CGPoint(x: 12.3, y: 18.8)); p.addLine(to: CGPoint(x: 20.2, y: 9.8)) }
                .trim(from: 0, to: on ? 1 : 0).stroke(ink, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                .animation(Motion.calm ? nil : .easeOut(duration: on ? 0.22 : 0.08).delay(on ? 0.07 : 0), value: on)
        }.frame(width: 28, height: 28)
    }
}

/// Old number rolls out, new one rolls in, in the direction it changed.
struct Ticker: View {
    let value: Int, up: Bool
    var body: some View {
        let d: CGFloat = Motion.calm ? 0 : up ? 11 : -11
        ZStack {
            Text("\(value)").monospacedDigit().fixedSize().id(value)
                .transition(.asymmetric(insertion: .offset(y: d).combined(with: .opacity), removal: .offset(y: -d).combined(with: .opacity)))
        }.clipped()
    }
}

struct Squish: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.scaleEffect(c.isPressed && !Motion.calm ? 0.78 : 1).opacity(c.isPressed ? 0.7 : 1).animation(Motion.press, value: c.isPressed)
    }
}

struct Pill: ButtonStyle {
    let ink, fill: Color
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 12, weight: .semibold)).foregroundColor(ink).padding(.horizontal, 13).padding(.vertical, 5)
            .background(Capsule().fill(fill)).scaleEffect(c.isPressed && !Motion.calm ? 0.93 : 1).animation(Motion.press, value: c.isPressed)
    }
}

/// Buttons work on the first click, without bringing the app forward.
final class QuickHost: NSHostingView<QuickView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - Panel

final class QuickPanel {
    let model = QuickModel()
    private let ask: (String, @escaping (Any?) -> Void) -> Void
    private let panel: NSPanel
    private let host: QuickHost
    private var timer: Timer?
    private var fast = false
    private var awake: NSObjectProtocol?
    private var since: Date? // when the cursor came onto the notch, or left the open panel
    private var hide: Timer?
    private var screen: NSScreen?
    private var opening = false
    private(set) var isOpen = false

    init(ask: @escaping (String, @escaping (Any?) -> Void) -> Void, openApp: @escaping () -> Void) {
        self.ask = ask
        host = QuickHost(rootView: QuickView(m: model))
        host.sizingOptions = []
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.contentView = host
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false // the shape casts its own
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.isExcludedFromWindowsMenu = true
        panel.ignoresMouseEvents = true // until it's open and the cursor is on it, clicks reach whatever is behind
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.setAccessibilityLabel("Antardrashti quick panel")
        model.act = { [weak self] id, step in self?.act(id, step) }
        model.openApp = { [weak self] in self?.close(); openApp() }
    }

    /// Checks where the cursor is, more often once it's close. This needs no permission, unlike watching other apps' input.
    func watch(_ on: Bool) {
        #if TESTING
        if acting { return }
        #endif
        guard on != (timer != nil) else { return }
        timer?.invalidate(); timer = nil
        if let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
        guard on else { close(); return approach(0, 0) }
        awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Quick panel")
        pace(false)
    }

    private func pace(_ quick: Bool) {
        timer?.invalidate(); fast = quick
        let t = Timer(timeInterval: quick ? 1.0 / 60 : 0.1, repeats: true) { [weak self] _ in self?.tick(NSEvent.mouseLocation, pressed: NSEvent.pressedMouseButtons != 0) }
        t.tolerance = quick ? 0 : 0.04
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// The notch, or a thin strip in the middle of the top edge on screens without one.
    static func zone(_ s: NSScreen) -> NSRect {
        let f = s.frame
        if let w = notch(s) { return NSRect(x: f.midX - w.width / 2, y: f.maxY - w.height, width: w.width, height: w.height + 2) }
        return NSRect(x: f.midX - 90, y: f.maxY - 4, width: 180, height: 6)
    }

    static func notch(_ s: NSScreen) -> CGSize? {
        guard s.safeAreaInsets.top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea, r.minX > l.maxX else { return nil }
        return CGSize(width: r.minX - l.maxX, height: s.safeAreaInsets.top)
    }

    private var body: NSRect { // the open island, in screen coordinates
        guard let f = screen?.frame else { return .zero }
        return NSRect(x: f.midX - model.size.width / 2, y: f.maxY - model.size.height, width: model.size.width, height: model.size.height + 2)
    }

    func tick(_ p: NSPoint, pressed: Bool) {
        if isOpen {
            panel.ignoresMouseEvents = !body.contains(p)
            if pressed || body.insetBy(dx: -16, dy: -16).contains(p) { since = nil; return }
            if since == nil { since = Date() }
            if Date().timeIntervalSince(since!) > 0.28 { close() }
            return
        }
        guard !pressed, let s = NSScreen.screens.first(where: { $0.frame.insetBy(dx: 0, dy: -2).contains(p) }) else { since = nil; return approach(0, 0) }
        let z = Self.zone(s), reach: CGFloat = Self.notch(s) == nil ? 28 : 64
        let d = hypot(max(z.minX - p.x, 0, p.x - z.maxX), max(z.minY - p.y, 0))
        guard d < reach else { since = nil; return approach(0, 0) }
        if screen != s || !panel.isVisible { place(on: s) }
        let n = 1 - d / reach
        approach(n * n * (3 - 2 * n), max(-1, min(1, (p.x - z.midX) / (z.width / 2 + reach))) * 5 * n)
        if d == 0 { // a short pause, so passing by doesn't open it
            if since == nil { since = Date() }
            if Date().timeIntervalSince(since!) > 0.09 { open() }
        } else { since = nil }
    }

    /// The notch swells and leans toward a cursor that's getting close.
    private func approach(_ near: CGFloat, _ lean: CGFloat) {
        if timer != nil, fast != (near > 0) { pace(near > 0) }
        guard near != model.near || lean != model.lean else { return }
        if Motion.calm { return }
        withAnimation(near == 0 ? Motion.close : Motion.mouse) { model.near = near; model.lean = lean }
        if near == 0 { hideSoon() }
    }

    private func place(on s: NSScreen) {
        screen = s
        let notch = Self.notch(s)
        model.notch = notch ?? CGSize(width: 0, height: 0)
        model.bar = max(notch?.height ?? 0, 36)
        model.room = max(QuickModel.row * 3, min(s.frame.height * 0.55, QuickModel.row * 9))
        hide?.invalidate()
        let w: CGFloat = 700, h = model.bar + 62 + model.room + 70
        model.window = h
        panel.setFrame(NSRect(x: s.frame.midX - w / 2, y: s.frame.maxY - h, width: w, height: h), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
    }

    func open() {
        guard !isOpen, !opening else { return }
        opening = true; since = nil
        ask("widgetData()") { [weak self] value in
            guard let self = self, self.opening else { return }
            self.opening = false
            guard let d = value as? [String: Any], d["on"] as? Bool == true else { return }
            self.hide?.invalidate()
            self.model.read(value)
            if !self.panel.isVisible, let s = self.screen ?? NSScreen.main { self.place(on: s) }
            self.isOpen = true
            if self.timer != nil { self.pace(true) }
            withAnimation(Motion.calm ? .easeOut(duration: 0.12) : Motion.shell) { self.model.open = true; self.model.near = 0; self.model.lean = 0 }
        }
    }

    private func act(_ id: String, _ step: Int) {
        guard let key = try? JSONEncoder().encode(id) else { return }
        ask("widgetAct(\(String(decoding: key, as: UTF8.self)),\(step))") { [weak self] value in
            guard let self = self else { return }
            let was = self.model.items.first { $0.id == id }, all = self.model.done
            self.model.up = step > 0 || (step == 0 && was?.done == false)
            withAnimation(Motion.calm ? .easeOut(duration: 0.12) : Motion.swap) { self.model.read(value) }
            // Finishing something nudges the whole island; finishing everything nudges it harder. Trackpads feel it too.
            guard self.model.done > all else { return }
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
            if Motion.calm { return }
            withAnimation(Motion.press) { self.model.bump = self.model.done == self.model.total ? 2 : 1 }
            let t = Timer(timeInterval: 0.09, repeats: false) { [weak self] _ in withAnimation(Motion.swap) { self?.model.bump = 0 } }
            RunLoop.main.add(t, forMode: .common)
        }
    }

    func close() {
        opening = false
        guard isOpen else { return }
        isOpen = false; since = nil
        panel.ignoresMouseEvents = true
        withAnimation(Motion.calm ? .easeOut(duration: 0.1) : Motion.close) { model.open = false; model.bump = 0 }
        if timer != nil { pace(false) }
        hideSoon()
    }

    private func hideSoon() {
        hide?.invalidate()
        let t = Timer(timeInterval: 0.6, repeats: false) { [weak self] _ in if let s = self, !s.isOpen, s.model.near == 0 { s.panel.orderOut(nil) } }
        RunLoop.main.add(t, forMode: .common)
        hide = t
    }

    #if TESTING
    private var acting = false
    /// Acts out a visit by the cursor, without moving the real one. Prints what happened and saves frames of the motion.
    func testPicture(to url: URL) {
        guard let s = NSScreen.main else { return }
        watch(false); acting = true
        let start = Date(); var shots = 0
        func wait(_ t: Double) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }
        func shot(_ name: String) {
            guard let r = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
            host.cacheDisplay(in: host.bounds, to: r); shots += 1
            try? r.representation(using: .png, properties: [:])?.write(to: url.deletingLastPathComponent().appendingPathComponent(name))
        }
        let z = Self.zone(s), on = NSPoint(x: z.midX, y: z.midY), away = NSPoint(x: s.frame.minX + 40, y: s.frame.minY + 200)
        func hold(_ p: NSPoint, _ t: Double, pressed: Bool = false) { let e = Date().addingTimeInterval(t); while Date() < e { tick(p, pressed: pressed); wait(0.016) } }
        hold(NSPoint(x: z.midX - 40, y: z.minY - 30), 0.4); print("getting close swells:", model.near > 0.2, "leans:", model.lean < 0, "opens:", isOpen, "blocks clicks:", !panel.ignoresMouseEvents); shot("f0.png")
        hold(on, 0.05); hold(away, 0.1); print("passing by opens:", isOpen)
        hold(on, 0.3, pressed: true); print("dragging opens:", isOpen)
        hold(away, 0.8); print("far away hides:", !panel.isVisible)
        while !isOpen, Date().timeIntervalSince(start) < 8 { hold(on, 0.02) }
        for (n, t) in [0.05, 0.07, 0.09, 0.13].enumerated() { hold(on, t); shot("f\(n + 1).png") }
        hold(on, 1); shot("panel.png")
        print("hovering opens:", isOpen, "island:", body, "within panel:", panel.frame.contains(body.insetBy(dx: 0, dy: 2).offsetBy(dx: 0, dy: -2)), "takes clicks:", !panel.ignoresMouseEvents)
        if let c = model.items.first(where: { $0.check }), let n = model.items.first(where: { !$0.check }) {
            let was = model.done
            model.act(c.id, 0); hold(on, 0.12); shot("f5.png"); hold(on, 0.4); model.act(n.id, n.step); hold(on, 0.09); shot("f6.png"); hold(on, 0.5)
            print("tick:", c.value, "->", model.items.first { $0.id == c.id }!.value, "count:", n.value, "->", model.items.first { $0.id == n.id }!.value, "done:", was, "->", model.done, "settled:", model.bump == 0)
        }
        hold(NSPoint(x: body.midX, y: body.minY + 20), 0.5); print("stays while inside:", isOpen, "beside it, clicks pass:", { tick(NSPoint(x: body.maxX + 8, y: body.midY), pressed: false); return panel.ignoresMouseEvents }())
        hold(away, 0.36); shot("f7.png")
        hold(away, 1); print("leaving closes:", !isOpen, "hidden:", !panel.isVisible)
    }
    #endif
}
