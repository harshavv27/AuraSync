import Foundation
import AppKit

@main
struct AuraSync {

    @MainActor
    static func main() {

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        Task { @MainActor in
            await runLyricsEngine()
        }

        app.run()
    }

    @MainActor
    static func runLyricsEngine() async {

        let spotify = SpotifyService()
        let lyricsService = LyricsService()
        let wallpaperService = DesktopWallpaperService()

        var previousTrack: [String]? = nil
        var parsedLyrics: [LyricLine] = []
        var previousLine: Int? = nil

        print("AuraSync is running...")

        while !Task.isCancelled {

            guard let track = spotify.getCurrentTrack() else {

                previousTrack = nil
                parsedLyrics = []
                previousLine = nil

                try? await Task.sleep(
                    nanoseconds: 1_000_000_000
                )

                continue
            }

            let trackKey = [
                track.song,
                track.artist,
                track.album,
                String(track.duration)
            ]

            // MARK: - Detect New Song

            if trackKey != previousTrack {

                previousTrack = trackKey
                previousLine = nil
                parsedLyrics = []

                print("\n-------------------------")
                print("Song:", track.song)
                print("Artist:", track.artist)
                print("-------------------------")

                // Change wallpaper

                wallpaperService.showNextWallpaper()

                // Fetch lyrics

                do {
                    let lyrics = try await lyricsService.fetchLyrics(
                        song: track.song,
                        artist: track.artist,
                        album: track.album,
                        duration: Int(track.duration.rounded())
                    )

                    if let synced = lyrics.syncedLyrics {

                        parsedLyrics = LyricsParser.parse(synced)

                        print("Lyrics loaded!")

                    } else {
                        print("Synced lyrics not available.")
                    }

                } catch {
                    print("Lyrics error:", error)
                }

                continue
            }

            // MARK: - Synchronize Lyrics

            if track.status == "playing" {

                let currentLine = parsedLyrics.lastIndex {
                    $0.time <= track.position
                }

                if currentLine != previousLine {

                    previousLine = currentLine

                    if let index = currentLine {
                        print(parsedLyrics[index].text)
                    }
                }
            }

            try? await Task.sleep(
                nanoseconds: 500_000_000
            )
        }
    }
}