// Dweep · Copyright (c) 2026 Idievo Inc. · Built by Foyzul I.
// Released under the MIT License. See LICENSE in the project root.

import SwiftUI
import UniformTypeIdentifiers

// MARK: Design tokens

enum DS {
    static let accent = Color(red: 1, green: 0.84, blue: 0.04)
    static let tile = Color.white.opacity(0.07)
    static let secondary = Color.white.opacity(0.55)
    static let tertiary = Color.white.opacity(0.32)
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.82)
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// Glassy tile: soft fill plus a thin specular edge, like Apple's widgets.
struct TileBackground: ViewModifier {
    let radius: CGFloat
    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.white.opacity(0.075))
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0.04)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 0.6)
                )
        )
    }
}

extension View {
    func tile(_ radius: CGFloat) -> some View { modifier(TileBackground(radius: radius)) }
}

/// Island background: pure black while closed (it has to match the camera notch),
/// Liquid Glass when open on macOS 26+, frosted blur on older systems.
struct IslandBackground: View {
    let shape: IslandShape
    let open: Bool
    let glass: Bool
    let notchHeight: CGFloat

    var body: some View {
        let useGlass = open && glass
        ZStack {
            if useGlass {
                GlassFill(shape: shape)
                // Keep the notch row dark so the camera cut-out blends in, then fade into glass.
                LinearGradient(stops: [.init(color: .black, location: 0),
                                       .init(color: .black.opacity(0.85), location: min(0.3, notchHeight / 230)),
                                       .init(color: .black.opacity(0.35), location: 0.55),
                                       .init(color: .black.opacity(0.25), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .clipShape(shape)
                shape.stroke(LinearGradient(colors: [Color.white.opacity(0), Color.white.opacity(0.28)],
                                            startPoint: .top, endPoint: .bottom), lineWidth: 0.8)
            } else {
                shape.fill(Color.black)
            }
        }
    }
}

struct GlassFill: View {
    let shape: IslandShape
    var body: some View {
        if #available(macOS 26.0, *) {
            Color.clear.glassEffect(.regular.tint(Color.black.opacity(0.35)), in: shape)
        } else {
            VisualEffect().clipShape(shape)
        }
    }
}

struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        v.appearance = NSAppearance(named: .vibrantDark)
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Black island shape: soft outward curves where it meets the top edge, continuous bottom corners.
struct IslandShape: Shape {
    var top: CGFloat
    var bottom: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(top, bottom) }
        set { top = newValue.first; bottom = newValue.second }
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        let t = top, b = min(bottom, r.height / 2)
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX + t, y: r.minY + t), control: CGPoint(x: r.minX + t, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + t, y: r.maxY - b))
        p.addCurve(to: CGPoint(x: r.minX + t + b, y: r.maxY),
                   control1: CGPoint(x: r.minX + t, y: r.maxY - b * 0.35),
                   control2: CGPoint(x: r.minX + t + b * 0.35, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - t - b, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.maxX - t, y: r.maxY - b),
                   control1: CGPoint(x: r.maxX - t - b * 0.35, y: r.maxY),
                   control2: CGPoint(x: r.maxX - t, y: r.maxY - b * 0.35))
        p.addLine(to: CGPoint(x: r.maxX - t, y: r.minY + t))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.maxX - t, y: r.minY))
        p.closeSubpath()
        return p
    }
}

// MARK: Root

struct IslandView: View {
    @ObservedObject var m: IslandModel

