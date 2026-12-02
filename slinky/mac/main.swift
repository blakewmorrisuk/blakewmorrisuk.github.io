// Slinky for macOS: a transparent, click-through board that floats over every app.
// Hold Control+Option to grab it; let go and clicks pass straight through again.
// The board itself is ../index.html running in a WKWebView.

import Cocoa
import WebKit

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class SlinkyWebView: WKWebView {
    // The first click on an inactive window still lands on the board.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class SlinkyApp: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private var window: OverlayWindow!
    private var web: SlinkyWebView!
    private var statusItem: NSStatusItem!
    private var hideItem: NSMenuItem!
    private var pinItem: NSMenuItem!
    private var timer: Timer?

    private var shown = true
    private var pinned = false
    private var busy = false          // the page is mid-drag or mid-typing
    private var active = false        // the window is catching the mouse
    private var engaged = false       // we took focus from another app
    private var chordSince: Date?
    private var previousApp: NSRunningApplication?
    private var lastMouse = NSPoint(x: -1, y: -1)

    private lazy var saveURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Slinky", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("board.json")
    }()

    // MARK: launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildMainMenu()
        buildWindow()
        buildStatusItem()
        let t = Timer(timeInterval: 1.0 / 60.0, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    private func screenFrame() -> NSRect {
        (NSScreen.screens.first ?? NSScreen.main)?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private func buildWindow() {
        let frame = screenFrame()
        window = OverlayWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating      // above app windows, below the menu bar, so the menu bar icon always works
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.acceptsMouseMovedEvents = true

        let contents = WKUserContentController()
        contents.add(self, name: "slinky")
        var boot = "window.SLINKY_NATIVE = true;"
        if let data = try? Data(contentsOf: saveURL),
           let text = String(data: data, encoding: .utf8),
           let json = try? JSONSerialization.data(withJSONObject: [text], options: []),
           let literal = String(data: json, encoding: .utf8) {
            boot += "window.SLINKY_SAVED_TEXT = \(literal)[0];"
        }
        contents.addUserScript(WKUserScript(source: boot, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let config = WKWebViewConfiguration()
        config.userContentController = contents

        web = SlinkyWebView(frame: NSRect(origin: .zero, size: frame.size), configuration: config)
        web.setValue(false, forKey: "drawsBackground")
        web.autoresizingMask = [.width, .height]
        web.navigationDelegate = self
        window.contentView = web

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        window.orderFrontRegardless()
    }

    private func buildMainMenu() {
        // Never shown (this is a menu bar app), but it is what makes Cut, Copy, Paste
        // and Select All work while you type in a box. Undo stays with the page.
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Slinky", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        NSApp.mainMenu = main
    }

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            var image: NSImage?
            if #available(macOS 11.0, *) {
                image = NSImage(systemSymbolName: "point.3.connected.trianglepath.dotted",
                                accessibilityDescription: "Slinky")
            }
            if let image = image {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "Slinky"
            }
        }
        let menu = NSMenu()
        let info = NSMenuItem(title: "Hold ⌃⌥ to grab the board", action: nil, keyEquivalent: "")
        info.isEnabled = false
        menu.addItem(info)
        menu.addItem(.separator())
        hideItem = item("Hide Board", #selector(toggleShown))
        menu.addItem(hideItem)
        pinItem = item("Keep Board Grabbed", #selector(togglePinned))
        menu.addItem(pinItem)
        menu.addItem(.separator())
        menu.addItem(item("Clear Board…", #selector(clearBoard)))
        menu.addItem(item("Reveal Save File", #selector(revealSave)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Slinky", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: "")
        it.target = self
        return it
    }

    // MARK: hold-to-grab

    // Polling the modifier keys needs no Accessibility permission.
    @objc private func tick() {
        let flags = NSEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let chord = flags.contains(.control) && flags.contains(.option) && !flags.contains(.command)
        if chord {
            if chordSince == nil { chordSince = Date() }
        } else {
            chordSince = nil
        }
        let held = chordSince.map { Date().timeIntervalSince($0) > 0.12 } ?? false
        let want = shown && (held || busy || pinned)
        if want != active { setActive(want) }
        if shown && !active { feedPointer() }
    }

    // While the board lets clicks through it gets no mouse events, so hand it the cursor
    // position. Hovering over a box with more text than fits still opens it up.
    private func feedPointer() {
        let p = NSEvent.mouseLocation
        if p == lastMouse { return }
        lastMouse = p
        let f = window.frame
        let x = Int((p.x - f.minX).rounded()), y = Int((f.maxY - p.y).rounded())
        web.evaluateJavaScript("window.slinky && window.slinky.pointer(\(x), \(y))", completionHandler: nil)
    }

    private func setActive(_ on: Bool) {
        active = on
        window.ignoresMouseEvents = !on
        if on && !engaged {
            // Remember who had focus before the grab, while that app is still frontmost.
            let front = NSWorkspace.shared.frontmostApplication
            previousApp = front != NSRunningApplication.current ? front : nil
        }
        web.evaluateJavaScript("window.slinky && window.slinky.setActive(\(on))", completionHandler: nil)
        // Holding the chord alone takes no focus, so a ⌃⌥ shortcut meant for another app still reaches it.
        // Focus moves only when you actually click the board (see engage), and goes back when you let go.
        if !on {
            if engaged, let prev = previousApp, prev != NSRunningApplication.current {
                prev.activate(options: [])
            }
            engaged = false
            previousApp = nil
        }
    }

    private func engage() {
        guard !engaged else { return }
        engaged = true
        if previousApp == nil {
            let front = NSWorkspace.shared.frontmostApplication
            if front != NSRunningApplication.current { previousApp = front }
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: page bridge

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "busy":
            busy = (body["value"] as? Bool) ?? false
            tick()
        case "engage":
            engage()
        case "save":
            if let data = body["data"] as? String {
                try? data.write(to: saveURL, atomically: true, encoding: .utf8)
            }
        default:
            break
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        web.evaluateJavaScript("window.slinky && window.slinky.setActive(\(active))", completionHandler: nil)
    }

    // MARK: menu actions

    @objc private func toggleShown() {
        shown.toggle()
        if shown { window.orderFrontRegardless() } else { window.orderOut(nil) }
        hideItem.title = shown ? "Hide Board" : "Show Board"
        tick()
    }

    @objc private func togglePinned() {
        pinned.toggle()
        pinItem.state = pinned ? .on : .off
        tick()
    }

    @objc private func clearBoard() {
        let alert = NSAlert()
        alert.messageText = "Clear the board?"
        alert.informativeText = "Every box and line will be removed. Hold ⌃⌥ and press ⌘Z to undo."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            web.evaluateJavaScript("window.slinky && window.slinky.clear()", completionHandler: nil)
        }
    }

    @objc private func revealSave() {
        if !FileManager.default.fileExists(atPath: saveURL.path) {
            try? "{}".write(to: saveURL, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.activateFileViewerSelecting([saveURL])
    }

    @objc private func screensChanged() {
        window.setFrame(screenFrame(), display: true)
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = SlinkyApp()
    app.delegate = delegate
    app.run()
}
