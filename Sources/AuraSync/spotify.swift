import Foundation

struct SpotifyService {

    private let appleScript: NSAppleScript?

    init() {

        let script = """
        if application "Spotify" is not running then
            return "Spotify is not running."
        end if

        tell application "Spotify"

            set playbackStatus to player state as string

            if playbackStatus is "stopped" then
                return "No song playing."
            end if

            set songName to name of current track
            set artistName to artist of current track
            set albumName to album of current track
            set songDuration to (duration of current track) / 1000
            set currentPosition to player position

            if artistName is "" then
                return "No artist metadata available."
            end if

            return "Song: " & songName & linefeed & ¬
                   "Artist: " & artistName & linefeed & ¬
                   "Album: " & albumName & linefeed & ¬
                   "Duration: " & songDuration & " seconds" & linefeed & ¬
                   "Position: " & currentPosition & " seconds" & linefeed & ¬
                   "Status: " & playbackStatus
        end tell
        """

        appleScript = NSAppleScript(source: script)
    }

    func getCurrentInfo() -> String {

        guard let appleScript = appleScript else {
            return "Could not create AppleScript."
        }

        var error: NSDictionary?

        let result = appleScript.executeAndReturnError(&error)

        if let error = error {
            return "Error: \(error)"
        }

        return result.stringValue ?? "Unknown"
    }
}