    var body: some View {
        let size = m.shape
        let ear: CGFloat = m.isOpen ? 12 : (m.live || m.peek != nil ? 7 : 0)
        let radius: CGFloat = m.isOpen ? 32 : (m.live || m.peek != nil ? 14 : 10)
        let shape = IslandShape(top: ear, bottom: radius)

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                IslandBackground(shape: shape, open: m.isOpen, glass: m.glass, notchHeight: m.notch.height)
                    .shadow(color: .black.opacity(m.isOpen ? 0.45 : 0), radius: 24, y: 12)
                Group {
                    if m.isOpen {
                        OpenIsland(m: m)
                            .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.94, anchor: .top)),
                                                    removal: .opacity))
                    } else {
                        CompactIsland(m: m).transition(.opacity)
                    }
                }
                .padding(.horizontal, ear)
                .frame(width: size.width + ear * 2, height: size.height, alignment: .top)
                .clipShape(shape)
            }
            .frame(width: size.width + ear * 2, height: size.height)
            .overlay(shape.stroke(DS.accent.opacity(m.dropTarget ? 0.9 : 0), lineWidth: 1.5))
            .onDrop(of: [.fileURL], isTargeted: Binding(get: { m.dropTarget }, set: { m.dropTarget = $0 })) { providers in
                for p in providers {
                    _ = p.loadObject(ofClass: URL.self) { url, _ in
                        if let url {
                            DispatchQueue.main.async {
                                m.shelf.add([url])
                                withAnimation(DS.spring) { m.tab = .shelf }
                            }
                        }
                    }
                }
                return true
            }
            Spacer(minLength: 0)
        }
        .frame(width: IslandModel.canvas.width, height: IslandModel.canvas.height, alignment: .top)
        .animation(DS.spring, value: m.isOpen)
        .animation(DS.spring, value: m.peek)
        .animation(DS.spring, value: m.live)
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
    }
}

// MARK: Compact (live activity + peek), sits beside the camera

struct CompactIsland: View {
    @ObservedObject var m: IslandModel

