import Foundation

struct TrackInfo {
    let song: String
    let artist: String
    let album: String
    let duration: Double
    let position: Double
    let status: String
}

@MainActor
struct SpotifyService {

    private let appleScript: NSAppleScript?

    init() {

        let script = """
        if application "Spotify" is not running then
            return {}
        end if

        tell application "Spotify"

            set playbackStatus to player state as string

            if playbackStatus is "stopped" then
                return {}
            end if

            set songName to name of current track
            set artistName to artist of current track
            set albumName to album of current track
            set songDuration to ((duration of current track) / 1000) as string
            set currentPosition to player position as string

            return {songName, artistName, albumName, songDuration, currentPosition, playbackStatus}

        end tell
        """

        appleScript = NSAppleScript(source: script)
    }

    func getCurrentTrack() -> TrackInfo? {

        guard let appleScript = appleScript else {
            return nil
        }

        var error: NSDictionary?

        let result = appleScript.executeAndReturnError(&error)

        if let error = error {
            print("Spotify error:", error)
            return nil
        }

        guard
            let song = result.atIndex(1)?.stringValue,
            let artist = result.atIndex(2)?.stringValue,
            let album = result.atIndex(3)?.stringValue,
            let duration = result.atIndex(4)?.stringValue,
            let position = result.atIndex(5)?.stringValue,
            let status = result.atIndex(6)?.stringValue,
            let durationValue = Double(duration),
            let positionValue = Double(position),
            !artist.isEmpty
        else {
            return nil
        }

        return TrackInfo(
            song: song,
            artist: artist,
            album: album,
            duration: durationValue,
            position: positionValue,
            status: status
        )
    }
}