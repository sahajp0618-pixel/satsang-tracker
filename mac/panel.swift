// The quick panel: a small sign of today's progress rests beside the notch. The notch comes
// alive when the cursor gets close, then opens into today's practices on a sheet of Liquid Glass. The page keeps the data; this only shows it and passes on clicks.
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
    // The glass bubble: its front edge runs ahead and its back edge catches up, so it stretches as it travels.
    static let lead = Animation.spring(response: 0.24, dampingFraction: 0.74)
    static let trail = Animation.spring(response: 0.42, dampingFraction: 0.68)
    static let wobble = Animation.spring(response: 0.38, dampingFraction: 0.48)
    /// Real Liquid Glass, unless the Mac is too old for it or the person asked for less transparency or more contrast.
    static var glass: Bool {
        guard #available(macOS 26.0, *) else { return false }
        return !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency && !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }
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
    @Published var rest = false // a small version stays beside the notch
    static let ear: CGFloat = 40
    static let tab = CGSize(width: 104, height: 22) // the resting version on screens without a notch
    @Published var near: CGFloat = 0 // 0 far away, 1 touching
    @Published var lean: CGFloat = 0
    @Published var bump: CGFloat = 0
    @Published var window: CGFloat = 600
    @Published var lock = "" // "on" while the app waits for the PIN, "off" once it was entered, empty without a PIN
    @Published var update = false // a newer version is waiting
    @Published var loose: CGFloat = 0 // 1 while the cursor is just outside the open panel
    @Published var bubble = CGRect.zero // the glass bubble under the cursor, within the list
    @Published var bubbleOn = false
    @Published var slack: CGFloat = 0 // 1 when the bubble is let go or pressed
    @Published var hot: String?
    var ahead = CGVector.zero // which way the bubble is travelling
    private var drop: Timer?
    var up = true // which way a changing number rolls
    var act: (String, Int) -> Void = { _, _ in }
    var openApp: () -> Void = {}
    var lockApp: () -> Void = {}
    var unlock: () -> Void = {}
    var keyboard: () -> Void = {}
    @Published var pin = "" // what's being typed; cleared after every try and whenever the panel closes
    @Published var wrong = ""
    @Published var shake: CGFloat = 0

    static let row: CGFloat = 46
    var columns: Int { items.count > 4 ? 2 : 1 }
    var perColumn: Int { (items.count + columns - 1) / columns }
    var listHeight: CGFloat { min(CGFloat(perColumn) * Self.row, room) }
    var size: CGSize { // when open
        CGSize(width: columns == 2 ? 580 : 480, height: bar + 44 + (lock == "on" ? 78 : items.isEmpty ? 34 : listHeight) + 18)
    }

    var listWidth: CGFloat { size.width - 32 }

    /// The bubble follows the cursor from row to row. Slipping off for a moment only loosens it; coming back catches it again.
    func hover(_ p: CGPoint?) {
        let wide = (listWidth - 12 * CGFloat(columns - 1)) / CGFloat(columns)
        var at: Int?
        if let p = p, p.x >= 0, p.y >= 0 {
            let c = Int(p.x / (wide + 12)), r = Int(p.y / Self.row), n = c * perColumn + r
            if c < columns, r < perColumn, p.x - CGFloat(c) * (wide + 12) <= wide, n < items.count { at = n }
        }
        guard let n = at else {
            guard bubbleOn, drop == nil else { return }
            withAnimation(Motion.calm ? nil : Motion.mouse) { slack = 1 }
            let t = Timer(timeInterval: 0.26, repeats: false) { [weak self] _ in self?.letGo() }
            RunLoop.main.add(t, forMode: .common); drop = t
            return
        }
        drop?.invalidate(); drop = nil
        if slack != 0 { withAnimation(Motion.calm ? nil : Motion.wobble) { slack = 0 } }
        if hot != items[n].id { withAnimation(Motion.calm ? nil : Motion.lead) { hot = items[n].id } }
        let to = CGRect(x: CGFloat(n / perColumn) * (wide + 12), y: CGFloat(n % perColumn) * Self.row + 2, width: wide, height: Self.row - 4)
        if !bubbleOn {
            var still = Transaction(); still.disablesAnimations = true
            withTransaction(still) { bubble = to }
            withAnimation(Motion.calm ? .easeOut(duration: 0.1) : Motion.wobble) { bubbleOn = true }
        } else if to != bubble {
            ahead = CGVector(dx: to.minX - bubble.minX, dy: to.minY - bubble.minY)
            bubble = to
        }
    }

    func letGo() {
        drop?.invalidate(); drop = nil
        withAnimation(Motion.calm ? .easeOut(duration: 0.1) : Motion.close) { bubbleOn = false; hot = nil; slack = 0 }
    }

    /// A press squeezes the bubble and lets it spring back.
    func squeeze() {
        guard !Motion.calm else { return }
        withAnimation(Motion.press) { slack = 1.4 }
        let t = Timer(timeInterval: 0.09, repeats: false) { [weak self] _ in withAnimation(Motion.wobble) { self?.slack = 0 } }
        RunLoop.main.add(t, forMode: .common)
    }

    func color(_ name: String) -> Color { look[name] ?? .gray }

    func read(_ value: Any?) {
        guard let d = value as? [String: Any] else { return }
        func text(_ v: Any?) -> String { v as? String ?? "" }
        func number(_ v: Any?) -> Int { Int(min(max((v as? NSNumber)?.doubleValue ?? 0, -1e9), 1e9)) }
        title = text(d["title"]); day = text(d["day"]); streak = text(d["streak"]); note = text(d["note"]); lock = text(d["lock"])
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
        if m.open { return Island(width: m.size.width + 8 * b - 12 * m.loose, height: m.size.height + 6 * b - 7 * m.loose, flare: 26, corner: 54, lean: 0) }
        let r: CGFloat = m.rest ? 1 : 0
        if m.notch.height > 0 { return Island(width: m.notch.width + 2 * QuickModel.ear * r + 20 * n, height: m.notch.height + 9 * n, flare: 6 * r + 6 * n, corner: 14 + 6 * n, lean: m.lean) }
        return Island(width: QuickModel.tab.width + 40 * n, height: QuickModel.tab.height * r + 13 * n, flare: 6 * r + 5 * n, corner: 13 * r + 9 * n, lean: m.lean)
    }

    var body: some View {
        // Black where it meets the notch, warming into the palette with a faint lit edge below.
        let end = UnitPoint(x: 0.5, y: m.size.height / max(1, m.window))
        ZStack(alignment: .top) {
            if Motion.glass, m.open { Sheet(shape: shape).transition(.opacity) }
            shape.fill(LinearGradient(stops: Motion.glass && m.open
                    ? [.init(color: .black.opacity(0.9), location: 0), .init(color: .black.opacity(0.56), location: 0.32), .init(color: m.color("bg").opacity(0.54), location: 1)]
                    : [.init(color: .black, location: 0), .init(color: .black, location: 0.35), .init(color: m.open ? m.color("bg") : .black, location: 1)], startPoint: .top, endPoint: end))
                .overlay(shape.stroke(LinearGradient(stops: [.init(color: .clear, location: 0.2), .init(color: .white.opacity(m.open ? (Motion.glass ? 0.42 : 0.2) : 0), location: 1)], startPoint: .top, endPoint: end), lineWidth: 1))
                .shadow(color: .black.opacity(m.open && !Motion.glass ? 0.5 : 0), radius: 24, y: 10)
            content.frame(width: m.size.width, height: m.size.height, alignment: .top).mask(alignment: .top) {
                shape.frame(width: m.size.width + 60, height: m.size.height + 20)
            }.allowsHitTesting(m.open)
            resting.opacity(m.rest && !m.open ? 1 : 0).blur(radius: m.open && !Motion.calm ? 4 : 0).offset(x: m.lean, y: 3 * m.near).allowsHitTesting(false).accessibilityHidden(m.open || !m.rest)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundColor(m.color("ink")).environment(\.colorScheme, .dark)
    }

    var resting: some View {
        let bare = m.notch.height == 0
        return HStack(spacing: 0) {
            ZStack {
                if m.total > 0 {
                    Circle().stroke(Color.white.opacity(0.22), lineWidth: 2.6)
                    Circle().trim(from: 0, to: CGFloat(m.done) / CGFloat(m.total)).stroke(m.color("accent"), style: StrokeStyle(lineWidth: 2.6, lineCap: .round)).rotationEffect(.degrees(-90))
                } else { Image(systemName: "lock.fill").font(.system(size: 11, weight: .semibold)).foregroundColor(m.color("accent")) }
            }.frame(width: 14, height: 14).frame(width: QuickModel.ear)
            Spacer(minLength: 0)
            Text(m.total > 0 ? "\(m.done)/\(m.total)" : "").font(.system(size: 11.5, weight: .semibold)).monospacedDigit().foregroundColor(.white).fixedSize().frame(width: QuickModel.ear + (bare ? 8 : 0))
        }.frame(width: bare ? QuickModel.tab.width : m.notch.width + 2 * QuickModel.ear, height: bare ? QuickModel.tab.height : m.notch.height)
            .accessibilityElement(children: .ignore).accessibilityLabel(m.total > 0 ? "Antardrashti, \(m.done) of \(m.total) done today" : "Antardrashti")
    }

    var content: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) { // either side of the notch
                if m.total > 0 {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.24), lineWidth: 3)
                        Circle().trim(from: 0, to: CGFloat(m.done) / CGFloat(m.total))
                            .stroke(m.color("accent"), style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                    }.frame(width: 17, height: 17).scaleEffect(1 + 0.18 * m.bump)
                    HStack(spacing: 4) {
                        Ticker(value: m.done, up: m.up)
                        Text(m.done == m.total ? "of \(m.total), all done" : "of \(m.total)").foregroundColor(m.color("muted"))
                    }.font(.system(size: 12.5, weight: .semibold)).accessibilityElement(children: .combine)
                }
                Spacer(minLength: m.notch.width)
                if m.lock == "off" {
                    Button { m.lockApp() } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "lock.fill").font(.system(size: 10.5, weight: .semibold))
                            if m.columns == 2 { Text("Lock") } // the narrow panel has room for the icon only
                        }.fixedSize()
                    }.buttonStyle(Pill(ink: m.color("ink"), fill: .white.opacity(0.16), side: m.columns == 2 ? 11 : 9)).help("Lock Antardrashti").accessibilityLabel("Lock Antardrashti")
                }
                Button(m.update ? "Update" : "Open") { m.openApp() }.buttonStyle(Pill(ink: m.color(m.lock == "on" ? "ink" : "on"), fill: m.lock == "on" ? .white.opacity(0.16) : m.color("accent"))).accessibilityLabel(m.update ? "Open Antardrashti to update it" : "Open Antardrashti")
            }.padding(.horizontal, 26).frame(height: m.bar).modifier(Arrive(on: m.open, order: 0))

            HStack(alignment: .firstTextBaseline) {
                Text(m.title).font(.system(size: 18, weight: .semibold, design: .serif)).lineLimit(1)
                Spacer(minLength: 12)
                Text([m.day, m.streak].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 12)).foregroundColor(m.color("muted")).lineLimit(1).fixedSize()
            }.padding(.horizontal, 26).frame(height: 44).modifier(Arrive(on: m.open, order: 1))

            if m.lock == "on" {
                PinBox(m: m).padding(.horizontal, 26).modifier(Arrive(on: m.open, order: 2))
            } else if m.items.isEmpty {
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
                    }.background(alignment: .topLeading) { Bubble(m: m) }
                        .contentShape(Rectangle())
                        .onContinuousHover { if case .active(let p) = $0 { m.hover(p) } else { m.hover(nil) } }
                        .padding(.horizontal, 16)
                }.frame(height: m.listHeight)
            }
        }
    }
}

