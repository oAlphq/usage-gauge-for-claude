import Foundation

struct Limit: Codable {
    let kind: String
    let percentUsed: Double
    let resetsAt: String?

    var resetDate: Date? {
        guard let resetsAt else { return nil }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = parser.date(from: resetsAt) { return date }
        parser.formatOptions = [.withInternetDateTime]
        return parser.date(from: resetsAt)
    }

    func isOver(_ now: Date) -> Bool {
        resetDate.map { $0 <= now } ?? false
    }

    /// 0 as soon as the window has been reset.
    func percent(_ now: Date) -> Int {
        isOver(now) ? 0 : Int(min(100, max(0, percentUsed)).rounded())
    }

    func resetText(_ now: Date) -> String {
        guard let date = resetDate else { return "limite en cours" }
        if isOver(now) { return "réinitialisé" }
        return "réinit. dans \(duration(date.timeIntervalSince(now)))"
    }
}

struct Reading: Codable {
    let at: Double
    let limits: [Limit]

    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/JaugeUtilisation")
    /// Written by the mod.
    static let modURL = folder.appendingPathComponent("reading.json")
    /// Written by this app, from `/usage`. Two files, so neither overwrites the other.
    static let directURL = folder.appendingPathComponent("direct.json")

    static func latest() -> Reading? {
        [modURL, directURL].compactMap(load).max { $0.at < $1.at }
    }

    func save(to url: URL) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    /// Nil when the file is missing or only partly written.
    static func load(_ url: URL) -> Reading? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Reading.self, from: data)
    }

    func limit(_ kind: String) -> Limit? { limits.first { $0.kind == kind } }

    /// Usage only rises within a window: a lower figure for the same window is a
    /// source lagging behind the other, so the higher one is kept.
    func keepingHighest(of previous: Reading?) -> Reading {
        Reading(at: at, limits: limits.map { limit in
            guard let old = previous?.limit(limit.kind),
                let a = old.resetDate, let b = limit.resetDate,
                // shortcut: resets under 5 min apart count as one window, revisit if a window ever lasts under 5 min.
                abs(a.timeIntervalSince(b)) < 300, old.percentUsed > limit.percentUsed
            else { return limit }
            return Limit(kind: limit.kind, percentUsed: old.percentUsed, resetsAt: limit.resetsAt)
        })
    }
}

func duration(_ seconds: TimeInterval) -> String {
    let minutes = max(1, Int((seconds / 60).rounded(.up)))
    let days = minutes / 1440
    let hours = (minutes % 1440) / 60
    if days > 0 { return "\(days) j \(hours) h" }
    if hours > 0 { return "\(hours) h \(String(format: "%02d", minutes % 60))" }
    return "\(minutes) min"
}

struct Summary {
    let percent: Int?
    let lines: [String]

    init(_ reading: Reading?, now: Date) {
        guard let reading else {
            percent = nil
            lines = ["En attente du premier relevé"]
            return
        }
        func line(_ name: String, _ limit: Limit?) -> String {
            guard let limit else { return "\(name) : inconnu" }
            return "\(name) : \(limit.percent(now)) % · \(limit.resetText(now))"
        }
        let session = reading.limit("five_hour")
        percent = session?.percent(now)
        let age = now.timeIntervalSince1970 - reading.at / 1000
        lines = [
            line("5 heures", session),
            line("Semaine", reading.limit("seven_day")),
            "Relevé il y a \(duration(age))",
        ]
    }
}
