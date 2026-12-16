import AppKit
import CoreGraphics

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

guard let screen = NSScreen.main else {
    fatalError("No display found")
}

let path = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("AuraSync/Wallpapers/rock/guitar-cat.jpg")

guard let image = NSImage(contentsOf: path) else {
    fatalError("Wallpaper image not found")
}

let window = NSWindow(
    contentRect: screen.frame,
    styleMask: .borderless,
    backing: .buffered,
    defer: false
)

window.level = NSWindow.Level(
    rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1
)

window.collectionBehavior = [
    .canJoinAllSpaces,
    .stationary,
    .ignoresCycle
]

window.ignoresMouseEvents = true
window.hasShadow = false
window.backgroundColor = .black

let imageView = NSImageView(
    frame: NSRect(origin: .zero, size: screen.frame.size)
)

imageView.image = image
imageView.imageScaling = .scaleProportionallyUpOrDown

window.contentView = imageView
window.orderFrontRegardless()
let secondPath = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("AuraSync/Wallpapers/classical/piano-rabbit.jpg")

if let secondImage = NSImage(contentsOf: secondPath) {

    DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
        imageView.image = secondImage
        print("Wallpaper switched!")
    }
}

print("Desktop window running. Press Control+C to stop.")

withExtendedLifetime(window) {
    app.run()
}