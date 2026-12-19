// Dweep · Copyright (c) 2026 Idievo Inc. · Built by Foyzul I.
// Released under the MIT License. See LICENSE in the project root.

import AppKit

struct Track: Equatable {
    var title: String
    var artist: String
    var source: String
    var duration: Double
    var elapsed: Double
    var playing: Bool
    var artworkKey: String? = nil   // YouTube video id, used to fetch its thumbnail
    var stamp = Date()

    /// Elapsed time right now, moving forward while playing.
    func elapsed(at now: Date) -> Double {
        let e = elapsed + (playing ? now.timeIntervalSince(stamp) : 0)
        return duration > 0 ? min(e, duration) : e
    }
}

/// Now Playing from any app.
/// 1. MediaRemote (system Now Playing) when macOS allows it.
/// 2. AppleScript fallback for Spotify, Apple Music and YouTube in Google Chrome.
final class MusicService: ObservableObject {
    @Published private(set) var track: Track?
    @Published private(set) var artwork: NSImage?
    var isPlaying: Bool { track?.playing ?? false }
    var onTrackChange: ((Track) -> Void)?

    enum Command { case toggle, next, previous }

    private let queue = DispatchQueue(label: "dweep.music")
    private var timer: Timer?

    private typealias GetInfoFn = @convention(c) (DispatchQueue, @escaping @convention(block) (CFDictionary?) -> Void) -> Void
    private typealias SendFn = @convention(c) (UInt32, CFDictionary?) -> Bool
    private var getInfo: GetInfoFn?
    private var sendCommand: SendFn?

