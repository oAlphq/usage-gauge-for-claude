import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private var timer: Timer?
    private var reading: Reading?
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
    }

    func menuNeedsUpdate(_ menu: NSMenu) { refresh() }

    private func refresh() {
        if let latest = Reading.load(Reading.defaultURL) { reading = latest }
        let summary = Summary(reading, now: Date())
        let title = summary.percent.map { "\($0) %" } ?? "–"
        item.button?.image = gaugeImage(percent: summary.percent)
        item.button?.title = " " + title
        item.button?.setAccessibilityLabel("Utilisation de Claude : \(title)")

        menu.removeAllItems()
        for line in summary.lines {
            let row = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            row.isEnabled = false
            menu.addItem(row)
        }
        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(
                title: "Quitter la jauge", action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"))
    }
}

// Checks without the menu bar:
//   --status <reading.json> <epoch seconds>   prints what would be shown
//   --render <percent> <out.png>              draws the gauge large
let args = CommandLine.arguments
if args.count == 4, args[1] == "--status", let now = Double(args[3]) {
    let summary = Summary(
        Reading.load(URL(fileURLWithPath: args[2])), now: Date(timeIntervalSince1970: now))
    print(summary.percent.map { "\($0) %" } ?? "–")
    summary.lines.forEach { print($0) }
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