    var body: some View {
        HStack(spacing: 0) {
            if let p = m.peek {
                HStack(spacing: 7) {
                    Image(systemName: p.icon).font(DS.font(13, .semibold)).foregroundStyle(p.color)
                    Text(p.title).font(DS.font(13, .semibold)).lineLimit(1)
                }
                .frame(width: 112, alignment: .leading)
                Spacer(minLength: 0)
                Text(p.detail).font(DS.font(13, .semibold)).foregroundStyle(p.color).lineLimit(1)
                    .frame(width: 100, alignment: .trailing)
            } else if m.live {
                Group {
                    if m.music.track != nil {
                        Artwork(image: m.music.artwork, size: 22, corner: 6)
                    } else if m.awake.on {
                        Image(systemName: "cup.and.saucer.fill").font(DS.font(12)).foregroundStyle(DS.accent)
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    if m.system.cameraOn { Dot(color: .green) }
                    if m.system.micOn { Dot(color: .orange) }
                    if m.music.isPlaying { Waveform(playing: true, color: .white).frame(width: 18) }
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: m.notch.height)
    }
}

// MARK: Open

struct OpenIsland: View {
    @ObservedObject var m: IslandModel

    var body: some View {
        VStack(spacing: 0) {
            // The notch row: tabs on the left of the camera, status on the right.
            HStack(spacing: 0) {
                TabBar(m: m)
                Spacer(minLength: m.notch.width + 12)
                StatusBar(m: m)
            }
            .padding(.horizontal, 16)
            .frame(height: m.notch.height)

            Group {
                switch m.tab {
                case .home: HomeTab(m: m)
                case .shelf: ShelfTab(m: m)
                case .clipboard: ClipboardTab(m: m)
                case .note: NoteTab(m: m)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .transition(.blurReplace)
            .id(m.tab)
        }
    }
}

struct TabBar: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button {
                    withAnimation(DS.spring) { m.tab = t }
                } label: {
                    Image(systemName: t.symbol)
                        .font(DS.font(12, .semibold))
                        .foregroundStyle(m.tab == t ? Color.white : DS.tertiary)
                        .frame(width: 30, height: 22)
                        .background(Capsule().fill(Color.white.opacity(m.tab == t ? 0.16 : 0)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct StatusBar: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        HStack(spacing: 10) {
            if m.system.cameraOn { Dot(color: .green) }
            if m.system.micOn { Dot(color: .orange) }
            StatusButton(symbol: "cup.and.saucer.fill", on: m.awake.on, tint: DS.accent) { m.awake.on.toggle() }
                .help("Keep the Mac awake")
            StatusButton(symbol: m.iconsHidden ? "eye.slash.fill" : "menubar.rectangle", on: m.iconsHidden, tint: .white) {
                m.iconsHidden.toggle()
            }
            .help("Hide menu bar icons")
            if let b = m.system.battery {
                HStack(spacing: 3) {
                    Text("\(b)%").font(DS.font(11, .medium).monospacedDigit())
                    Image(systemName: m.system.charging ? "battery.100percent.bolt" : batterySymbol(b))
                        .font(DS.font(13))
                        .foregroundStyle(b <= 20 && !m.system.charging ? Color.red : (m.system.charging ? Color.green : Color.white))
                }
                .foregroundStyle(DS.secondary)
            }
        }
    }

    private func batterySymbol(_ b: Int) -> String {
        switch b {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}

struct StatusButton: View {
    let symbol: String
    let on: Bool
    let tint: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(DS.font(12, .semibold))
                .foregroundStyle(on ? tint : DS.tertiary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: Home

struct HomeTab: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        HStack(spacing: 10) {
            NowPlaying(m: m)
                .frame(maxWidth: .infinity)
            VStack(spacing: 10) {
                PrayerGlance(m: m)
                EventGlance(m: m)
            }
            .frame(width: 172)
            SystemRings(m: m)
                .frame(width: 96)
        }
    }
}

struct NowPlaying: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        let t = m.music.track
        HStack(spacing: 14) {
            Artwork(image: m.music.artwork, size: 104, corner: 20)
                .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
                .scaleEffect(m.music.isPlaying || t == nil ? 1 : 0.92)
                .animation(DS.spring, value: m.music.isPlaying)
            VStack(alignment: .leading, spacing: 0) {
                Text(t?.title ?? "Not Playing")
                    .font(DS.font(15, .semibold)).lineLimit(1)
                Text(t.map { $0.artist.isEmpty ? $0.source : $0.artist } ?? "Spotify · Music · YouTube")
                    .font(DS.font(13)).foregroundStyle(DS.secondary).lineLimit(1)
                    .padding(.top, 1)
                Spacer(minLength: 6)
                if let t, t.duration > 0 {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        Scrubber(elapsed: t.elapsed(at: ctx.date), duration: t.duration)
                    }
                } else {
                    Scrubber(elapsed: 0, duration: 0)
                }
                Spacer(minLength: 6)
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ControlButton(symbol: "backward.fill", size: 17) { m.music.send(.previous) }
                    Spacer(minLength: 0)
                    ControlButton(symbol: m.music.isPlaying ? "pause.fill" : "play.fill", size: 26) { m.music.send(.toggle) }
                    Spacer(minLength: 0)
                    ControlButton(symbol: "forward.fill", size: 17) { m.music.send(.next) }
                    Spacer(minLength: 0)
                }
                .disabled(t == nil)
                .opacity(t == nil ? 0.3 : 1)
            }
            .frame(height: 104)
        }
    }
}

struct Scrubber: View {
    let elapsed: Double
    let duration: Double
    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.18))
                    Capsule().fill(Color.white)
                        .frame(width: duration > 0 ? g.size.width * min(1, elapsed / duration) : 0)
                }
            }
            .frame(height: 4)
            HStack {
                Text(duration > 0 ? time(elapsed) : "--:--")
                Spacer()
                Text(duration > 0 ? "-" + time(duration - elapsed) : "--:--")
            }
            .font(DS.font(10, .medium).monospacedDigit())
            .foregroundStyle(DS.tertiary)
        }
    }
    private func time(_ s: Double) -> String {
        let t = max(0, Int(s))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
}

struct ControlButton: View {
    let symbol: String
    let size: CGFloat
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 40, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct Glance<Content: View>: View {
    let icon: String
    let label: String
    let color: Color
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(DS.font(10, .bold)).foregroundStyle(color)
                Text(label).font(DS.font(10, .semibold)).foregroundStyle(DS.tertiary)
                Spacer(minLength: 0)
            }
            content
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .tile(18)
    }
}

private let clock: DateFormatter = {
    let f = DateFormatter()
    f.timeStyle = .short
    f.dateStyle = .none
    return f
}()

