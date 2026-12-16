import Foundation

@main
struct AuraSync {

    @MainActor
    static func main() async {

        let spotify = SpotifyService()
        let lyricsService = LyricsService()

        var previousTrack: [String]? = nil
        var parsedLyrics: [LyricLine] = []
        var previousLine: Int? = nil

        print("AuraSync is running...")

        while !Task.isCancelled {

            guard let track = spotify.getCurrentTrack() else {
                previousTrack = nil
                parsedLyrics = []
                previousLine = nil

try? await Task.sleep(nanoseconds: 1_000_000_000)
                continue
            }

            let trackKey = [
                track.song,
                track.artist,
                track.album,
                String(track.duration)
            ]

            // Detect a new song

            if trackKey != previousTrack {

                previousTrack = trackKey
                previousLine = nil
                parsedLyrics = []

                print("\n-------------------------")
                print("Song:", track.song)
                print("Artist:", track.artist)
                print("-------------------------")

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

            // Find the current lyric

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

try? await Task.sleep(nanoseconds: 500_000_000)
        }
    }
}