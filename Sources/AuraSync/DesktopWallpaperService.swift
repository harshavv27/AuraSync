import AppKit
import CoreGraphics

@MainActor
final class DesktopWallpaperService {

    private var window: NSWindow?
    private var imageView: NSImageView?

    private var wallpapers: [URL] = []
    private var nextIndex = 0

    init() {

        let folder = FileManager.default
            .homeDirectoryForCurrentUser
            .appendingPathComponent("AuraSync/Wallpapers")

        if let files = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) {
            for case let file as URL in files {

                if file.pathExtension.lowercased() == "jpg" {
                    wallpapers.append(file)
                }
            }
        }

        wallpapers.sort { $0.path < $1.path }

        print("Wallpapers found:", wallpapers.count)
    }

    func showNextWallpaper() {

        guard !wallpapers.isEmpty else {
            print("No wallpapers found.")
            return
        }

        let imageURL = wallpapers[nextIndex]

        nextIndex = (nextIndex + 1) % wallpapers.count

        guard let image = NSImage(contentsOf: imageURL) else {
            print("Could not load wallpaper.")
            return
        }

        if window == nil {

            guard let screen = NSScreen.main else {
                print("No display found.")
                return
            }

            let desktopWindow = NSWindow(
                contentRect: screen.frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )

            desktopWindow.level = NSWindow.Level(
                rawValue: Int(
                    CGWindowLevelForKey(.desktopIconWindow)
                ) - 1
            )

            desktopWindow.collectionBehavior = [
                .canJoinAllSpaces,
                .stationary,
                .ignoresCycle
            ]

            desktopWindow.ignoresMouseEvents = true
            desktopWindow.hasShadow = false
            desktopWindow.backgroundColor = .black

            let desktopImageView = NSImageView(
                frame: NSRect(
                    origin: .zero,
                    size: screen.frame.size
                )
            )

            desktopImageView.imageScaling =
                .scaleProportionallyUpOrDown

            desktopWindow.contentView = desktopImageView

            window = desktopWindow
            imageView = desktopImageView
        }

        imageView?.image = image
        window?.orderFrontRegardless()

        print("Wallpaper:", imageURL.lastPathComponent)
    }
}