/// The panel's own sheet of glass, with a shadow that falls only outside it.
struct Sheet: View {
    let shape: Island
    var body: some View {
        if #available(macOS 26.0, *) {
            ZStack {
                shape.fill(.black).shadow(color: .black.opacity(0.45), radius: 22, y: 10).overlay(shape.fill(.black).blendMode(.destinationOut)).compositingGroup()
                Color.clear.glassEffect(.regular, in: shape)
            }
        }
    }
}

struct Side: ViewModifier, Animatable { // a padding that can spring on its own
    let side: SwiftUI.Edge.Set
    var size: CGFloat
    var animatableData: CGFloat { get { size } set { size = newValue } }
    func body(content: Content) -> some View { content.padding(side, max(0, size)) }
}

/// A glass bubble that slides under the row the cursor is on. Each edge has its own spring.
struct Bubble: View {
    @ObservedObject var m: QuickModel

    var body: some View {
        let b = m.bubble, calm = Motion.calm, right = m.ahead.dx > 0, down = m.ahead.dy > 0
        let tall = CGFloat(m.perColumn) * QuickModel.row
        let lead = calm ? nil : Motion.lead, trail = calm ? nil : Motion.trail
        glass.scaleEffect(x: m.bubbleOn || calm ? 1 - 0.025 * m.slack : 0.9, y: m.bubbleOn || calm ? 1 - 0.09 * m.slack : 0.7).opacity(m.bubbleOn ? 1 : 0)
            .modifier(Side(side: .leading, size: b.minX)).animation(right ? trail : lead, value: b.minX)
            .modifier(Side(side: .trailing, size: m.listWidth - b.maxX)).animation(right ? lead : trail, value: b.maxX)
            .modifier(Side(side: .top, size: b.minY)).animation(down ? trail : lead, value: b.minY)
            .modifier(Side(side: .bottom, size: tall - b.maxY)).animation(down ? lead : trail, value: b.maxY)
            .frame(width: m.listWidth, height: tall)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    @ViewBuilder var glass: some View {
        let s = RoundedRectangle(cornerRadius: 17, style: .continuous)
        if #available(macOS 26.0, *), Motion.glass {
            Color.clear.glassEffect(.clear, in: s)
                .overlay(s.fill(LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.04), .white.opacity(0.1)], startPoint: .top, endPoint: .bottom)))
                .overlay(s.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.75), location: 0), .init(color: .white.opacity(0.14), location: 0.4), .init(color: .white.opacity(0.1), location: 0.65), .init(color: .white.opacity(0.5), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        } else {
            s.fill(.white.opacity(0.09)).overlay(s.strokeBorder(.white.opacity(0.14), lineWidth: 1))
        }
    }
}

