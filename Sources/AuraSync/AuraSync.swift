import SwiftUI
@preconcurrency import ScreenCaptureKit

@main
@MainActor
final class AuraSync: NSObject, NSApplicationDelegate {
    let desktop = DesktopWallpaperService()
    let status = NSMenuItem()
    let demo = NSMenuItem()
    let genres = GenreService()
    var spotify = SpotifyService()
    let floating = FloatingPanels()
    var artistTag: String?
    var demoIndex = 0
    var settings: NSWindow?
    var engine: Task<Void, Never>?
    var capture: Task<Void, Never>?
    var prediction: Task<Prediction, Error>?
    var result: Task<Void, Never>?
    var generation = UUID()
    var predicted = false

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let controller = AuraSync()
        app.delegate = controller
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "♫ AuraSync"
        let menu = NSMenu()
        menu.addItem(controller.status)
        let toggle = menu.addItem(withTitle: "Toggle floating lyrics", action: #selector(toggleLyrics), keyEquivalent: "l")
        toggle.target = controller
        toggle.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(withTitle: "Next wallpaper", action: #selector(nextArt), keyEquivalent: "n").target = controller
        controller.desktop.onDisplay = { [weak controller] in controller?.refreshPanels() }
        NotificationCenter.default.addObserver(controller, selector: #selector(screenChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = controller
        controller.demo.title = "Offline demo"
        controller.demo.action = #selector(switchMode)
        controller.demo.target = controller
        controller.demo.state = CommandLine.arguments.contains("--demo") ? .on : .off
        menu.addItem(controller.demo)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit AuraSync", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = app
        item.menu = menu
        controller.start()
        withExtendedLifetime((item, controller)) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        showSettings()
        if CommandLine.arguments.contains("--demo") && CommandLine.arguments.contains("--snapshot") {
            Task {
                try? await Task.sleep(for: .seconds(1))
                guard let host = settings?.contentView,
                      let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
                host.cacheDisplay(in: host.bounds, to: bitmap)
                try? bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: ".build/player.png"))
                do {
                    try floating.saveDemoPreviews()
                    print("Preview ready", host.bounds)
                } catch { print("Preview error:", error) }
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        desktop.history.save()
        stopAudio()
    }

    @objc func screenChanged() { desktop.layout() }
    @objc func nextArt() { if desktop.image != nil { desktop.next() } }
    @objc func toggleLyrics() {
        let defaults = UserDefaults.standard
        defaults.set(!defaults.bool(forKey: "floating"), forKey: "floating")
        refreshPanels()
    }

    func refreshPanels() {
        floating.refresh(desktop) { [weak self] command in
            guard let self else { return }
            if demo.state == .on {
                if command == "playpause" { desktop.playing.toggle() }
                else {
                    demoIndex = (demoIndex + (command == "next track" ? 1 : 4)) % 5
                    start()
                }
            } else { spotify.command(command) }
        }
    }

    @objc func showSettings() {
        if settings == nil {
            let view = SettingsView(state: desktop, restart: { [weak self] in self?.start() }, demo: { [weak self] in self?.switchMode() })
            let panel = NSWindow(contentViewController: NSHostingController(rootView: view))
            panel.title = "AuraSync"
            panel.styleMask = [.titled, .closable]
            panel.isReleasedWhenClosed = false
            panel.center()
            settings = panel
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
        settings?.orderFrontRegardless()
    }

    @objc func switchMode() {
        demo.state = demo.state == .on ? .off : .on
        start()
    }

    func start() {
        let previous = engine
        previous?.cancel()
        engine = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            desktop.hide()
            spotify = SpotifyService(player: UserDefaults.standard.string(forKey: "player") ?? "Spotify")
            status.title = desktop.title
            if demo.state == .on { await preview() }
            else { await followPlayer() }
        }
    }

    func preview() async {
        desktop.playing = true
        desktop.title = "City Lights — AuraSync"
        desktop.source = "Demo"
        var index = demoIndex
        while !Task.isCancelled {
            let genre = DesktopWallpaperService.collections[index % DesktopWallpaperService.collections.count]
            demoIndex = index % 5
            desktop.mood = ["Energetic", "Happy", "Peaceful", "Romantic", "Sad"][demoIndex]
            desktop.section = "Demo"
            desktop.select(genre, force: true)
            status.title = "Offline demo • " + desktop.collection
            for tick in 0..<80 {
                while !desktop.playing {
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                }
                desktop.progress = Double(tick) / 80
                desktop.lineProgress = Double(tick % 40) / 40
                desktop.caption = tick < 40 ? "The city lights flicker awake" : "And the night begins to sing"
                desktop.level = exp(-Double(tick % 10) / 3)
                desktop.bands = (0..<23).map { desktop.level * abs(sin(Double($0) + Double(tick)/4)) }
                desktop.beat = tick % 10 < 3
                do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
            }
            index += 1
        }
    }

    func stopAudio() {
        generation = UUID()
        capture?.cancel()
        capture = nil
        prediction?.cancel()
        result?.cancel()
        predicted = false
        desktop.beat = false
        desktop.level = 0
        desktop.bands = Array(repeating: 0, count: 23)
    }

    func listen() {
        let id = generation
        desktop.source = "Listening…"
        let bundleID = spotify.player == "Music" ? "com.apple.Music" : "com.spotify.client"
        let listener = SpotifyAudio(bundleID: bundleID, receive: { [weak self] level, samples, bands, beat in
            guard let self, self.generation == id, self.desktop.playing else { return }
            self.desktop.level = CGFloat(level)
            self.desktop.bands = bands
            self.desktop.beat = beat
            if let samples { self.analyze(samples, id: id) }
        }, failed: { [weak self] in
            guard let self, self.generation == id else { return }
            self.desktop.level = 0
            self.desktop.source = "Capture stopped"
        })
        capture = Task {
            do {
                let stream = try await listener.start()
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(5)) } catch { break }
                }
                try? await stream.stopCapture()
                withExtendedLifetime(listener) {}
            } catch {
                if generation == id {
                    print("Audio unavailable:", error.localizedDescription)
                    desktop.source = "Capture unavailable • using tags"
                }
            }
        }
    }

    func analyze(_ samples: [Float], id: UUID) {
        print("Collected Spotify audio sample")
        desktop.source = "Classifying…"
        let job = Task.detached(priority: .utility) { try Prediction.classify(samples) }
        prediction = job
        result = Task {
            do {
                let guess = try await job.value
                guard generation == id else { return }
                desktop.source = "CLAP • \(guess.label) \(Int(guess.confidence * 100))%"
                print("Audio genre:", guess.label)
                predicted = true
                let group = guess.confidence >= 0.42 ? guess.collection : artistTag ?? guess.collection
                applyGenre(group, mood: guess.mood)
            } catch {
                if generation == id { desktop.source = "Model unavailable • using tags" }
            }
        }
    }

    func applyGenre(_ genre: String, mood: String? = nil) {
        desktop.trackGenre = genre
        desktop.mood = mood ?? ["rock":"Energetic", "hip-hop":"Energetic", "pop":"Happy",
                                "classical":"Peaceful", "indie-chill":"Sad"][genre] ?? "Peaceful"
        let byMood = ["Energetic":"rock", "Romantic":"classical", "Happy":"pop", "Peaceful":"indie-chill", "Sad":"indie-chill"]
        desktop.select(UserDefaults.standard.bool(forKey: "moodArt") ? byMood[desktop.mood] ?? genre : genre)
    }

    func followPlayer() async {
        var previous: [String]?
        var lines: [LyricLine] = []
        var cover: Task<Void, Never>?
        var lookup: Task<Void, Never>?
        var artwork: Task<Void, Never>?
        defer {
            cover?.cancel()
            lookup?.cancel()
            artwork?.cancel()
            stopAudio()
        }
        while !Task.isCancelled {
            if let track = spotify.getCurrentTrack() {
                let key = [track.song, track.artist, track.album, String(track.duration)]
                if key != previous {
                    print("Track detected:", track.status)
                    previous = key
                    lines = []
                    lookup?.cancel()
                    artwork?.cancel()
                    stopAudio()
                    artistTag = nil
                    desktop.artist = track.artist
                    desktop.cover = nil
                    desktop.tint = .mint
                    desktop.mood = "Peaceful"
                    desktop.trackGenre = "Unknown"
                    cover?.cancel()
                    cover = Task {
                        if let data = await spotify.coverData(), !Task.isCancelled { desktop.theme(data) }
                    }
                    desktop.source = "Artist tags"
                    desktop.select("indie-chill", force: true)
                    artwork = Task {
                        let genre = await genres.getGenre(artist: track.artist)
                        guard !Task.isCancelled, !predicted else { return }
                        artistTag = genre
                        if let genre { applyGenre(genre) }
                    }
                    lookup = Task {
                        do {
                            let response = try await LyricsService().fetchLyrics(song: track.song, artist: track.artist,
                                album: track.album, duration: Int(track.duration.rounded()))
                            guard !Task.isCancelled else { return }
                            lines = LyricsParser.parse(response.syncedLyrics ?? "")
                            print("Timed lines:", lines.count)
                        } catch {
                            if !Task.isCancelled { print("Lyrics unavailable:", error.localizedDescription) }
                        }
                    }
                }
                if desktop.playing != (track.status == "playing") {
                    print("Playback:", track.status, "position:", track.position)
                }
                desktop.playing = track.status == "playing"
                if !desktop.playing && capture != nil { stopAudio() }
                if desktop.playing && capture == nil && UserDefaults.standard.bool(forKey: "audio") && !UserDefaults.standard.bool(forKey: "battery") { listen() }
                desktop.title = track.song + " — " + track.artist
                desktop.progress = min(1, max(0, track.position / max(1, track.duration)))
                status.title = (desktop.playing ? "▶ " : "Ⅱ ") + desktop.title
                if let i = lines.lastIndex(where: { $0.time <= track.position }) {
                    let end = i + 1 < lines.count ? lines[i+1].time : min(track.duration, lines[i].time + 6)
                    desktop.caption = lines[i].text
                    desktop.lineProgress = min(0.999, (track.position - lines[i].time) / max(0.1, end - lines[i].time))
                    let repeated = lines.filter { $0.text == lines[i].text }.count > 1
                    desktop.section = desktop.caption.isEmpty ? "Instrumental" : repeated ? "Likely chorus" : "Verse"
                } else {
                    desktop.caption = ""
                    desktop.section = desktop.progress < 0.1 ? "Intro" : "Playing"
                }
                if desktop.beat && desktop.level > 0.8 { desktop.section = "Energy peak" }
                desktop.history.record(track, genre: desktop.trackGenre, mood: desktop.mood)
            } else if previous != nil || status.title != spotify.status {
                cover?.cancel()
                lookup?.cancel()
                artwork?.cancel()
                stopAudio()
                previous = nil
                desktop.hide()
                desktop.title = spotify.status
                status.title = desktop.title
                print(spotify.status)
            }
            try? await Task.sleep(for: .milliseconds(350))
        }
    }
}
