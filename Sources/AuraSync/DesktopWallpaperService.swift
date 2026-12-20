import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
final class DesktopWallpaperService: ObservableObject {
    static let collections = ["rock", "pop", "classical", "hip-hop", "indie-chill"]
    private let bundle = Bundle.main.url(forResource: "AuraSync_AuraSync", withExtension: "bundle")
        .flatMap { Bundle(url: $0) } ?? Bundle.module
    private var windows: [NSWindow] = []
    let history = Listening()
    @Published var cover: NSImage?
    @Published var tint = Color.mint
    @Published var mood = "Peaceful"
    @Published var section = ""
    @Published var bands = [Double](repeating: 0, count: 23)
    @Published var beat = false
    @Published var lineProgress = 0.0
    @Published var message = ""
    @Published var trackGenre = "Unknown"
    var artist = ""
    var onDisplay: () -> Void = {}
    var customFolder: URL { URL.applicationSupportDirectory.appendingPathComponent("AuraSync/Art") }

    func importImage(_ url: URL) {
        guard let image = NSImage(contentsOf: url), let data = image.tiffRepresentation,
              let jpg = NSBitmapImageRep(data: data)?.representation(using: .jpeg, properties: [.compressionFactor: 0.92]) else {
            message = "Choose a readable image."
            return
        }
        do {
            try FileManager.default.createDirectory(at: customFolder, withIntermediateDirectories: true)
            let file = customFolder.appendingPathComponent(UUID().uuidString + ".jpg")
            try jpg.write(to: file)
            UserDefaults.standard.set("custom", forKey: "collection")
            if self.image != nil { select(detected, force: true) }
            message = "Added to Custom."
        } catch { message = error.localizedDescription }
    }

    func theme(_ data: Data) {
        guard let image = NSImage(data: data), let input = CIImage(data: data),
              let filter = CIFilter(name: "CIAreaAverage", parameters: [kCIInputImageKey: input, kCIInputExtentKey: CIVector(cgRect: input.extent)]),
              let output = filter.outputImage else { return }
        var pixels = [UInt8](repeating: 0, count: 4)
        CIContext().render(output, toBitmap: &pixels, rowBytes: 4, bounds: CGRect(x: 0,y: 0,width: 1,height: 1), format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        cover = image
        tint = Color(red: Double(pixels[0])/340 + 0.25, green: Double(pixels[1])/340 + 0.25, blue: Double(pixels[2])/340 + 0.25)
    }
    private var indices: [String: Int] = [:]
    @Published var image: NSImage?
    @Published var caption = ""
    @Published var title = "Waiting for Spotify"
    @Published var source = ""
    @Published var level: CGFloat = 0
    @Published var playing = false
    @Published var progress = 0.0
    @Published var collection = ""
    private var detected = "indie-chill"

    func hide() {
        windows.forEach { $0.orderOut(nil) }
        cover = nil
        tint = .mint
        artist = ""
        trackGenre = "Unknown"
        mood = "Peaceful"
        section = ""
        section = ""
        image = nil
        caption = ""
        collection = ""
        source = ""
        title = "Waiting for Spotify"
        playing = false
        progress = 0
        level = 0
        onDisplay()
    }

    func select(_ genre: String, force: Bool = false) {
        detected = genre
        let choice = UserDefaults.standard.string(forKey: "collection") ?? ""
        let defaults = UserDefaults.standard
        let favorite = defaults.string(forKey: "favorite." + artist)
        let custom = (try? FileManager.default.contentsOfDirectory(at: customFolder, includingPropertiesForKeys: nil))?.filter { $0.pathExtension == "jpg" }.sorted { $0.path < $1.path } ?? []
        var group = Self.collections.contains(choice) ? choice : genre
        if choice == "custom" && !custom.isEmpty { group = "custom" }
        if choice.isEmpty && defaults.bool(forKey: "personal") && !artist.isEmpty, let favorite {
            if Self.collections.contains(favorite) || (favorite == "custom" && !custom.isEmpty) { group = favorite }
        }
        guard force || collection != group else { return }
        let files = group == "custom" ? custom : (bundle.urls(forResourcesWithExtension: "jpg", subdirectory: group) ?? []).sorted { $0.path < $1.path }
        guard !files.isEmpty else { return }
        let index = indices[group, default: 0] % files.count
        guard let artwork = NSImage(contentsOf: files[index]) else { return }
        indices[group] = index + 1
        collection = group
        image = artwork
        layout()
        print("Wallpaper:", files[index].lastPathComponent)
    }

    func layout() {
        guard image != nil else { return }
        let screens = Array(NSScreen.screens.prefix(UserDefaults.standard.bool(forKey: "allDisplays") ? NSScreen.screens.count : 1))
        while windows.count > screens.count { windows.removeLast().orderOut(nil) }
        for screen in screens.dropFirst(windows.count) {
            let panel = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            panel.ignoresMouseEvents = true
            panel.hasShadow = false
            panel.backgroundColor = .black
            let host = NSHostingView(rootView: SceneView(state: self))
            host.sizingOptions = []
            panel.contentView = host
            windows.append(panel)
        }
        for (screen, panel) in zip(screens, windows) {
            panel.setFrame(screen.frame, display: true)
            panel.orderFrontRegardless()
        }
        onDisplay()
    }

    func next() { select(detected, force: true) }
}

private struct SceneView: View {
    @ObservedObject var state: DesktopWallpaperService
    @AppStorage("hideCaptions") var hidden = false
    @AppStorage("motion") var motion = true
    @AppStorage("fontSize") var size = 30.0
    @AppStorage("shade") var shade = 0.18
    @AppStorage("battery") var battery = false
    @AppStorage("weather") var weather = true
    @Environment(\.accessibilityReduceMotion) var reduce


