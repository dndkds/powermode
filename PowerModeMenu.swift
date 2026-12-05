import Cocoa

enum PowerMode: String, CaseIterable {
    case eco = "eco"
    case stock = "stock"
    case balanced = "balanced"
    case max = "max"
    case ultra = "ultra"

    var title: String {
        switch self {
        case .eco: return "Эко / Батарея (10W, без Turbo)"
        case .stock: return "Сток (15W, тихий)"
        case .balanced: return "Баланс (25W/35W)"
        case .max: return "Максимум (35W/45W, 3.3+ ГГц)"
        case .ultra: return "Ультра (45W/60W, макс. кулер)"
        }
    }

    var symbolName: String {
        switch self {
        case .eco: return "battery.100"
        case .stock: return "leaf.fill"
        case .balanced: return "gauge.medium"
        case .max: return "bolt.fill"
        case .ultra: return "flame.fill"
        }
    }

    var mfcPreset: String {
        switch self {
        case .eco: return "Auto"
        case .stock: return "Auto"
        case .balanced: return "Unsaved:VU5TQVZFRHwyLGNwdWNvcmVhdmcsNTIsODI="
        case .max: return "Unsaved:VU5TQVZFRHwyLGNwdWNvcmVhdmcsNDUsNzU="
        case .ultra: return "Unsaved:VU5TQVZFRHwyLGNwdWNvcmVhdmcsMzUsNjU="
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var currentMode: PowerMode = .max
    var modeItems: [PowerMode: NSMenuItem] = [:]
    var prelaunchItem: NSMenuItem!
    var keepAliveTimer: Timer?
    var appCounts: [String: Int] = [:]

    let scriptPath: String = {
        let defaultPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads/MMIOShift/apply_mode.sh").path
        let candidates: [String?] = [
            Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("apply_mode.sh").path,
            Bundle.main.resourceURL?.appendingPathComponent("apply_mode.sh").path,
            "/usr/local/libexec/mmioshift/apply_mode.sh",
            defaultPath
        ]
        return candidates.compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0) } ?? defaultPath
    }()
    let prelaunchKey = "prelaunchEnabled"