/// Types the PIN right in the panel. Clicking the field is what brings the keyboard here, so just passing over never takes it from another app.
struct PinBox: View {
    @ObservedObject var m: QuickModel
    @FocusState private var typing: Bool

    var body: some View {
        let s = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                SecureField("", text: $m.pin, prompt: Text("PIN").foregroundColor(m.color("muted"))).textFieldStyle(.plain).font(.system(size: 15, weight: .medium)).focused($typing)
                    .onSubmit { m.unlock() }.accessibilityLabel("PIN")
                    .padding(.horizontal, 13).frame(height: 36)
                    .background(s.fill(.black.opacity(0.28))).overlay(s.strokeBorder(typing ? m.color("accent") : .white.opacity(0.22), lineWidth: typing ? 1.6 : 1))
                    .contentShape(Rectangle()).onTapGesture { m.keyboard(); typing = true }
                Button("Unlock") { if m.pin.isEmpty { m.keyboard(); typing = true } else { m.unlock() } }.buttonStyle(Pill(ink: m.color("on"), fill: m.color("accent"), tall: 10))
            }.offset(x: m.shake)
            Text(m.wrong.isEmpty ? m.note : m.wrong).font(.system(size: 12)).foregroundColor(m.color(m.wrong.isEmpty ? "muted" : "ink")).lineLimit(1)
        }.onChange(of: m.open) { if !$0 { typing = false } }
            .onChange(of: typing) { if $0 { m.keyboard() } }
            .onChange(of: m.wrong) { if !$0.isEmpty { typing = true } }
    }
}

