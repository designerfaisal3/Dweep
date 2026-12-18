// Dweep · Copyright (c) 2026 Idievo Inc. · Built by Foyzul I.
// Released under the MIT License. See LICENSE in the project root.

import SwiftUI
import Combine

/// Shared state for the island: open/peek/live sizing plus every module.
final class IslandModel: ObservableObject {
    static let canvas = CGSize(width: 780, height: 470)

    @Published var notch = CGSize(width: 190, height: 32)
    @Published private(set) var isOpen = false
    @Published private(set) var peek: Peek?
    @Published var tab: Tab = .home
    @Published var dropTarget = false
    @Published var copiedClip: String?

    @Published var note: String {
        didSet { UserDefaults.standard.set(note, forKey: "note") }
    }
    @Published var iconsHidden: Bool {
        didSet {
            UserDefaults.standard.set(iconsHidden, forKey: "iconsHidden")
            onHideIcons?(iconsHidden)
        }
    }
    var onHideIcons: ((Bool) -> Void)?
    @Published var glass: Bool {
        didSet { UserDefaults.standard.set(glass, forKey: "glass") }
    }

    let music = MusicService()
    let prayer = PrayerService()
    let system = SystemMonitor()
    let clipboard = ClipboardService()
    let shelf = ShelfStore()
    let events = EventService()
    let awake = KeepAwake()

    private var bag = Set<AnyCancellable>()
    private var peekWork: DispatchWorkItem?

    init() {
        note = UserDefaults.standard.string(forKey: "note") ?? ""
        iconsHidden = UserDefaults.standard.bool(forKey: "iconsHidden")
        glass = UserDefaults.standard.object(forKey: "glass") as? Bool ?? true
    }

    var openSize: CGSize { CGSize(width: max(640, notch.width + 440), height: notch.height + 186) }

    var live: Bool { music.isPlaying || system.cameraOn || system.micOn || awake.on }

    /// Size of the black shape (without the small top "ears").
    var shape: CGSize {
        if isOpen { return openSize }
        if peek != nil { return CGSize(width: notch.width + 250, height: notch.height) }
        if live { return CGSize(width: notch.width + 84, height: notch.height) }
        return notch
    }

    func start() {
        let children: [AnyPublisher<Void, Never>] = [
            music.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            prayer.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            system.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            clipboard.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            shelf.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            events.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            awake.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
        ]
        for c in children {
            c.receive(on: RunLoop.main).sink { [weak self] in self?.objectWillChange.send() }.store(in: &bag)
        }

        music.onTrackChange = { [weak self] t in self?.show(Peek(icon: "music.note", title: t.title, detail: t.source, color: .pink)) }
        prayer.onSoon = { [weak self] p, mins in self?.show(Peek(icon: "moon.stars.fill", title: p.name, detail: "in \(mins) min", color: .mint)) }
        events.onSoon = { [weak self] e, mins in self?.show(Peek(icon: "calendar", title: e.title, detail: "in \(mins) min", color: .orange)) }
        system.onAlert = { [weak self] p in self?.show(p) }

        music.start()
        prayer.start()
        system.start()
        clipboard.start()
        events.start()
    }

    func setOpen(_ open: Bool) {
        if open { peekWork?.cancel(); peek = nil }
        isOpen = open
    }

    func show(_ p: Peek) {
        guard !isOpen else { return }
        peek = p
        peekWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.peek = nil }
        peekWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: w)
    }
}

enum Tab: String, CaseIterable {
    case home, shelf, clipboard, note
    var symbol: String {
        switch self {
        case .home: return "square.grid.2x2.fill"
        case .shelf: return "tray.full.fill"
        case .clipboard: return "doc.on.clipboard.fill"
        case .note: return "note.text"
        }
    }
}

/// A short alert shown in the notch's two wings (leading icon + title, trailing detail).
struct Peek: Equatable {
    var icon: String
    var title: String
    var detail: String
    var color: Color
}