    var body: some View {
        GeometryReader { frame in
            ZStack(alignment: .bottom) {
                if let image = state.image {
                    TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduce || battery || !motion || !state.playing)) { clock in
                        let phase = clock.date.timeIntervalSinceReferenceDate / 6
                        Image(nsImage: image).resizable().scaledToFill()
                            .overlay(state.tint.opacity(0.08))
                            .frame(width: frame.size.width, height: frame.size.height)
                            .scaleEffect(motion && !reduce ? 1.035 + 0.035 * sin(phase) : 1)
                        if weather && motion && !reduce && !battery {
                            Atmosphere(mood: state.mood, tint: state.tint, time: clock.date.timeIntervalSinceReferenceDate, beat: state.beat)
                        }
                    }.id(ObjectIdentifier(image)).transition(.opacity)
                }
                LinearGradient(colors: [.black.opacity(shade), .black.opacity(shade + 0.32)],
                               startPoint: .center, endPoint: .bottom)
                VStack(spacing: 14) {
                    if motion && !battery && !reduce && state.playing && state.level > 0 {
                        HStack(spacing: 4) {
                            ForEach(0..<23, id: \.self) { i in
                                Capsule().fill(state.tint).frame(width: 4, height: 3 + state.bands[i] * 36)
                            }
                        }.frame(height: 40).animation(.easeOut(duration: 0.12), value: state.bands)
                    }
                    if !hidden {
                        LyricsText(state: state)
                            .font(.system(size: size, weight: .semibold, design: .rounded))
                            .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.65)
                            .frame(maxWidth: frame.size.width * 0.8)
                            .shadow(color: .black.opacity(0.85), radius: 6, y: 2)
                        if !state.caption.isEmpty {
                            Text(state.title).font(.headline).opacity(0.85)
                        }
                    }
                }.foregroundStyle(.white).padding(.bottom, frame.size.height * 0.13)
            }
            .clipped()
            .animation(reduce || !motion ? nil : .easeInOut(duration: 0.8), value: state.image.map(ObjectIdentifier.init))
        }.ignoresSafeArea()
    }
}

