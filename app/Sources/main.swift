import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private var timer: Timer?
    private var directTimer: Timer?
    private var reading: Reading?
    private var isFetching = false
    private var failure: DirectUsage.Failure?
    private let menu = NSMenu()

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.imagePosition = .imageLeading
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        refresh()

        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        fetch()
        let directTimer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            self?.fetch()
        }
        directTimer.tolerance = 5
        RunLoop.main.add(directTimer, forMode: .common)
        self.directTimer = directTimer
    }

    @objc private func fetch() {
        guard !isFetching else { return }
        isFetching = true
        DispatchQueue.global(qos: .utility).async {
            let result = DirectUsage.fetch()
            DispatchQueue.main.async {
                self.isFetching = false
                switch result {
                case .success(let direct):
                    direct.save(to: Reading.directURL)
                    // Shown even if the file could not be written.
                    if direct.at > (self.reading?.at ?? 0) { self.reading = direct.keepingHighest(of: self.reading) }
                    self.failure = nil
                case .failure(let failure):
                    self.failure = failure
                }
                self.refresh()
            }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) { refresh() }

    private func refresh() {
        if let latest = Reading.latest(), latest.at > (reading?.at ?? 0) {
            reading = latest.keepingHighest(of: reading)
        }
        let summary = Summary(reading, now: Date())
        let title = summary.percent.map { "\($0) %" } ?? "–"
        item.button?.image = gaugeImage(percent: summary.percent)
        item.button?.title = " " + title
        item.button?.setAccessibilityLabel("Utilisation de Claude : \(title)")

        menu.removeAllItems()
        for line in summary.lines + (failure.map { [$0.rawValue] } ?? []) {
            let row = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            row.isEnabled = false
            menu.addItem(row)
        }
        menu.addItem(.separator())
        let update = NSMenuItem(
            title: isFetching ? "Actualisation…" : "Actualiser maintenant",
            action: #selector(fetch), keyEquivalent: "r")
        update.target = self
        update.isEnabled = !isFetching
        menu.addItem(update)
        menu.addItem(
            NSMenuItem(
                title: "Quitter la jauge", action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"))
    }
}

// Checks without the menu bar:
//   --status <reading.json> <epoch seconds>   prints what would be shown
//   --parse <usage.txt> <epoch seconds>       reads a saved /usage answer
//   --fetch                                   runs /usage once, saves nothing
//   --render <percent> <out.png>              draws the gauge large
let args = CommandLine.arguments
if args.count == 4, args[1] == "--status", let now = Double(args[3]) {
    let summary = Summary(
        Reading.load(URL(fileURLWithPath: args[2])), now: Date(timeIntervalSince1970: now))
    print(summary.percent.map { "\($0) %" } ?? "–")
    summary.lines.forEach { print($0) }
} else if args.count == 4, args[1] == "--parse", let now = Double(args[3]) {
    let text = (try? String(contentsOfFile: args[2], encoding: .utf8)) ?? ""
    let date = Date(timeIntervalSince1970: now)
    if let reading = DirectUsage.parse(text, now: date) {
        for limit in reading.limits {
            print(limit.kind, limit.percentUsed, limit.resetsAt ?? "-")
        }
    } else {
        print("refusé")
    }
} else if args.count == 2, args[1] == "--fetch" {
    print(DirectUsage.findClaude()?.path ?? "Claude Code introuvable")
    switch DirectUsage.fetch() {
    case .success(let reading):
        Summary(reading, now: Date()).lines.forEach { print($0) }
    case .failure(let failure):
        print(failure.rawValue)
    }
} else if args.count == 4, args[1] == "--render", let percent = Int(args[2]) {
    // Light on the left, dark on the right, each over its own background.
    let image = NSImage(size: NSSize(width: 400, height: 200), flipped: false) { _ in
        for (x, name) in [(0, NSAppearance.Name.aqua), (200, .darkAqua)] {
            NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill()
                NSRect(x: x, y: 0, width: 200, height: 200).fill()
                gaugeImage(percent: percent, size: 180)
                    .draw(in: NSRect(x: x + 10, y: 10, width: 180, height: 180))
            }
        }
        return true
    }
    let png = image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?
        .representation(using: .png, properties: [:])
    try png!.write(to: URL(fileURLWithPath: args[3]))
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