func countdown(_ s: TimeInterval) -> String {
    let t = max(0, Int(s))
    let h = t / 3600, mm = (t % 3600) / 60, ss = t % 60
    if h > 0 { return "\(h)h \(mm)m" }
    if mm > 0 { return "\(mm)m \(ss)s" }
    return "\(ss)s"
}

struct PrayerGlance: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        let label = m.prayer.place.isEmpty ? "NEXT PRAYER" : m.prayer.place.uppercased()
        Glance(icon: "moon.stars.fill", label: label, color: .mint) {
            if let next = m.prayer.next() {
                HStack(alignment: .firstTextBaseline) {
                    Text(next.name).font(DS.font(17, .semibold))
                    Text(clock.string(from: next.time)).font(DS.font(11)).foregroundStyle(DS.secondary)
                    Spacer(minLength: 0)
                }
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text("in " + countdown(next.time.timeIntervalSince(ctx.date)))
                        .font(DS.font(12, .semibold).monospacedDigit())
                        .foregroundStyle(.mint)
                        .contentTransition(.numericText(countsDown: true))
                }
            } else {
                Text("Turn on Location").font(DS.font(13, .semibold))
                Button("Open Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
                }
                .buttonStyle(.plain).font(DS.font(11)).foregroundStyle(.mint)
            }
        }
    }
}

struct EventGlance: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        Glance(icon: "calendar", label: "UP NEXT", color: .orange) {
            if let e = m.events.next {
                Text(e.title).font(DS.font(14, .semibold)).lineLimit(1)
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    HStack(spacing: 4) {
                        Text("in " + countdown(e.start.timeIntervalSince(ctx.date)))
                            .foregroundStyle(.orange)
                            .contentTransition(.numericText(countsDown: true))
                        Text("· " + clock.string(from: e.start)).foregroundStyle(DS.secondary)
                    }
                    .font(DS.font(12, .semibold).monospacedDigit())
                }
            } else if m.events.access {
                Text("Nothing today").font(DS.font(14, .semibold))
                Text("Next 24 hours are free").font(DS.font(11)).foregroundStyle(DS.secondary)
            } else {
                Text("Allow Calendar").font(DS.font(14, .semibold))
                Button("Open Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
                }
                .buttonStyle(.plain).font(DS.font(11)).foregroundStyle(.orange)
            }
        }
    }
}

struct Ring: View {
    let value: Double
    let color: Color
    var line: CGFloat = 4.5
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.2), lineWidth: line)
            Circle()
                .trim(from: 0, to: max(0.002, min(1, value)))
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.8), value: value)
        }
    }
}

struct SystemRings: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        let s = m.system
        VStack(alignment: .leading, spacing: 0) {
            RingStat(value: s.cpu, color: Color(red: 0.35, green: 0.78, blue: 1), text: "\(Int(s.cpu * 100))%", label: "CPU")
            Spacer(minLength: 0)
            RingStat(value: s.ram, color: Color(red: 0.75, green: 0.45, blue: 1), text: String(format: "%.1fG", s.ramUsedGB), label: "Memory")
            Spacer(minLength: 0)
            if let b = s.battery {
                RingStat(value: Double(b) / 100, color: b <= 20 && !s.charging ? .red : .green, text: "\(b)%",
                         label: s.charging ? "Charging" : "Battery")
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 10)
        .frame(maxHeight: .infinity)
        .tile(18)
    }
}

struct RingStat: View {
    let value: Double
    let color: Color
    let text: String
    let label: String
    var body: some View {
        HStack(spacing: 8) {
            Ring(value: value, color: color, line: 3.5).frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 0) {
                Text(text).font(DS.font(11, .semibold).monospacedDigit())
                Text(label).font(DS.font(9)).foregroundStyle(DS.tertiary)
                    .lineLimit(1).fixedSize()
            }
        }
    }
}

// MARK: Shelf

struct SectionHeader: View {
    let title: String
    let detail: String
    var action: (() -> Void)?
    var actionTitle = "Clear"
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title).font(DS.font(15, .semibold))
            Text(detail).font(DS.font(12)).foregroundStyle(DS.tertiary)
            Spacer()
            if let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.plain)
                    .font(DS.font(12, .medium))
                    .foregroundStyle(DS.secondary)
            }
        }
    }
}