struct Row: View {
    @ObservedObject var m: QuickModel
    let i: QuickItem

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(i.name).font(.system(size: 13.5, weight: .medium)).lineLimit(1).truncationMode(.tail)
                if !i.goal.isEmpty { Text(i.goal).font(.system(size: 11)).foregroundColor(m.color(m.hot == i.id ? "ink" : "muted")).lineLimit(1) }
            }.offset(x: m.hot == i.id && !Motion.calm ? 3 : 0)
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
            .contentShape(Rectangle())
            .onTapGesture { if i.check { m.act(i.id, 0) } }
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
    var side: CGFloat = 13
    var tall: CGFloat = 5
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 12, weight: .semibold)).foregroundColor(ink).lineLimit(1).fixedSize().padding(.horizontal, side).padding(.vertical, tall)
            .background(Capsule().fill(fill)).scaleEffect(c.isPressed && !Motion.calm ? 0.93 : 1).animation(Motion.press, value: c.isPressed)
    }
}

/// Buttons work on the first click, without bringing the app forward.
final class QuickHost: NSHostingView<QuickView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Takes the keyboard only while there's a PIN to type.
final class KeyPanel: NSPanel {
    var typing: () -> Bool = { false }
    var escape: () -> Void = {}
    override var canBecomeKey: Bool { typing() }
    override func cancelOperation(_ sender: Any?) { escape() }
}

// MARK: - Panel

