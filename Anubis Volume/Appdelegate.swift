import Cocoa
import Carbon

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    var webSocketClient: WebSocketClient?
    var currentValue: Int = -400 {
        didSet {
            updateMenuTitle()
            webSocketClient?.sendValue(currentValue)
        }
    }
    
    var eventMonitor: Any?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon - makes it a menu bar only app
        NSApp.setActivationPolicy(.accessory)
        
        // Create menu bar item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            let dbValue = Double(currentValue) / 10.0
            let valueString = String(format: "%.1f", dbValue)
            let attributedString = NSMutableAttributedString(string: valueString, attributes: [
                .font: NSFont.menuBarFont(ofSize: 0)
            ])
            
            let dbString = NSAttributedString(string: "dB", attributes: [
                .font: NSFont.systemFont(ofSize: 10)
            ])
            
            attributedString.append(dbString)
            button.attributedTitle = attributedString
        }
        
        // Create menu
        let menu = NSMenu()
        
        let dbValue = Double(currentValue) / 10.0
        let valueItem = NSMenuItem(title: String(format: "Current Value: %.1f dB", dbValue), action: nil, keyEquivalent: "")
        valueItem.isEnabled = false
        menu.addItem(valueItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let wsStatusItem = NSMenuItem(title: "WebSocket: Disconnected", action: nil, keyEquivalent: "")
        wsStatusItem.tag = 100 // Tag to find it later
        wsStatusItem.isEnabled = false
        menu.addItem(wsStatusItem)
        
        menu.addItem(NSMenuItem.separator())
        
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        
        statusItem?.menu = menu
        
        // Initialize WebSocket client
        webSocketClient = WebSocketClient()
        webSocketClient?.onConnectionChange = { [weak self] isConnected in
            self?.updateConnectionStatus(isConnected: isConnected)
        }
        webSocketClient?.connect()
        
        // Request accessibility permissions
        requestAccessibilityPermissions()
        
        // Set up global event monitor for F10 and F11
        setupGlobalKeyMonitor()
    }
    
    func requestAccessibilityPermissions() {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true]
        let accessEnabled = AXIsProcessTrustedWithOptions(options)
        
        if !accessEnabled {
            print("Accessibility permissions not granted")
            
            // Show an alert to the user
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "Accessibility Permission Required"
                alert.informativeText = "This app needs accessibility permissions to monitor keyboard shortcuts (F18/F19).\n\nPlease:\n1. Click 'Open System Settings'\n2. Enable '\(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "KeyListenerApp")' in the Accessibility list\n3. Restart the app"
                alert.alertStyle = .warning
                alert.addButton(withTitle: "Open System Settings")
                alert.addButton(withTitle: "Quit")
                
                let response = alert.runModal()
                if response == .alertFirstButtonReturn {
                    // Open System Settings to Accessibility pane
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                } else {
                    NSApplication.shared.terminate(nil)
                }
            }
        } else {
            print("Accessibility permissions granted")
        }
    }
    
    func setupGlobalKeyMonitor() {
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyEvent(event)
        }
        
        // Also monitor local events (when app is focused)
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyEvent(event)
            return event
        }
    }
    
    func handleKeyEvent(_ event: NSEvent) {
        // F18 keyCode = 79, F19 keyCode = 80
        switch event.keyCode {
        case 79: // F18 - decrease
            if currentValue > -700 {
                currentValue -= 50
            }
        case 80: // F19 - increase
            if currentValue < -100 {
                currentValue += 50
            }
        default:
            break
        }
    }
    
    func updateMenuTitle() {
        let dbValue = Double(currentValue) / 10.0
        
        if let button = statusItem?.button {
            // Create attributed string with smaller "dB"
            let valueString = String(format: "%.1f", dbValue)
            let attributedString = NSMutableAttributedString(string: valueString, attributes: [
                .font: NSFont.menuBarFont(ofSize: 0) // Default menu bar font size
            ])
            
            let dbString = NSAttributedString(string: "dB", attributes: [
                .font: NSFont.systemFont(ofSize: 10) // Smaller font for "dB"
            ])
            
            attributedString.append(dbString)
            button.attributedTitle = attributedString
        }
        
        // Update menu item as well
        if let menu = statusItem?.menu,
           let valueItem = menu.items.first {
            valueItem.title = String(format: "Current Value: %.1f dB", dbValue)
        }
    }
    
    func updateConnectionStatus(isConnected: Bool) {
        if let menu = statusItem?.menu,
           let wsItem = menu.items.first(where: { $0.tag == 100 }) {
            wsItem.title = "WebSocket: \(isConnected ? "Connected" : "Disconnected")"
        }
    }
    
    @objc func quit() {
        NSApplication.shared.terminate(nil)
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
        webSocketClient?.disconnect()
    }
}
