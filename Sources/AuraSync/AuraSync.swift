import SwiftUI
@preconcurrency import ScreenCaptureKit

@main
@MainActor
final class AuraSync: NSObject, NSApplicationDelegate {
    let desktop = DesktopWallpaperService()
    let status = NSMenuItem()
    let demo = NSMenuItem()
    let genres = GenreService()
    let spotify = SpotifyService()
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
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    @objc func showSettings() {
        if settings == nil {
            let view = SettingsView(state: desktop) { [weak self] in self?.start() }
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
            status.title = desktop.title
            if demo.state == .on { await preview() }
            else { await followSpotify() }
        }
    }

    func preview() async {
        desktop.playing = true
        desktop.title = "City Lights — AuraSync"
        desktop.source = "Demo"
        var index = 0
        while !Task.isCancelled {
            let genre = DesktopWallpaperService.collections[index % DesktopWallpaperService.collections.count]
            desktop.select(genre, force: true)
            status.title = "Offline demo • " + desktop.collection
            for tick in 0..<80 {
                desktop.progress = Double(tick) / 80
                desktop.caption = tick < 40 ? "The city lights flicker awake" : "And the night begins to sing"
                desktop.level = exp(-Double(tick % 10) / 3)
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
        desktop.level = 0
    }

    func listen() {
        let id = generation
        desktop.source = "Listening…"
        let listener = SpotifyAudio(receive: { [weak self] level, samples in
            guard let self, self.generation == id, self.desktop.playing else { return }
            self.desktop.level = CGFloat(level)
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
                desktop.select(guess.collection)
            } catch {
                if generation == id { desktop.source = "Model unavailable • using tags" }
            }
        }
    }

    func followSpotify() async {
        var previous: [String]?
        var lines: [LyricLine] = []
        var lookup: Task<Void, Never>?
        var artwork: Task<Void, Never>?
        defer {
            lookup?.cancel()
            artwork?.cancel()
            stopAudio()
        }
        while !Task.isCancelled {
            if let track = spotify.getCurrentTrack() {
                let key = [track.song, track.artist, track.album, String(track.duration)]
                if key != previous {
                    print("Spotify track detected:", track.status)
                    previous = key
                    lines = []
                    lookup?.cancel()
                    artwork?.cancel()
                    stopAudio()
                    desktop.source = "Artist tags"
                    desktop.select("indie-chill", force: true)
                    artwork = Task {
                        let genre = await genres.getGenre(artist: track.artist)
                        guard !Task.isCancelled, !predicted else { return }
                        desktop.select(genre ?? "indie-chill")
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
                if desktop.playing && capture == nil && UserDefaults.standard.bool(forKey: "audio") { listen() }
                desktop.title = track.song + " — " + track.artist
                desktop.progress = min(1, max(0, track.position / max(1, track.duration)))
                status.title = (desktop.playing ? "▶ " : "Ⅱ ") + desktop.title
                desktop.caption = lines.last { $0.time <= track.position }?.text ?? ""
            } else if previous != nil || status.title != spotify.status {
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