struct SettingsView: View {
    @ObservedObject var state: DesktopWallpaperService
    @AppStorage("hideCaptions") var hidden = false
    @AppStorage("motion") var motion = true
    @AppStorage("fontSize") var size = 30.0
    @AppStorage("shade") var shade = 0.18
    @AppStorage("collection") var collection = ""
    @AppStorage("audio") var audio = false
    @AppStorage("floating") var floating = false
    @AppStorage("mini") var mini = false
    @AppStorage("corner") var corner = false
    @AppStorage("top") var top = false
    @AppStorage("opacity") var opacity = 0.78
    @AppStorage("karaoke") var karaoke = true
    @AppStorage("player") var player = "Spotify"
    @AppStorage("allDisplays") var allDisplays = false
    @AppStorage("personal") var personal = false
    @AppStorage("battery") var battery = false
    @AppStorage("weather") var weather = true
    @AppStorage("welcome") var welcome = true
    @AppStorage("moodArt") var moodArt = false
    var restart: () -> Void
    var demo: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                if let image = state.image {
                    Image(nsImage: image).resizable().scaledToFill().frame(width: 440, height: 160).clipped()
                } else { Color.indigo }
                LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 6) {
                    Text(state.title).font(.title3.bold()).lineLimit(1)
                    Text([state.collection.capitalized, state.source].filter { !$0.isEmpty }.joined(separator: "  ·  "))
                        .font(.callout).opacity(0.9)
                    ProgressView(value: state.progress).tint(.white)
                }.padding(20).foregroundStyle(.white)
            }.frame(width: 440, height: 160).clipped()
            TabView {
                Form {
                    if welcome {
                        Section("Welcome to AuraSync") {
                            Text("Play a song or try the demo. Turn on floating lyrics to keep the words above your work.")
                            Button("Got it") { welcome = false }
                        }
                    }
                    Section("Now playing") {
                        Picker("Player", selection: $player) {
                            Text("Spotify").tag("Spotify")
                            Text("Apple Music").tag("Music")
                        }.onChange(of: player) { _ in restart() }
                        Button("Toggle offline demo", action: demo)
                        Toggle("Floating lyrics above other apps", isOn: $floating)
                        Toggle("Floating mini player", isOn: $mini)
                        Toggle("Place player in the top right", isOn: $corner).disabled(!mini)
                        if state.image != nil { Text(state.mood + "  •  " + state.section).foregroundStyle(.secondary) }
                    }
                    Section("System") {
                        Toggle("Energy saver", isOn: $battery).onChange(of: battery) { _ in restart() }
                        Button(SMAppService.mainApp.status == .enabled ? "Disable launch at login" : "Launch at login") {
                            do {
                                let service = SMAppService.mainApp
                                if service.status == .enabled { try service.unregister() } else { try service.register() }
                                state.message = service.status == .requiresApproval ? "Approve in Login Items." : "Login preference updated."
                            } catch { state.message = error.localizedDescription }
                        }
                        Text(state.message).font(.caption)
                    }
                }.formStyle(.grouped).tabItem { Label("Player", systemImage: "play.circle") }
                Form {
                Section("Wallpaper") {
                    Picker("Collection", selection: $collection) {
                        Text("Automatic").tag("")
                        Text("Custom").tag("custom")
                        ForEach(DesktopWallpaperService.collections, id: \.self) { Text($0.capitalized).tag($0) }
                    }.onChange(of: collection) { _ in if state.image != nil { state.next() } }
                    Toggle("All displays", isOn: $allDisplays).onChange(of: allDisplays) { _ in state.layout() }
                    Toggle("Atmosphere effects", isOn: $weather)
                    Toggle("Match artwork to mood", isOn: $moodArt).onChange(of: moodArt) { _ in restart() }
                    Toggle("Use artist favorites in Automatic", isOn: $personal).onChange(of: personal) { _ in if state.image != nil { state.next() } }
                    Button("Remember this collection for this artist") {
                        UserDefaults.standard.set(state.collection, forKey: "favorite." + state.artist)
                        personal = true
                        state.message = "Saved for " + state.artist
                    }.disabled(state.artist.isEmpty)
                    Button("Import image or drop it here") {
                        let picker = NSOpenPanel()
                        picker.allowedContentTypes = [.image]
                        if picker.runModal() == .OK, let url = picker.url { state.importImage(url) }
                    }.dropDestination(for: URL.self) { urls, _ in
                        for url in urls { state.importImage(url) }
                        return !urls.isEmpty
                    }
                    Text(state.message).font(.caption)
                    Slider(value: $shade, in: 0...0.6) { Text("Dim artwork") }
                    Toggle("Motion and audio pulses", isOn: $motion)
                    Button("Next wallpaper") { state.next() }.disabled(state.image == nil)
                }
                }.formStyle(.grouped).tabItem { Label("Art", systemImage: "photo") }
                Form {
                Section("Lyrics") {
                    Toggle("Floating lyrics above other apps", isOn: $floating)
                    Toggle("Float near the top", isOn: $top)
                    Slider(value: $opacity, in: 0...1) { Text("Overlay opacity") }
                    Toggle("Karaoke • estimated word timing", isOn: $karaoke)
                    Toggle("Desktop captions", isOn: Binding(get: { !hidden }, set: { hidden = !$0 }))
                    Slider(value: $size, in: 18...54, step: 2) { Text("Text size   \(Int(size)) pt") }.disabled(hidden && !floating)
                }
                Section {
                    Toggle("Analyze player audio locally", isOn: $audio).onChange(of: audio) { _ in restart() }
                    Text("Uses macOS capture access for live pulses and a 10-second genre sample. Requires the local CLAP setup.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.formStyle(.grouped).tabItem { Label("Lyrics & audio", systemImage: "waveform") }
            Recap(history: state.history).tabItem { Label("Recap", systemImage: "chart.bar") }
            }.padding(10)
        }.frame(width: 440, height: 640).background(.ultraThinMaterial)
        .onChange(of: floating) { _ in state.onDisplay() }
        .onChange(of: mini) { _ in state.onDisplay() }
        .onChange(of: top) { _ in state.onDisplay() }
        .onChange(of: corner) { _ in state.onDisplay() }
    }
}
