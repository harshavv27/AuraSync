import SwiftUI

struct Listen: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    let title: String
    let artist: String
    var genre: String
    var mood: String
    var seconds: Double
}

@MainActor
final class Listening: ObservableObject {
    @Published var entries: [Listen] = []
    private let store = URL.applicationSupportDirectory.appendingPathComponent("AuraSync/listening.json")
    private var last: Date?
    private var saved = Date.distantPast

    init() {
        if let data = try? Data(contentsOf: store), let history = try? JSONDecoder().decode([Listen].self, from: data) {
            entries = history
        }
    }

    func record(_ track: TrackInfo, genre: String, mood: String) {
        let now = Date()
        guard track.status == "playing", !UserDefaults.standard.bool(forKey: "private") else { last = nil; return }
        defer { last = now }
        let delta = min(2, max(0, now.timeIntervalSince(last ?? now)))
        if entries.last?.artist == track.artist, entries.last?.title == track.song,
           let date = entries.last?.date, Calendar.current.isDateInToday(date) {
            let i = entries.count - 1
            entries[i].seconds += delta
            entries[i].genre = genre
            entries[i].mood = mood
        } else {
            entries.append(Listen(title: track.song, artist: track.artist, genre: genre, mood: mood, seconds: 0))
        }
        if now.timeIntervalSince(saved) > 15 { save() }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: store.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(entries).write(to: store, options: .atomic)
            saved = Date()
        } catch { print("History:", error.localizedDescription) }
    }
}

struct Recap: View {
    @ObservedObject var history: Listening
    @AppStorage("private") var disabled = false

    func ranking(_ rows: [Listen], by key: KeyPath<Listen, String>) -> String {
        Dictionary(grouping: rows, by: { $0[keyPath: key] }).mapValues { $0.reduce(0) { $0 + $1.seconds } }
            .sorted { $0.value > $1.value }.prefix(3).map(\.key).joined(separator: ", ")
    }

    var body: some View {
        let cal = Calendar.current
        let month = history.entries.filter { cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
        let week = history.entries.filter { cal.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) }
        Form {
            Toggle("Save listening history on this Mac", isOn: Binding(get: { !disabled }, set: { disabled = !$0 }))
            Section(Date().formatted(.dateTime.month(.wide).year())) {
                LabeledContent("Today", value: "\(Int(month.filter { cal.isDateInToday($0.date) }.reduce(0) { $0 + $1.seconds }) / 60) min")
                LabeledContent("This month", value: "\(Int(month.reduce(0) { $0 + $1.seconds }) / 60) min")
                LabeledContent("Top artists", value: ranking(month, by: \.artist))
                LabeledContent("Favorite genres", value: ranking(month, by: \.genre))
            }
            Section("This week’s moods") {
                let groups = Dictionary(grouping: week, by: \.mood)
                ForEach(groups.keys.sorted(), id: \.self) { mood in
                    let total = week.reduce(0) { $0 + $1.seconds }
                    ProgressView(mood, value: (groups[mood] ?? []).reduce(0) { $0 + $1.seconds } / max(1, total))
                }
            }
            Section("Recently played") {
                ForEach(history.entries.suffix(30).reversed()) { row in
                    LabeledContent(row.title, value: row.artist)
                }
                Button("Clear history", role: .destructive) { history.entries = []; history.save() }
            }
        }.formStyle(.grouped)
    }
}
