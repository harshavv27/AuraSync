import Foundation

@main
struct AuraSync {

    static func main() {

        print("AuraSync is monitoring Spotify...")

        let spotify = SpotifyService()

        var previousInfo = ""

        while true {

            let currentInfo = spotify.getCurrentInfo()

            let comparison = currentInfo
                .components(separatedBy: "\n")
                .filter { !$0.hasPrefix("Position:") }
                .joined(separator: "\n")

            if comparison != previousInfo {

                print("\n-------------------------")
                print(currentInfo)

                previousInfo = comparison
            }

            Thread.sleep(forTimeInterval: 1)
        }
    }
}