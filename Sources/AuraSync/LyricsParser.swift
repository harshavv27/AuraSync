import Foundation

struct LyricLine {
    let time: Double
    let text: String
}

struct LyricsParser {

    static func parse(_ lyrics: String) -> [LyricLine] {

        var result: [LyricLine] = []

        let lines = lyrics.components(separatedBy: "\n")

        for line in lines {

            guard line.hasPrefix("["),
                  let end = line.firstIndex(of: "]")
            else {
                continue
            }

            let timestamp = line[
                line.index(after: line.startIndex)..<end
            ]

            let parts = timestamp.split(separator: ":")

            guard parts.count == 2,
                  let minutes = Double(parts[0]),
                  let seconds = Double(parts[1])
            else {
                continue
            }

            let totalTime = minutes * 60 + seconds

            let text = String(line[line.index(after: end)...])
                .trimmingCharacters(in: .whitespacesAndNewlines)

            result.append(
                LyricLine(time: totalTime, text: text)
            )
        }

        return result.sorted { $0.time < $1.time }
    }
}