struct ShelfTab: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Shelf", detail: m.shelf.files.isEmpty ? "" : "\(m.shelf.files.count) items",
                          action: m.shelf.files.isEmpty ? nil : { withAnimation(DS.spring) { m.shelf.clear() } })
            if m.shelf.files.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray.and.arrow.down.fill").font(DS.font(26)).foregroundStyle(DS.tertiary)
                    Text("Drop files or screenshots on the notch").font(DS.font(13)).foregroundStyle(DS.secondary)
                    Text("Drag them out again whenever you need them").font(DS.font(11)).foregroundStyle(DS.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        .foregroundStyle(Color.white.opacity(m.dropTarget ? 0.6 : 0.16))
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(m.shelf.files, id: \.self) { url in
                            VStack(spacing: 6) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                    .resizable().interpolation(.high)
                                    .frame(width: 56, height: 56)
                                Text(url.lastPathComponent)
                                    .font(DS.font(10, .medium)).lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(DS.secondary)
                            }
                            .frame(width: 84, height: 112)
                            .tile(16)
                            .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
                            .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
                            .contextMenu {
                                Button("Open") { NSWorkspace.shared.open(url) }
                                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                                Divider()
                                Button("Remove from Shelf") { withAnimation(DS.spring) { m.shelf.remove(url) } }
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: Clipboard

struct ClipboardTab: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Clipboard", detail: m.copiedClip != nil ? "Copied" : "Last \(m.clipboard.items.count) of 100",
                          action: m.clipboard.items.isEmpty ? nil : { withAnimation(DS.spring) { m.clipboard.clear() } })
            if m.clipboard.items.isEmpty {
                Text("Anything you copy shows up here.")
                    .font(DS.font(13)).foregroundStyle(DS.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(m.clipboard.items, id: \.self) { s in
                            Button {
                                m.clipboard.copy(s)
                                m.copiedClip = s
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { if m.copiedClip == s { m.copiedClip = nil } }
                            } label: {
                                HStack(spacing: 10) {
                                    Text(s.replacingOccurrences(of: "\n", with: " "))
                                        .font(DS.font(12)).lineLimit(1)
                                    Spacer(minLength: 0)
                                    Image(systemName: m.copiedClip == s ? "checkmark.circle.fill" : "doc.on.doc")
                                        .font(DS.font(11))
                                        .foregroundStyle(m.copiedClip == s ? Color.green : DS.tertiary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .tile(11)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

// MARK: Note

struct NoteTab: View {
    @ObservedObject var m: IslandModel
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Note", detail: m.note.isEmpty ? "" : "\(m.note.split { $0.isWhitespace }.count) words",
                          action: m.note.isEmpty ? nil : { m.note = "" })
            ZStack(alignment: .topLeading) {
                if m.note.isEmpty {
                    Text("Jot something down…").font(DS.font(14)).foregroundStyle(DS.tertiary)
                        .padding(.horizontal, 17).padding(.vertical, 12)
                        .allowsHitTesting(false)
                }
                TextEditor(text: Binding(get: { m.note }, set: { m.note = $0 }))
                    .font(DS.font(14))
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.never)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
            }
            .tile(18)
        }
    }
}

// MARK: Small pieces

struct Dot: View {
    let color: Color
    var body: some View {
        Circle().fill(color).frame(width: 7, height: 7)
            .shadow(color: color.opacity(0.8), radius: 3)
    }
}

struct Waveform: View {
    let playing: Bool
    var color: Color = .white
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !playing)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(color)
                        .frame(width: 2.5, height: playing ? 4 + 9 * abs(sin(t * (2.4 + Double(i) * 0.8) + Double(i) * 1.3)) : 3)
                }
            }
            .frame(height: 14)
        }
    }
}

struct Artwork: View {
    let image: NSImage?
    let size: CGFloat
    let corner: CGFloat
    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(colors: [Color(white: 0.22), Color(white: 0.12)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay(Image(systemName: "music.note").font(.system(size: size * 0.38, weight: .medium)).foregroundStyle(DS.tertiary))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}
