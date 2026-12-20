import SwiftUI

struct LyricsText: View {
    @ObservedObject var state: DesktopWallpaperService
    @AppStorage("karaoke") var karaoke = true

    var body: some View {
        let words = state.caption.split(separator: " ")
        let index = Int(state.lineProgress * Double(words.count))
        Group {
            if karaoke && !words.isEmpty {
                words.enumerated().reduce(Text("")) { text, pair in
                    text + Text((pair.offset == 0 ? "" : " ") + pair.element)
                        .foregroundColor(pair.offset == index ? .yellow : .white)
                }
            } else {
                Text(state.caption.isEmpty ? state.title : state.caption)
            }
        }.multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.55)
    }
}

struct FloatingLyrics: View {
    @ObservedObject var state: DesktopWallpaperService
    @AppStorage("fontSize") var size = 30.0
    @AppStorage("opacity") var opacity = 0.78
    var body: some View {
        LyricsText(state: state)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .foregroundStyle(.white).shadow(radius: 2)
            .padding(.horizontal, 22).padding(.vertical, 12)
            .background(.black.opacity(opacity), in: RoundedRectangle(cornerRadius: 20))
            .padding(4).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct MiniPlayer: View {
    @ObservedObject var state: DesktopWallpaperService
    let control: (String) -> Void
    var body: some View {
        HStack(spacing: 12) {
            if let cover = state.cover ?? state.image {
                Image(nsImage: cover).resizable().scaledToFill().frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(state.title).font(.headline).lineLimit(1)
                ProgressView(value: state.progress).tint(state.tint)
            }
            ForEach(["previous track", "playpause", "next track"], id: \.self) { command in
                Button { control(command) } label: {
                    Image(systemName: command == "playpause" ? (state.playing ? "pause.fill" : "play.fill") :
                        (command == "next track" ? "forward.end.fill" : "backward.end.fill"))
                }.help(command)
            }
        }.buttonStyle(.plain).padding(.horizontal, 16).foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black.opacity(0.9), in: Capsule())
    }
}

@MainActor
final class FloatingPanels {
    private var lyrics: NSPanel?
    private var player: NSPanel?

    private func panel<V: View>(_ view: V, clicks: Bool) -> NSPanel {
        let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.ignoresMouseEvents = !clicks
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        window.contentView = host
        return window
    }

    func saveDemoPreviews() throws {
        for (name, panel) in [("lyrics", lyrics), ("mini", player)] {
            guard let panel, panel.isVisible, panel.level == .floating,
                  let view = panel.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
            else { throw CocoaError(.fileReadUnknown) }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: ".build/" + name + ".png"))
        }
    }

    func refresh(_ state: DesktopWallpaperService, control: @escaping (String) -> Void) {
        guard let screen = NSScreen.screens.first else { return }
        let defaults = UserDefaults.standard
        let area = screen.visibleFrame
        if defaults.bool(forKey: "floating") && state.image != nil {
            if lyrics == nil { lyrics = panel(FloatingLyrics(state: state), clicks: false) }
            let width = min(880, area.width * 0.9)
            let y = defaults.bool(forKey: "top") ? area.maxY - 278 : area.minY + 12
            lyrics?.setFrame(NSRect(x: area.midX - width/2, y: y, width: width, height: 210), display: true)
            lyrics?.orderFrontRegardless()
        } else { lyrics?.orderOut(nil) }
        if defaults.bool(forKey: "mini") && state.image != nil {
            if player == nil { player = panel(MiniPlayer(state: state, control: control), clicks: true) }
            let x = defaults.bool(forKey: "corner") ? area.maxX - 374 : area.midX - 180
            player?.setFrame(NSRect(x: x, y: area.maxY - 66, width: 360, height: 58), display: true)
            player?.orderFrontRegardless()
        } else { player?.orderOut(nil) }
    }
}
