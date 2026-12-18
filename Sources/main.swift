// Mirror : un miroir caméra dans la barre des menus, pour vérifier sa tête et son cadrage avant
// une réunion. Un clic ouvre l'image de la caméra, en miroir, sous l'icône ; un autre clic, Échap
// ou un clic ailleurs la referme et coupe la caméra. Aucune photo, aucun enregistrement.
import AppKit
import AVFoundation
import ServiceManagement

let previewWidth: CGFloat = 400
let selectedCameraKey = "selectedCameraID"
let gridKey = "showGrid"

/// Vue qui montre le flux de la caméra, en miroir comme un vrai miroir, avec une grille de
/// cadrage en tiers en option.
final class PreviewView: NSView {
    let previewLayer: AVCaptureVideoPreviewLayer
    private let gridLayer = CAShapeLayer()
    var showGrid = false { didSet { gridLayer.isHidden = !showGrid } }

    init(session: AVCaptureSession) {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: NSRect(x: 0, y: 0, width: previewWidth, height: previewWidth * 9 / 16))
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        previewLayer.videoGravity = .resizeAspectFill
        layer?.addSublayer(previewLayer)
        gridLayer.strokeColor = NSColor.white.withAlphaComponent(0.45).cgColor
        gridLayer.lineWidth = 1
        gridLayer.isHidden = true
        layer?.addSublayer(gridLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        previewLayer.frame = bounds
        gridLayer.frame = bounds
        let path = CGMutablePath()
        for i in 1...2 {
            let x = bounds.width * CGFloat(i) / 3, y = bounds.height * CGFloat(i) / 3
            path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: bounds.height))
            path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: bounds.width, y: y))
        }
        gridLayer.path = path
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let session = AVCaptureSession()
    private let popover = NSPopover()
    private var previewView: PreviewView!
    private var currentInput: AVCaptureDeviceInput?
    private let sessionQueue = DispatchQueue(label: "mirror.session")

    func applicationDidFinishLaunching(_ notification: Notification) {
        previewView = PreviewView(session: session)
        previewView.showGrid = UserDefaults.standard.bool(forKey: gridKey)
        let controller = NSViewController()
        controller.view = previewView
        popover.contentViewController = controller
        popover.contentSize = previewView.frame.size
        popover.behavior = .transient
        popover.delegate = self

        if let button = statusItem.button {
            let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
                HandMirror.draw(in: rect, color: .black)
                return true
            }
            image.isTemplate = true
            image.accessibilityDescription = "Mirror"
            button.image = image
            button.toolTip = "Mirror : clic pour se voir, clic droit pour les réglages"
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    // MARK: - Ouverture et fermeture

    @objc private func statusClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showSettingsMenu()
        } else if popover.isShown {
            popover.performClose(nil)
        } else {
            open()
        }
    }

    private func open() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startCamera()
            if let button = statusItem.button {
                popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                NSApp.activate(ignoringOtherApps: true)
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted { DispatchQueue.main.async { self.open() } }
            }
        default:
            showCameraDeniedAlert()
        }
    }

    func popoverDidClose(_ notification: Notification) {
        // La caméra ne reste jamais allumée quand le miroir est fermé.
        sessionQueue.async { self.session.stopRunning() }
    }

    // MARK: - Caméra

    private func cameras() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .continuityCamera, .external],
            mediaType: .video, position: .unspecified
        ).devices
    }

    private func preferredCamera() -> AVCaptureDevice? {
        let all = cameras()
        if let id = UserDefaults.standard.string(forKey: selectedCameraKey),
           let saved = all.first(where: { $0.uniqueID == id }) { return saved }
        return all.first(where: { $0.deviceType == .builtInWideAngleCamera }) ?? all.first
    }

    private func startCamera() {
        guard let device = preferredCamera() else { return }
        sessionQueue.async {
            if self.currentInput?.device.uniqueID != device.uniqueID {
                self.session.beginConfiguration()
                if let old = self.currentInput { self.session.removeInput(old) }
                if let input = try? AVCaptureDeviceInput(device: device), self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.currentInput = input
                }
                self.session.sessionPreset = .high
                self.session.commitConfiguration()
            }
            if let connection = self.previewView.previewLayer.connection, connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    // MARK: - Réglages (clic droit)

    private func showSettingsMenu() {
        let menu = NSMenu()
        let current = preferredCamera()?.uniqueID
        let all = cameras()
        if all.count > 1 {
            let header = NSMenuItem(title: "Caméra", action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for device in all {
                let entry = item(device.localizedName, #selector(cameraChosen(_:)))
                entry.representedObject = device.uniqueID
                entry.state = device.uniqueID == current ? .on : .off
                entry.indentationLevel = 1
                menu.addItem(entry)
            }
            menu.addItem(.separator())
        }
        let grid = item("Grille de cadrage", #selector(toggleGrid))
        grid.state = previewView.showGrid ? .on : .off
        menu.addItem(grid)
        let login = item("Ouvrir à la connexion", #selector(toggleLoginItem))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(item("Quitter Mirror", #selector(quitClicked)))

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        return entry
    }

    @objc private func cameraChosen(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.representedObject as? String, forKey: selectedCameraKey)
        if popover.isShown { startCamera() }
    }

    @objc private func toggleGrid() {
        previewView.showGrid.toggle()
        UserDefaults.standard.set(previewView.showGrid, forKey: gridKey)
    }

    @objc private func toggleLoginItem() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Impossible de changer l'ouverture à la connexion"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func quitClicked() { NSApp.terminate(nil) }

    private func showCameraDeniedAlert() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Mirror n'a pas accès à la caméra"
        alert.informativeText = "Autorise-la dans Réglages Système > Confidentialité et sécurité > Caméra."
        alert.addButton(withTitle: "Ouvrir les réglages")
        alert.addButton(withTitle: "Annuler")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
