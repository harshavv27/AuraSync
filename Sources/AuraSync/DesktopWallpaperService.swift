import SwiftUI

@MainActor
final class DesktopWallpaperService: ObservableObject {
    static let collections = ["rock", "pop", "classical", "hip-hop", "indie-chill"]
    private let bundle = Bundle.main.url(forResource: "AuraSync_AuraSync", withExtension: "bundle")
        .flatMap { Bundle(url: $0) } ?? Bundle.module
    private var window: NSWindow?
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
        window?.orderOut(nil)
        image = nil
        caption = ""
        collection = ""
        source = ""
        title = "Waiting for Spotify"
        playing = false
        progress = 0
        level = 0
    }

    func select(_ genre: String, force: Bool = false) {
        detected = genre
        let choice = UserDefaults.standard.string(forKey: "collection") ?? ""
        let group = Self.collections.contains(choice) ? choice : genre
        guard force || collection != group else { return }
        let files = (bundle.urls(forResourcesWithExtension: "jpg", subdirectory: group) ?? [])
            .sorted { $0.path < $1.path }
        guard !files.isEmpty, let screen = NSScreen.screens.first else { return }
        let index = indices[group, default: 0] % files.count
        guard let artwork = NSImage(contentsOf: files[index]) else { return }
        indices[group] = index + 1
        if window == nil {
            let panel = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            panel.ignoresMouseEvents = true
            panel.hasShadow = false
            panel.backgroundColor = .black
            let host = NSHostingView(rootView: SceneView(state: self))
            host.sizingOptions = []
            panel.contentView = host
            window = panel
        }
        collection = group
        image = artwork
        window?.setFrame(screen.frame, display: true)
        window?.orderFrontRegardless()
        print("Wallpaper:", files[index].lastPathComponent)
    }

    func next() { select(detected, force: true) }
}

private struct SceneView: View {
    @ObservedObject var state: DesktopWallpaperService
    @AppStorage("hideCaptions") var hidden = false
    @AppStorage("motion") var motion = true
    @AppStorage("fontSize") var size = 30.0
    @AppStorage("shade") var shade = 0.18
    @Environment(\.accessibilityReduceMotion) var reduce


    var body: some View {
        GeometryReader { frame in
            ZStack(alignment: .bottom) {
                if let image = state.image {
                    TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduce || !motion || !state.playing)) { clock in
                        let phase = clock.date.timeIntervalSinceReferenceDate / 6
                        Image(nsImage: image).resizable().scaledToFill()
                            .frame(width: frame.size.width, height: frame.size.height)
                            .scaleEffect(motion && !reduce ? 1.035 + 0.035 * sin(phase) : 1)
                    }.id(ObjectIdentifier(image)).transition(.opacity)
                }
                LinearGradient(colors: [.black.opacity(shade), .black.opacity(shade + 0.32)],
                               startPoint: .center, endPoint: .bottom)
                VStack(spacing: 14) {
                    if motion && !reduce && state.playing && state.level > 0 {
                        HStack(spacing: 4) {
                            ForEach(0..<23, id: \.self) { i in
                                Capsule().frame(width: 4, height: 3 + state.level * (12 + 24 * abs(sin(Double(i) * 1.8))))
                            }
                        }.frame(height: 40).animation(.easeOut(duration: 0.12), value: state.level)
                    }
                    if !hidden {
                        Text(state.caption.isEmpty ? state.title : state.caption)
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
    var restart: () -> Void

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
            Form {
                Section("Wallpaper") {
                    Picker("Collection", selection: $collection) {
                        Text("Automatic").tag("")
                        ForEach(DesktopWallpaperService.collections, id: \.self) { Text($0.capitalized).tag($0) }
                    }.onChange(of: collection) { _ in if state.image != nil { state.next() } }
                    Slider(value: $shade, in: 0...0.6) { Text("Dim artwork") }
                    Toggle("Motion and audio pulses", isOn: $motion)
                    Button("Next wallpaper") { state.next() }.disabled(state.image == nil)
                }
                Section("Lyrics") {
                    Toggle("Show captions", isOn: Binding(get: { !hidden }, set: { hidden = !$0 }))
                    Slider(value: $size, in: 18...54, step: 2) { Text("Text size   \(Int(size)) pt") }.disabled(hidden)
                }
                Section {
                    Toggle("Analyze Spotify audio locally", isOn: $audio).onChange(of: audio) { _ in restart() }
                    Text("Uses macOS capture access for live pulses and a 10-second genre sample. Requires the local CLAP setup.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.formStyle(.grouped)
        }.frame(width: 440, height: 630)
    }
}
