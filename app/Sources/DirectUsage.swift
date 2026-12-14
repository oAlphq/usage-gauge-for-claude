import Foundation
import Security

/// Reads the plan's limits with Claude Code's own `/usage` command. Claude Code
/// signs in by itself: this app never reads the sign-in. No model is called.
enum DirectUsage {
    enum Failure: String, Error {
        case notFound = "Lecture directe : Claude Code introuvable"
        case failed = "Lecture directe impossible pour l'instant"
        case noLimits = "Lecture directe : connexion à Claude Code à vérifier"
    }

    // MARK: Reading

    static func fetch() -> Result<Reading, Failure> {
        guard let claude = findClaude() else { return .failure(.notFound) }
        guard let data = run(claude),
            let answer = try? JSONDecoder().decode(Answer.self, from: data),
            !answer.is_error
        else { return .failure(.failed) }
        guard let reading = parse(answer.result, now: Date()) else { return .failure(.noLimits) }
        return .success(reading)
    }

    private struct Answer: Decodable {
        let is_error: Bool
        let result: String
    }

    // MARK: Text

    /// Nil unless the 5-hour limit is there and every date can be read: a
    /// changed format must never replace a good reading.
    static func parse(_ text: String, now: Date) -> Reading? {
        var limits: [Limit] = []
        for (name, kind) in [
            ("Current session", "five_hour"), ("Current week (all models)", "seven_day"),
        ] {
            guard
                let line = text.split(whereSeparator: \.isNewline).map(String.init)
                    .first(where: { $0.hasPrefix(name + ":") })
            else { continue }
            guard let limit = parseLine(line, kind: kind, now: now) else { return nil }
            limits.append(limit)
        }
        guard limits.contains(where: { $0.kind == "five_hour" }) else { return nil }
        return Reading(at: now.timeIntervalSince1970 * 1000, limits: limits)
    }

    private static func parseLine(_ line: String, kind: String, now: Date) -> Limit? {
        // Claude Code may add details between "used" and "resets",
        // such as "· 11m of 5h" or "· day 5 of 7".
        let pattern = #"^[^:]+: (\d+(?:\.\d+)?)% used(?: · [^·]*?)*?(?: · resets (.+) \(([^()]+)\))?\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
        else { return nil }
        func group(_ index: Int) -> String? {
            Range(match.range(at: index), in: line).map { String(line[$0]) }
        }
        guard let percent = group(1).flatMap(Double.init) else { return nil }
        guard let when = group(2), let zone = group(3) else {
            return Limit(kind: kind, percentUsed: percent, resetsAt: nil)
        }
        guard let zone = TimeZone(identifier: zone), let date = resetDate(when, zone, now: now)
        else { return nil }
        return Limit(
            kind: kind, percentUsed: percent, resetsAt: ISO8601DateFormatter().string(from: date))
    }

    /// "Nov 30 at 1:50pm", "Dec 2 at 9pm" or "1:50pm": no year, so the one that
    /// falls closest to now; without a day, the next time the clock shows it.
    private static func resetDate(_ text: String, _ zone: TimeZone, now: Date) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = zone
        formatter.isLenient = false
        let year = calendar.component(.year, from: now)

        for format in ["h:mma", "ha"] {
            formatter.dateFormat = "yyyy MMM d 'at' " + format
            let dates = [year - 1, year, year + 1].compactMap {
                formatter.date(from: "\($0) \(text)")
            }
            if let date = dates.min(by: {
                abs($0.timeIntervalSince(now)) < abs($1.timeIntervalSince(now))
            }) {
                return date
            }
            formatter.dateFormat = format
            if let time = formatter.date(from: text) {
                return calendar.nextDate(
                    after: now,
                    matching: calendar.dateComponents([.hour, .minute], from: time),
                    matchingPolicy: .nextTime)
            }
        }
        return nil
    }

    // MARK: Claude Code

    private static let requirement =
        "anchor apple generic and identifier \"com.anthropic.claude-code\" "
        + "and certificate leaf[subject.OU] = \"Q6L2SF6YDW\""

    /// The newest Claude Code the Claude app holds that Anthropic signed.
    static func findClaude() -> URL? {
        let files = FileManager.default
        let root = files.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Claude/claude-code")
        func children(_ url: URL) -> [URL] {
            (try? files.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        }
        return children(root)
            .sorted {
                $0.lastPathComponent.compare($1.lastPathComponent, options: .numeric)
                    == .orderedDescending
            }
            .flatMap(children)
            .map { $0.appendingPathComponent("claude.app/Contents/MacOS/claude") }
            .first { files.isExecutableFile(atPath: $0.path) && isSigned($0) }
    }

    private static func isSigned(_ url: URL) -> Bool {
        var code: SecStaticCode?
        var rule: SecRequirement?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess,
            SecRequirementCreateWithString(requirement as CFString, [], &rule) == errSecSuccess,
            let code, let rule
        else { return false }
        return SecStaticCodeCheckValidity(code, [], rule) == errSecSuccess
    }

    /// The command's output, or nil when it fails or takes over 30 seconds. It
    /// goes through a file, so a process left behind cannot hold the app.
    private static func run(_ claude: URL) -> Data? {
        let files = FileManager.default
        let folder = files.temporaryDirectory
            .appendingPathComponent("JaugeUtilisation-\(UUID().uuidString)")
        defer { try? files.removeItem(at: folder) }
        let output = folder.appendingPathComponent("usage.json")
        // Always the same working folder: Claude Code may remember each one.
        let work = Reading.folder
        guard
            (try? files.createDirectory(
                at: folder, withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700])) != nil,
            (try? files.createDirectory(at: work, withIntermediateDirectories: true)) != nil,
            files.createFile(atPath: output.path, contents: nil),
            let handle = try? FileHandle(forWritingTo: output)
        else { return nil }
        defer { try? handle.close() }

        let process = Process()
        process.executableURL = claude
        // No settings, mods or MCP servers, and no saved session.
        process.arguments = [
            "-p", "/usage", "--output-format", "json", "--no-session-persistence",
            "--setting-sources", "", "--strict-mcp-config",
        ]
        process.environment = [
            "HOME": files.homeDirectoryForCurrentUser.path,
            "USER": NSUserName(),
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
            "TMPDIR": files.temporaryDirectory.path,
            "DISABLE_AUTOUPDATER": "1",
        ]
        process.currentDirectoryURL = work
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = handle
        process.standardError = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        guard (try? process.run()) != nil else { return nil }

        if done.wait(timeout: .now() + 30) == .timedOut {
            process.terminate()
            if done.wait(timeout: .now() + 3) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
            }
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
        return try? Data(contentsOf: output)
    }
}