    var supportDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("PowerModeMenu", isDirectory: true)
    }

    var jsonURL: URL { supportDir.appendingPathComponent("frequent_apps.json") }
    var txtURL: URL { supportDir.appendingPathComponent("frequent_apps.txt") }

    func sfIcon(_ name: String) -> NSImage? {
        let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        img?.isTemplate = true
        return img
    }

    func updateStatusIcon(for mode: PowerMode) {
        if let button = statusItem.button {
            button.image = sfIcon(mode.symbolName)
            button.title = ""
            button.toolTip = "PowerModeMenu — \(mode.title)"
        }
    }

    func loadFrequentApps() {
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: jsonURL),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: data) {
            appCounts = decoded
        }
    }

    func saveFrequentApps() {
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(appCounts) {
            try? data.write(to: jsonURL)
        }
        let top = topAppPaths(limit: 7).joined(separator: "\n")
        try? top.write(to: txtURL, atomically: true, encoding: .utf8)
    }

    func topAppPaths(limit: Int) -> [String] {
        let sorted = appCounts.sorted { $0.value > $1.value }.map { $0.key }
        if !sorted.isEmpty {
            return Array(sorted.prefix(limit))
        }
        return [
            "/Applications/Brave Browser.app",
            "/Applications/Firefox.app",
            "/Applications/Telegram.app",
            "/Applications/Antigravity.app",
            "/Applications/Obsidian.app",
            "/Applications/ChatGPT.app",
            "/Applications/Safari.app"
        ].filter { FileManager.default.fileExists(atPath: $0) }
    }

    func prewarmTopApps() {
        let paths = topAppPaths(limit: 7)
        DispatchQueue.global(qos: .background).async {
            for path in paths {
                let task = Process()
                task.launchPath = "/bin/bash"
                task.arguments = ["-c", "nice -n 20 find \"\(path)/Contents/MacOS\" \"\(path)/Contents/Frameworks\" -maxdepth 3 -type f 2>/dev/null | xargs cat >/dev/null 2>&1 || true"]
                try? task.run()
                task.waitUntilExit()
            }
        }
    }

    func prelaunchTopApps() {
        guard UserDefaults.standard.bool(forKey: prelaunchKey) else { return }
        let paths = topAppPaths(limit: 3)
        DispatchQueue.global(qos: .background).async {
            for path in paths {
                let task = Process()
                task.launchPath = "/usr/bin/open"
                task.arguments = ["-g", "-j", path]
                try? task.run()
                task.waitUntilExit()
            }
        }
    }

    func applyMacsFanControl(preset: String) {
        let cmd = """
        defaults write com.crystalidea.macsfancontrol ActivePreset "\(preset)"
        if pgrep -x "Macs Fan Control" >/dev/null; then
            killall "Macs Fan Control" >/dev/null 2>&1 || true
            sleep 0.4
            open -g -j -a "Macs Fan Control"
            sleep 0.8
            osascript -e 'tell application "System Events" to set visible of process "Macs Fan Control" to false' >/dev/null 2>&1 || true
        fi
        """
        let task = Process()
        task.launchPath = "/bin/bash"
        task.arguments = ["-c", cmd]
        task.launch()
        task.waitUntilExit()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadFrequentApps()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusIcon(for: currentMode)

        let menu = NSMenu()
        let header = NSMenuItem(title: "Режим питания CPU", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(NSMenuItem.separator())

        for mode in PowerMode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(selectMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.image = sfIcon(mode.symbolName)
            item.state = (mode == currentMode) ? .on : .off
            modeItems[mode] = item
            menu.addItem(item)
        }

        menu.addItem(NSMenuItem.separator())

        let isPrelaunch = UserDefaults.standard.bool(forKey: prelaunchKey)
        prelaunchItem = NSMenuItem(title: "Держать частые программы в памяти", action: #selector(togglePrelaunch(_:)), keyEquivalent: "")
        prelaunchItem.target = self
        prelaunchItem.image = sfIcon("memorychip")
        prelaunchItem.state = isPrelaunch ? .on : .off
        menu.addItem(prelaunchItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Выход", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        quitItem.image = sfIcon("xmark.circle")
        menu.addItem(quitItem)

        statusItem.menu = menu

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(onWake), name: NSWorkspace.didWakeNotification, object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(onAppActivate(_:)), name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        keepAliveTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.currentMode == .max || self.currentMode == .ultra {
                self.reapplyCurrentModeSilently()
            }
        }

        prewarmTopApps()
        if isPrelaunch {
            prelaunchTopApps()
        }
    }

    @objc func togglePrelaunch(_ sender: NSMenuItem) {
        let newVal = !UserDefaults.standard.bool(forKey: prelaunchKey)
        UserDefaults.standard.set(newVal, forKey: prelaunchKey)
        sender.state = newVal ? .on : .off
        if newVal {
            prelaunchTopApps()
        }
    }

    @objc func onWake() {
        reapplyCurrentModeSilently()
        prewarmTopApps()
    }

    @objc func onAppActivate(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        if let bundlePath = app.bundleURL?.path, bundlePath.hasPrefix("/Applications/"), !bundlePath.contains("PowerModeMenu.app") {
            appCounts[bundlePath, default: 0] += 1
            saveFrequentApps()
        }
        guard currentMode == .ultra else { return }
        let pid = app.processIdentifier
        DispatchQueue.global(qos: .background).async {
            let task = Process()
            task.launchPath = "/usr/sbin/taskpolicy"
            task.arguments = ["-B", "-p", "\(pid)"]
            try? task.run()
            task.waitUntilExit()
        }
    }

    func reapplyCurrentModeSilently() {
        DispatchQueue.global(qos: .background).async {
            let task = Process()
            task.launchPath = "/usr/bin/sudo"
            task.arguments = ["-n", self.scriptPath, self.currentMode.rawValue, "keepalive"]
            try? task.run()
            task.waitUntilExit()
        }
    }

    @objc func selectMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = PowerMode(rawValue: raw) else { return }

        let task = Process()
        task.launchPath = "/usr/bin/sudo"
        task.arguments = [scriptPath, mode.rawValue]

        let pipe = Pipe()
        task.standardError = pipe
        task.launch()
        task.waitUntilExit()

        if task.terminationStatus == 0 {
            currentMode = mode
            for (m, item) in modeItems {
                item.state = (m == mode) ? .on : .off
            }
            updateStatusIcon(for: mode)
            applyMacsFanControl(preset: mode.mfcPreset)
            if mode == .ultra {
                prelaunchTopApps()
            }
        } else {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let err = String(data: data, encoding: .utf8) ?? "Ошибка"
            if !err.contains("User canceled") && !err.contains("-128") {
                let alert = NSAlert()
                alert.messageText = "Не удалось переключить режим"
                alert.informativeText = err
                alert.runModal()
            }
        }
    }

    @objc func quitApp() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
