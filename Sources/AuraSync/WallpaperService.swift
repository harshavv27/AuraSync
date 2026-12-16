import AppKit

@MainActor
struct WallpaperService {

    func testWallpaper(imageURL: URL) async throws {

        let workspace = NSWorkspace.shared

        guard let screen = NSScreen.main else {
            print("Could not detect the main screen.")
            return
        }

        // Allow macOS to show the file selection windows.
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.activate(ignoringOtherApps: true)

        // Ask which image should be restored after the test.
        let originalPicker = NSOpenPanel()
        originalPicker.message =
            "Select the image you want as your wallpaper after the test"
        originalPicker.canChooseFiles = true
        originalPicker.canChooseDirectories = false
        originalPicker.allowsMultipleSelection = false

        guard originalPicker.runModal() == .OK,
              let originalURL = originalPicker.url else {
            print("Test cancelled. No wallpaper was changed.")
            return
        }

        guard NSImage(contentsOf: originalURL) != nil else {
            print("The selected original image could not be opened.")
            return
        }

        // Ask which image to show temporarily.
        let testPicker = NSOpenPanel()
        testPicker.message = "Select a different image for the wallpaper test"
        testPicker.canChooseFiles = true
        testPicker.canChooseDirectories = false
        testPicker.allowsMultipleSelection = false

        guard testPicker.runModal() == .OK,
              let testURL = testPicker.url else {
            print("Test cancelled. No wallpaper was changed.")
            return
        }

        guard NSImage(contentsOf: testURL) != nil else {
            print("The selected test image could not be opened.")
            return
        }

        if originalURL.standardizedFileURL == testURL.standardizedFileURL {
            print("Please select two different images.")
            return
        }

        let originalOptions =
            workspace.desktopImageOptions(for: screen) ?? [:]

        try workspace.setDesktopImageURL(testURL, for: screen)
        print("Wallpaper changed! Restoring in 10 seconds...")

        try? await Task.sleep(nanoseconds: 10_000_000_000)

        do {
            try workspace.setDesktopImageURL(
                originalURL,
                for: screen,
                options: originalOptions
            )
            print("Selected wallpaper restored!")
        } catch {
            print("Could not restore automatically. Set the selected original image manually in System Settings.")
            throw error
        }
    }
}