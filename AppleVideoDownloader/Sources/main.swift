import AppKit
import Foundation
import UserNotifications

// MARK: - Constants

private let kAudioExtensions = [".m4a", ".aac", ".mp3", ".opus", ".ogg"]
private let kProgressRegex   = try! NSRegularExpression(pattern: #"(\d+\.?\d*)%"#)

// MARK: - Helpers

/// Fetches the apple.com page and returns the first .m3u8 stream URL found, or nil.
func findM3U8(in pageURL: URL) -> URL? {
    var request = URLRequest(url: pageURL, timeoutInterval: 15)
    request.setValue(
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
        forHTTPHeaderField: "User-Agent"
    )
    let sem = DispatchSemaphore(value: 0)
    var result: URL?
    URLSession.shared.dataTask(with: request) { data, _, _ in
        defer { sem.signal() }
        guard let data, let html = String(data: data, encoding: .utf8) else { return }
        let pattern = #"["']([^"']*\.m3u8[^"']*?)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return }
        let ns = NSRange(html.startIndex..., in: html)
        if let match = regex.firstMatch(in: html, range: ns),
           let r = Range(match.range(at: 1), in: html) {
            let raw = String(html[r])
            result = raw.hasPrefix("http")
                ? URL(string: raw)
                : URL(string: "https://www.apple.com" + raw)
        }
    }.resume()
    sem.wait()
    return result
}

/// Derives a safe filename slug from a URL's last two path components.
func slugFrom(url: URL) -> String {
    let parts = url.pathComponents.filter { $0 != "/" }
    let raw   = parts.count >= 2 ? parts.suffix(2).joined(separator: "-") : parts.last ?? "apple-video"
    return String(raw.split(separator: "?").first ?? Substring(raw)).prefix(60).description
}

/// Finds an executable by checking known Homebrew paths, then asking the login shell.
func findTool(_ name: String) -> String? {
    let prefixPaths = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin"]
    let extras = name == "yt-dlp" ? ["\(NSHomeDirectory())/.local/bin"] : []
    for dir in prefixPaths + extras {
        let path = "\(dir)/\(name)"
        if FileManager.default.isExecutableFile(atPath: path) { return path }
    }
    // Fallback: ask a login shell (inherits Homebrew PATH)
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
    proc.arguments = ["-lc", "which \(name)"]
    let pipe = Pipe()
    proc.standardOutput = pipe
    proc.standardError  = Pipe()
    try? proc.run(); proc.waitUntilExit()
    let found = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return found.isEmpty ? nil : found
}

/// Parses a percentage value from a yt-dlp progress line, e.g. "[download]  47.3% of …"
func parsePercent(from line: String) -> Int? {
    guard line.contains("[download]") else { return nil }
    let ns = NSRange(line.startIndex..., in: line)
    guard let match = kProgressRegex.firstMatch(in: line, range: ns),
          let r = Range(match.range(at: 1), in: line),
          let val = Double(line[r]) else { return nil }
    return Int(val)
}

// MARK: - URL Input Panel

/// A floating panel that becomes key immediately, giving the text field focus
/// so ⌘V works without any mouse interaction.
final class URLInputPanel: NSPanel, NSWindowDelegate {

    private let textField  = NSTextField()
    private var completion : ((String?) -> Void)?
    private var consumed   = false   // prevent double-firing

    // MARK: Public

    static func prompt(completion: @escaping (String?) -> Void) {
        let panel = URLInputPanel(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 120),
            styleMask: [.titled, .closable],   // NOT .nonactivatingPanel — we need key focus
            backing: .buffered,
            defer: false
        )
        panel.title      = "Apple Video Downloader"
        panel.completion = completion
        panel.buildUI()
        panel.delegate   = panel
        panel.center()
        panel.level      = .floating
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(panel.textField)   // must follow makeKeyAndOrderFront
    }

    // MARK: Private

    private func buildUI() {
        let root = NSView()

        let label = NSTextField(labelWithString: "Paste an apple.com page URL:")
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 13)
        root.addSubview(label)

        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.placeholderString = "https://www.apple.com/…"
        textField.font        = .systemFont(ofSize: 13)
        textField.bezelStyle  = .roundedBezel
        textField.isEditable  = true
        textField.isSelectable = true
        textField.target      = self
        textField.action      = #selector(submit)
        root.addSubview(textField)

        let cancelBtn = NSButton(title: "Cancel", target: self, action: #selector(cancel))
        cancelBtn.translatesAutoresizingMaskIntoConstraints = false
        cancelBtn.bezelStyle = .rounded
        root.addSubview(cancelBtn)

        let downloadBtn = NSButton(title: "Download", target: self, action: #selector(submit))
        downloadBtn.translatesAutoresizingMaskIntoConstraints = false
        downloadBtn.bezelStyle    = .rounded
        downloadBtn.keyEquivalent = "\r"
        root.addSubview(downloadBtn)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: root.topAnchor, constant: 20),
            label.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),

            textField.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 8),
            textField.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            textField.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            textField.heightAnchor.constraint(equalToConstant: 24),

            downloadBtn.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 16),
            downloadBtn.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            downloadBtn.widthAnchor.constraint(equalToConstant: 100),
            downloadBtn.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),

            cancelBtn.centerYAnchor.constraint(equalTo: downloadBtn.centerYAnchor),
            cancelBtn.trailingAnchor.constraint(equalTo: downloadBtn.leadingAnchor, constant: -8),
            cancelBtn.widthAnchor.constraint(equalToConstant: 90),
        ])

        contentView = root
    }

    // Re-assert first-responder if the window regains focus (e.g. user switched away and back)
    func windowDidBecomeKey(_ notification: Notification) {
        makeFirstResponder(textField)
    }

    @objc private func submit() {
        guard !consumed else { return }
        consumed = true
        let url = textField.stringValue
        orderOut(nil)
        completion?(url); completion = nil
    }

    @objc private func cancel() {
        guard !consumed else { return }
        consumed = true
        orderOut(nil)
        completion?(nil); completion = nil
    }

    func windowWillClose(_ notification: Notification) { cancel() }
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem  : NSStatusItem!
    private var isDownloading = false

    /// Which phase yt-dlp is currently in — drives the status bar icon.
    private enum DownloadPhase { case video, audio, merge }
    private var phase: DownloadPhase = .video

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        setStatusIdle()
        buildMenu()
    }

    // MARK: Menu

    private func buildMenu() {
        let menu = NSMenu()

        let download = NSMenuItem(
            title: "Download Apple Video…",
            action: #selector(startDownload),
            keyEquivalent: ""
        )
        download.target = self
        menu.addItem(download)
        menu.addItem(.separator())

        let openFolder = NSMenuItem(
            title: "Open Downloads Folder",
            action: #selector(openDownloads),
            keyEquivalent: ""
        )
        openFolder.target = self
        menu.addItem(openFolder)
        menu.addItem(.separator())

        menu.addItem(NSMenuItem(
            title: "Quit",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))

        statusItem.menu = menu
    }

    // MARK: Status bar helpers

    private func setStatusIdle() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let img = NSImage(systemSymbolName: "arrow.down.to.line",
                                 accessibilityDescription: "Download") {
                let sized = img.withSymbolConfiguration(
                    NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
                )!
                sized.isTemplate = true
                self.statusItem.button?.image         = sized
                self.statusItem.button?.title         = ""
                self.statusItem.button?.imagePosition = .imageOnly
            } else {
                self.statusItem.button?.title = "⬇"
            }
        }
    }

    private func setStatusText(_ text: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.statusItem.button?.image         = nil
            self.statusItem.button?.title         = text
            self.statusItem.button?.imagePosition = .noImage
        }
    }

    // MARK: Download

    @objc private func startDownload() {
        guard !isDownloading else {
            showAlert(title: "Already downloading",
                      message: "Please wait for the current download to finish.")
            return
        }

        URLInputPanel.prompt { [weak self] rawURL in
            guard let self, let rawURL, !rawURL.isEmpty else { return }

            guard rawURL.hasPrefix("https://www.apple.com") ||
                  rawURL.hasPrefix("http://www.apple.com"),
                  let pageURL = URL(string: rawURL) else {
                self.showAlert(title: "Invalid URL",
                               message: "Please paste a URL that starts with https://www.apple.com")
                return
            }

            self.isDownloading = true
            self.phase = .video
            self.setStatusText("🔍")

            DispatchQueue.global(qos: .userInitiated).async { self.runDownload(pageURL: pageURL) }
        }
    }

    private func runDownload(pageURL: URL) {
        defer { isDownloading = false; setStatusIdle() }

        // 1. Locate tools
        guard let ytdlp = findTool("yt-dlp") else {
            notify(title: "Tool missing",
                   message: "yt-dlp not found. Open Terminal and run: brew install yt-dlp")
            return
        }
        guard let ffmpeg = findTool("ffmpeg") else {
            notify(title: "Tool missing",
                   message: "ffmpeg not found. Open Terminal and run: brew install ffmpeg")
            return
        }

        // 2. Find stream URL (falls back to the page URL itself)
        let streamURL = findM3U8(in: pageURL) ?? pageURL

        // 3. Build output path
        let slug      = slugFrom(url: pageURL)
        let downloads = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads")
        let outPath   = downloads.appendingPathComponent("\(slug).%(ext)s").path

        // 4. Run yt-dlp
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: ytdlp)
        proc.arguments = [
            streamURL.absoluteString,
            "--output",               outPath,
            "--no-playlist",
            "--merge-output-format",  "mp4",
            "--ffmpeg-location",      ffmpeg,  // explicit path — no PATH dependency
            "--newline",                        // one progress line per update
        ]

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError  = errPipe

        // Parse yt-dlp stdout for phase and progress updates.
        //
        // yt-dlp phases (in order):
        //   [download] Destination: <file>  → sets phase (video or audio)
        //   [download]  47.3% of …          → progress within current phase
        //   [Merger]  …                     → ffmpeg merging video + audio
        //
        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self else { return }
            guard let text = String(data: handle.availableData, encoding: .utf8),
                  !text.isEmpty else { return }

            for line in text.components(separatedBy: "\n") {
                let lower = line.lowercased()

                // Phase detection: "Destination" lines tell us what's being downloaded
                if line.contains("[download]") && lower.contains("destination:") {
                    let isAudio = kAudioExtensions.contains(where: { lower.contains($0) })
                               || lower.contains("audio")
                    self.phase = isAudio ? .audio : .video
                    continue
                }

                // Merge phase
                if lower.contains("[merger]") {
                    self.phase = .merge
                    self.setStatusText("🎞️  merging…")
                    continue
                }

                // Progress percentage
                if let pct = parsePercent(from: line) {
                    switch self.phase {
                    case .video: self.setStatusText("🎬  \(pct)%")
                    case .audio: self.setStatusText("🔊  \(pct)%")
                    case .merge: break  // already shown above
                    }
                }
            }
        }

        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            outPipe.fileHandleForReading.readabilityHandler = nil
            notify(title: "Launch error", message: error.localizedDescription)
            return
        }
        outPipe.fileHandleForReading.readabilityHandler = nil

        // 5. Report result
        if proc.terminationStatus == 0 {
            // Show "Done!" briefly, then revert to idle icon
            setStatusText("✅  Done!")
            DispatchQueue.global().asyncAfter(deadline: .now() + 3) { self.setStatusIdle() }

            let saved = (try? FileManager.default.contentsOfDirectory(atPath: downloads.path))?
                .filter { $0.hasPrefix(slug) && !$0.hasSuffix(".part") && !$0.hasSuffix(".ytdl") }
                .first(where: { $0.hasSuffix(".mp4") })
                ?? "\(slug).mp4"
            notify(title: "Done! ✅", message: "Saved to Downloads: \(saved)")
        } else {
            let stderr = String(
                data: errPipe.fileHandleForReading.readDataToEndOfFile(),
                encoding: .utf8
            ) ?? ""
            notify(title: "Download failed ❌", message: String(stderr.suffix(300)))
        }
    }

    // MARK: Actions

    @objc private func openDownloads() {
        NSWorkspace.shared.open(
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        )
    }

    // MARK: UI helpers

    private func showAlert(title: String, message: String) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText     = title
            alert.informativeText = message
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    private func notify(title: String, message: String) {
        let content          = UNMutableNotificationContent()
        content.title        = "Apple Video Downloader"
        content.subtitle     = title
        content.body         = message
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        )
    }
}

// MARK: - Entry point

let app      = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