    init() {
        if let h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW) {
            if let p = dlsym(h, "MRMediaRemoteGetNowPlayingInfo") { getInfo = unsafeBitCast(p, to: GetInfoFn.self) }
            if let p = dlsym(h, "MRMediaRemoteSendCommand") { sendCommand = unsafeBitCast(p, to: SendFn.self) }
        }
    }

    func start() {
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.poll() }
    }

    func poll() {
        guard let getInfo else { queue.async { self.scriptPoll() }; return }
        getInfo(queue) { [weak self] dict in
            guard let self else { return }
            let d = (dict as NSDictionary?) as? [String: Any]
            if let d, let title = d["kMRMediaRemoteNowPlayingInfoTitle"] as? String, !title.isEmpty {
                let rate = d["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 0
                var elapsed = d["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? Double ?? 0
                if rate > 0, let ts = d["kMRMediaRemoteNowPlayingInfoTimestamp"] as? Date {
                    elapsed += Date().timeIntervalSince(ts) * rate
                }
                let t = Track(title: title,
                              artist: d["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "",
                              source: "Now Playing",
                              duration: d["kMRMediaRemoteNowPlayingInfoDuration"] as? Double ?? 0,
                              elapsed: elapsed, playing: rate > 0)
                let artData = d["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
                DispatchQueue.main.async { self.apply(t, artData: artData) }
            } else {
                self.scriptPoll()
            }
        }
    }

    func send(_ c: Command) {
        let source = track?.source
        queue.async {
            switch source {
            case "Now Playing":
                let code: UInt32 = c == .toggle ? 2 : (c == .next ? 4 : 5)
                _ = self.sendCommand?(code, nil)
            case "Spotify":
                let verb = c == .toggle ? "playpause" : (c == .next ? "next track" : "previous track")
                _ = self.run("tell application \"Spotify\" to \(verb)")
            case "Music":
                let verb = c == .toggle ? "playpause" : (c == .next ? "next track" : "back track")
                _ = self.run("tell application \"Music\" to \(verb)")
            case "YouTube":
                let js: String
                switch c {
                case .toggle: js = "var v=document.querySelector('video');if(v){v.paused?v.play():v.pause()}"
                case .next: js = "var b=document.querySelector('.ytp-next-button');if(b)b.click()"
                case .previous: js = "var v=document.querySelector('video');if(v)v.currentTime=0"
                }
                _ = self.run(Self.chromeScript(js: js))
            default: break
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.poll() }
        }
    }

    // MARK: Fallback via AppleScript (runs on `queue`)

    private func running(_ bundleID: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    private func run(_ source: String) -> String? {
        var err: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let r = script.executeAndReturnError(&err)
        return err == nil ? r.stringValue : nil
    }

    private func number(_ s: String) -> Double {
        Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
    }

    private func parse(_ r: String, source: String) -> Track? {
        let p = r.components(separatedBy: "\n")
        guard p.count >= 5, !p[0].isEmpty else { return nil }
        return Track(title: p[0], artist: p[1], source: source, duration: number(p[2]),
                     elapsed: number(p[3]), playing: p[4].contains("playing"))
    }

    private static func chromeScript(js: String?) -> String {
        let inner: String
        if let js {
            let escaped = js.replacingOccurrences(of: "\"", with: "\\\"")
            inner = "execute t javascript \"\(escaped)\"\nreturn \"ok\""
        } else {
            inner = """
            set p to ""
            try
              set p to execute t javascript "(function(){var v=document.querySelector('video');return v?(v.paused?'paused':'playing')+'|'+v.duration+'|'+v.currentTime:''})()"
            end try
            return (title of t) & linefeed & p & linefeed & u
            """
        }
        // Look at each window's visible tab first (front window first), then every other tab.
        return """
        tell application "Google Chrome"
          repeat with w in windows
            set t to active tab of w
            set u to URL of t
            if u contains "youtube.com/watch" or u contains "music.youtube.com" then
              \(inner)
            end if
          end repeat
          repeat with w in windows
            repeat with t in tabs of w
              set u to URL of t
              if u contains "youtube.com/watch" or u contains "music.youtube.com" then
                \(inner)
              end if
            end repeat
          end repeat
          return ""
        end tell
        """
    }

    private func scriptPoll() {
        var t: Track?
        if running("com.spotify.client"), let r = run("""
            tell application "Spotify"
              if player state is stopped then return ""
              return (name of current track) & linefeed & (artist of current track) & linefeed & ((duration of current track) / 1000) & linefeed & (player position) & linefeed & (player state as string)
            end tell
            """) {
            t = parse(r, source: "Spotify")
        }
        if t?.playing != true, running("com.apple.Music"), let r = run("""
            tell application "Music"
              if player state is stopped then return ""
              return (name of current track) & linefeed & (artist of current track) & linefeed & (duration of current track) & linefeed & (player position) & linefeed & (player state as string)
            end tell
            """), let m = parse(r, source: "Music"), (t == nil || m.playing) {
            t = m
        }
        if t?.playing != true, running("com.google.Chrome"),
           let r = run(Self.chromeScript(js: nil)), !r.isEmpty {
            let parts = r.components(separatedBy: "\n")
            var title = parts[0]
            if title.hasSuffix(" - YouTube") { title = String(title.dropLast(10)) }
            if title.hasSuffix(" - YouTube Music") { title = String(title.dropLast(16)) }
            var playing = true, duration = 0.0, elapsed = 0.0
            if parts.count > 1, !parts[1].isEmpty {
                let f = parts[1].components(separatedBy: "|")
                playing = f[0] == "playing"
                if f.count == 3 { duration = number(f[1]); elapsed = number(f[2]) }
            }
            var videoID: String?
            if parts.count > 2, let comps = URLComponents(string: parts[2]) {
                videoID = comps.queryItems?.first(where: { $0.name == "v" })?.value
            }
            let y = Track(title: title, artist: "", source: "YouTube", duration: duration.isFinite ? duration : 0,
                          elapsed: elapsed, playing: playing, artworkKey: videoID)
            if t == nil || y.playing { t = y }
        }
        DispatchQueue.main.async { self.apply(t, artData: nil) }
    }

    private func apply(_ t: Track?, artData: Data?) {
        let changed = t?.title != track?.title
        track = t
        if changed { artwork = artData.flatMap { NSImage(data: $0) } }
        else if artwork == nil, let artData { artwork = NSImage(data: artData) }
        if artwork == nil, let key = t?.artworkKey { loadThumbnail(key) }
        if changed, let t, t.playing { onTrackChange?(t) }
    }

    // MARK: YouTube thumbnails (main thread)

    private var thumbnails: [String: NSImage] = [:]
    private var loading = Set<String>()

    private func loadThumbnail(_ id: String) {
        if let img = thumbnails[id] { artwork = img; return }
        guard !loading.contains(id),
              id.range(of: "^[A-Za-z0-9_-]{6,20}$", options: .regularExpression) != nil,
              let url = URL(string: "https://i.ytimg.com/vi/\(id)/mqdefault.jpg") else { return }
        loading.insert(id)
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            let img = data.flatMap { NSImage(data: $0) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.loading.remove(id)
                guard let img else { return }
                self.thumbnails[id] = img
                if self.track?.artworkKey == id { self.artwork = img }
            }
        }.resume()
    }
}