final class QuickPanel {
    let model = QuickModel()
    private let ask: (String, @escaping (Any?) -> Void) -> Void
    private let panel: KeyPanel
    private let host: QuickHost
    private var timer: Timer?
    private var fast = false
    private var awake: NSObjectProtocol?
    private var monitors: [Any] = []
    private var asked = Date.distantPast
    private var since: Date? // when the cursor came onto the notch, or left the open panel
    private var hide: Timer?
    private var screen: NSScreen?
    private var opening = false
    private var ready = false // the page has sent today's practices, so opening needn't wait for it
    private var slipped = Date.distantPast // when it closed because the cursor left
    private(set) var isOpen = false

    private static let everywhere: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

    init(ask: @escaping (String, @escaping (Any?) -> Void) -> Void, unlock: @escaping (String, @escaping (Any?) -> Void) -> Void, openApp: @escaping () -> Void) {
        self.ask = ask
        host = QuickHost(rootView: QuickView(m: model))
        host.sizingOptions = []
        panel = KeyPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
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
        panel.collectionBehavior = Self.everywhere
        panel.setAccessibilityLabel("Antardrashti quick panel")
        model.act = { [weak self] id, step in self?.act(id, step) }
        model.openApp = { [weak self] in
            self?.close(); openApp()
            if self?.model.lock == "on" { ask("document.getElementById('pin')?.focus()") { _ in } }
        }
        panel.typing = { [weak self] in self?.isOpen == true && self?.model.lock == "on" }
        panel.escape = { [weak self] in self?.close() }
        model.keyboard = { [weak self] in self?.panel.makeKey() }
        model.unlock = { [weak self] in
            guard let self = self, !self.model.pin.isEmpty else { return }
            let pin = self.model.pin; self.model.pin = ""; self.model.wrong = ""
            unlock(pin) { value in
                guard value is [String: Any] else {
                    self.model.wrong = value is NSNumber ? "That PIN doesn't match. Try again." : "The PIN couldn't be checked. Press Open and enter it in the app."
                    NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: self.model.wrong, .priority: NSAccessibilityPriorityLevel.high.rawValue])
                    if Motion.calm { return }
                    withAnimation(Motion.press) { self.model.shake = 9 }
                    let t = Timer(timeInterval: 0.07, repeats: false) { _ in withAnimation(.spring(response: 0.22, dampingFraction: 0.28)) { self.model.shake = 0 } }
                    RunLoop.main.add(t, forMode: .common)
                    return
                }
                NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                self.giveBack()
                withAnimation(Motion.calm ? .easeOut(duration: 0.12) : Motion.shell) { self.model.read(value) }
            }
        }
        model.lockApp = { [weak self] in
            ask("lockNow()") { value in
                guard let self = self else { return }
                NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                self.model.letGo()
                withAnimation(Motion.calm ? .easeOut(duration: 0.12) : Motion.shell) { self.model.read(value) }
            }
        }
    }

    /// Checks where the cursor is, more often once it's close. This needs no permission, unlike watching other apps' input.
    func watch(_ on: Bool, rest: Bool = false) {
        #if TESTING
        if acting { return }
        #endif
        defer { settle(on && rest) }
        guard on != (timer != nil) else { return }
        monitors.forEach(NSEvent.removeMonitor); monitors = []
        timer?.invalidate(); timer = nil
        if let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
        guard on else { close(); return approach(0, 0) }
        awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "Quick panel")
        // Movement wakes it at once; the timer covers the times macOS doesn't report any.
        let look = { [weak self] in if self?.fast == false { self?.tick(NSEvent.mouseLocation, pressed: NSEvent.pressedMouseButtons != 0) } }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved, handler: { _ in look() }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved, handler: { look(); return $0 }) { monitors.append(m) }
        if screens == nil {
            screens = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self = self else { return }
                self.close(); self.screen = nil; self.panel.orderOut(nil); self.settle(self.model.rest)
            }
        }
        pace(false)
    }

    private var screens: Any?

    /// Shows or puts away the small resting version, with today's numbers.
    private func settle(_ rest: Bool) {
        if rest {
            if !panel.isVisible, let s = screen ?? NSScreen.screens.first(where: { Self.notch($0) != nil }) ?? NSScreen.main { place(on: s) }
        }
        if timer != nil { refresh() }
        if rest != model.rest { withAnimation(Motion.calm ? nil : Motion.shell) { model.rest = rest } }
        if !rest, !isOpen, model.near == 0 { hideSoon() }
    }

    private func refresh() {
        asked = Date()
        ask("widgetData()") { [weak self] value in
            guard let self = self, let d = value as? [String: Any] else { return }
            self.ready = d["on"] as? Bool == true
            withAnimation(Motion.calm ? nil : Motion.swap) { self.model.read(value) }
        }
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
            if panel.isKeyWindow { // a PIN is being typed: stay, wherever the cursor is, until a click somewhere else
                if model.loose != 0 { withAnimation(Motion.calm ? nil : Motion.wobble) { model.loose = 0 } }
                since = nil
                if pressed, !body.contains(p) { close() }
                return
            }
            // Slipping just off the edge loosens the panel; coming back catches it with a wobble.
            let loose: CGFloat = pressed || body.contains(p) ? 0 : 1
            if loose != model.loose { withAnimation(Motion.calm ? nil : loose == 1 ? Motion.mouse : Motion.wobble) { model.loose = loose } }
            if pressed || body.insetBy(dx: -16, dy: -16).contains(p) { since = nil; return }
            if since == nil { since = Date() }
            if Date().timeIntervalSince(since!) > 0.4 { close(); slipped = Date() }
            return
        }
        if closing, !pressed, let s = screen, body.contains(p) { place(on: s); return open() } // back before it finished closing
        guard !pressed, let s = NSScreen.screens.first(where: { $0.frame.insetBy(dx: 0, dy: -2).contains(p) }) else { since = nil; return approach(0, 0) }
        if Date().timeIntervalSince(asked) > 60 { refresh() } // midnight comes round
        var z = Self.zone(s); let reach: CGFloat = Self.notch(s) == nil ? 28 : 64
        if model.rest { z = Self.notch(s) == nil ? NSRect(x: s.frame.midX - 52, y: s.frame.maxY - 22, width: 104, height: 24) : z.insetBy(dx: -QuickModel.ear, dy: 0) }
        let d = hypot(max(z.minX - p.x, 0, p.x - z.maxX), max(z.minY - p.y, 0))
        guard d < reach else { since = nil; return approach(0, 0) }
        if screen != s || !panel.isVisible || !panel.isOnActiveSpace { place(on: s) }
        let n = 1 - d / reach
        approach(n * n * (3 - 2 * n), max(-1, min(1, (p.x - z.midX) / (z.width / 2 + reach))) * 5 * n)
        if d == 0 { // a short pause, so passing by doesn't open it
            if since == nil { since = Date() }
            if Date().timeIntervalSince(since!) > 0.09 { open() }
        } else { since = nil }
    }

    private var closing: Bool { Date().timeIntervalSince(slipped) < 0.45 }

    /// The notch swells and leans toward a cursor that's getting close.
    private func approach(_ near: CGFloat, _ lean: CGFloat) {
        if timer != nil, fast != (near > 0 || closing) { pace(near > 0 || closing) }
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
        panel.collectionBehavior = Self.everywhere
        panel.orderFrontRegardless()
    }

    func open() {
        guard !isOpen, !opening else { return }
        since = nil; slipped = .distantPast
        if ready { show(); refresh(); return }
        opening = true
        ask("widgetData()") { [weak self] value in
            guard let self = self, self.opening else { return }
            self.opening = false
            guard let d = value as? [String: Any], d["on"] as? Bool == true else { return }
            self.ready = true
            self.model.read(value)
            self.show()
        }
    }

    private func show() {
        hide?.invalidate()
        if !panel.isVisible, let s = screen ?? NSScreen.main { place(on: s) }
        isOpen = true
        if timer != nil { pace(true) }
        withAnimation(Motion.calm ? .easeOut(duration: 0.12) : Motion.shell) { model.open = true; model.near = 0; model.lean = 0; model.loose = 0 }
    }

    private func act(_ id: String, _ step: Int) {
        model.squeeze()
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

    /// Returns the keyboard to whatever had it before the PIN field.
    private func giveBack() {
        guard panel.isKeyWindow else { return }
        panel.makeFirstResponder(nil); panel.orderOut(nil); panel.orderFrontRegardless()
    }

    func close() {
        opening = false
        guard isOpen else { return }
        isOpen = false; since = nil
        model.pin = ""; model.wrong = ""; giveBack()
        panel.ignoresMouseEvents = true
        withAnimation(Motion.calm ? .easeOut(duration: 0.1) : Motion.close) { model.open = false; model.bump = 0; model.loose = 0 }
        model.letGo()
        if timer != nil { pace(false) }
        hideSoon()
    }

    private func hideSoon() {
        hide?.invalidate()
        let t = Timer(timeInterval: 0.6, repeats: false) { [weak self] _ in 
            guard let s = self, !s.isOpen, s.model.near == 0 else { return }
            // The resting version stays out of full-screen apps; coming close there still brings the panel.
            if s.model.rest { s.panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenNone, .stationary, .ignoresCycle] } else { s.panel.orderOut(nil) }
        }
        RunLoop.main.add(t, forMode: .common)
        hide = t
    }

    #if TESTING
    private var acting = false
    /// Acts out a visit by the cursor, without moving the real one. Prints what happened and saves frames of the motion.
    func testPicture(to url: URL) {
        guard let s = NSScreen.main else { return }
        var shots = 0, running: [Process] = []
        func wait(_ t: Double) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }
        func shot(_ name: String) {
            // Glass shows only on the real screen, so photograph just this strip of it, over a stand-in for other apps.
            let c = Process(), f = panel.frame; shots += 1
            c.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            c.arguments = ["-x", "-R\(Int(f.minX - s.frame.minX)),0,\(Int(f.width)),\(Int(f.height))", url.deletingLastPathComponent().appendingPathComponent(name).path]
            try? c.run(); running.append(c)
        }
        let back = NSWindow(contentRect: NSRect(x: s.frame.midX - 380, y: s.frame.maxY - 620, width: 760, height: 620), styleMask: .borderless, backing: .buffered, defer: false)
        back.isReleasedWhenClosed = false; back.collectionBehavior = Self.everywhere; back.level = NSWindow.Level(rawValue: panel.level.rawValue - 1)
        let pale = ProcessInfo.processInfo.environment["SATSANG_TEST_PALE"] != nil
        back.contentView = NSHostingView(rootView: VStack(spacing: 0) { ForEach(0..<16, id: \.self) { i in
            Text(String(repeating: "Words in another app  ", count: 6)).font(.system(size: 13)).foregroundColor(pale || i % 3 == 0 ? .black : .white).lineLimit(1).fixedSize().frame(width: 760, height: 39).clipped()
                .background(pale || i % 3 == 0 ? Color.white : i % 3 == 1 ? Color(red: 0.85, green: 0.5, blue: 0.2) : Color(red: 0.2, green: 0.4, blue: 0.7))
        } })
        back.orderFrontRegardless()
        let film = Process(); film.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        film.arguments = ["-x", "-v", "-V", "16", "-R\(Int(s.frame.width / 2) - 350),0,700,440", url.deletingLastPathComponent().appendingPathComponent("film.mov").path]
        if ProcessInfo.processInfo.environment["SATSANG_TEST_FILM"] != nil { try? film.run(); running.append(film) }
        let began = Date(); func mark(_ n: String) { print("@", n, String(format: "%.2f", Date().timeIntervalSince(began))) }
        defer { running.forEach { $0.waitUntilExit() }; back.orderOut(nil) }
        wait(1.2); print("resting shown:", model.rest && panel.isVisible, "count:", model.done, "/", model.total); shot("rest.png")
        watch(false); acting = true; wait(0.8)
        let z = Self.zone(s), on = NSPoint(x: z.midX, y: z.midY), away = NSPoint(x: s.frame.minX + 40, y: s.frame.minY + 200)
        func hold(_ p: NSPoint, _ t: Double, pressed: Bool = false) { let e = Date().addingTimeInterval(t); while Date() < e { tick(p, pressed: pressed); wait(0.016) } }
        let start = Date()
        hold(NSPoint(x: z.midX - 40, y: z.minY - 30), 0.4); print("getting close swells:", model.near > 0.2, "leans:", model.lean < 0, "opens:", isOpen, "blocks clicks:", !panel.ignoresMouseEvents); shot("f0.png")
        hold(on, 0.05); hold(away, 0.1); print("passing by opens:", isOpen)
        hold(on, 0.3, pressed: true); print("dragging opens:", isOpen)
        hold(away, 0.8); print("far away hides:", !panel.isVisible)
        while !isOpen, Date().timeIntervalSince(start) < 8 { hold(on, 0.02) }
        for (n, t) in [0.05, 0.07, 0.09, 0.13].enumerated() { hold(on, t); shot("f\(n + 1).png") }
        mark("opened"); hold(on, 1)
        func row(_ n: Int, _ t: Double) { model.hover(CGPoint(x: 80, y: QuickModel.row * (CGFloat(n) + 0.5))); hold(on, t) }
        row(0, 0.6); shot("panel.png"); wait(0.3)
        mark("0 to 3"); row(3, 0.7); mark("3 to 1"); row(1, 0.7); mark("1 to 7"); model.hover(CGPoint(x: 400, y: 60)); hold(on, 0.7); mark("7 to 2"); row(2, 0.7)
        let kept = model.bubble; model.hover(nil); hold(on, 0.12); print("slipping off keeps the bubble:", model.bubbleOn, "loose:", model.slack == 1); row(2, 0.1); print("caught again:", model.bubbleOn && model.bubble == kept && model.slack == 0)
        mark("let go"); model.hover(nil); hold(on, 0.4); print("staying off drops it:", !model.bubbleOn); row(1, 0.3)
        let edge = NSPoint(x: body.midX, y: body.minY - 8); hold(edge, 0.7); print("just outside loosens:", model.loose == 1, "still open:", isOpen); hold(on, 0.3); print("back in:", model.loose == 0)
        hold(away, 0.5); let shut = !isOpen; hold(NSPoint(x: body.midX, y: body.midY), 0.3); print("closed:", shut, "coming straight back reopens:", isOpen); hold(on, 0.5)
        print("hovering opens:", isOpen, "island:", body, "within panel:", panel.frame.contains(body.insetBy(dx: 0, dy: 2).offsetBy(dx: 0, dy: -2)), "takes clicks:", !panel.ignoresMouseEvents)
        if let c = model.items.first(where: { $0.check }), let n = model.items.first(where: { !$0.check }) {
            let was = model.done
            model.act(c.id, 0); hold(on, 0.12); shot("f5.png"); hold(on, 0.4); model.act(n.id, n.step); hold(on, 0.09); shot("f6.png"); hold(on, 0.5)
            print("tick:", c.value, "->", model.items.first { $0.id == c.id }!.value, "count:", n.value, "->", model.items.first { $0.id == n.id }!.value, "done:", was, "->", model.done, "settled:", model.bump == 0)
        }
        if model.lock == "off" {
            model.lockApp(); hold(on, 0.15); shot("l1.png"); hold(on, 0.7); shot("l2.png")
            print("lock:", model.lock, "rows left:", model.items.count, "still open:", isOpen)
            model.act("puja", 0); hold(on, 0.3); print("ticking while locked does nothing:", model.items.isEmpty)
            // Type into the real field with made-up key presses, sent only to this window.
            func type(_ text: String) {
                for ch in text { for k in [NSEvent.EventType.keyDown, .keyUp] {
                    if let e = NSEvent.keyEvent(with: k, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, characters: String(ch), charactersIgnoringModifiers: String(ch), isARepeat: false, keyCode: ch == "\r" ? 36 : ch == "\u{1b}" ? 53 : 18) { panel.sendEvent(e) }
                }; hold(on, 0.03) }
            }
            func click() {
                let at = NSPoint(x: panel.frame.width / 2 - 100, y: panel.frame.height - model.bar - 44 - 18)
                for k in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    if let e = NSEvent.mouseEvent(with: k, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) }
                }
                while let e = NSApp.nextEvent(matching: .any, until: Date().addingTimeInterval(0.1), inMode: .default, dequeue: true) { NSApp.sendEvent(e) }
                hold(on, 0.4)
            }
            print("hovering leaves the keyboard alone:", !panel.isKeyWindow)
            click(); print("clicking the field takes the keyboard:", panel.isKeyWindow)
            type("12"); print("typed:", model.pin.count, "stays while typing:", { hold(away, 0.8); return isOpen }())
            shot("l4.png"); hold(on, 0.2)
            type("\r"); hold(on, 0.5); print("wrong PIN:", model.wrong, model.lock, "cleared:", model.pin.isEmpty); shot("l5.png"); hold(on, 0.3)
            type("9\u{1b}"); hold(away, 0.6); print("escape closes:", !isOpen, "keyboard returned:", !panel.isKeyWindow, "cleared:", model.pin.isEmpty)
            hold(on, 1); click(); type("2468\r"); hold(on, 0.8); print("right PIN:", model.lock, "rows:", model.items.count, "open:", isOpen, "keyboard returned:", !panel.isKeyWindow); shot("l6.png")
            hold(away, 1); print("after the PIN:", model.lock, model.done, "/", model.total)
            hold(on, 1); print("opens with rows:", isOpen, model.items.count)
        }
        hold(NSPoint(x: body.midX, y: body.minY + 20), 0.5); print("stays while inside:", isOpen, "beside it, clicks pass:", { tick(NSPoint(x: body.maxX + 8, y: body.midY), pressed: false); return panel.ignoresMouseEvents }())
        hold(away, 0.36); shot("f7.png")
        hold(away, 1); print("leaving closes:", !isOpen, "hidden:", !panel.isVisible)
    }
    #endif
}
