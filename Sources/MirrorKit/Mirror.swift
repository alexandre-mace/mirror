// Mirror : un miroir caméra dans la barre des menus, pour vérifier sa tête et son cadrage avant
// une réunion. Un clic ouvre l'image de la caméra, en miroir, sous l'icône ; un autre clic, Échap
// ou un clic ailleurs la referme et coupe la caméra. Aucune photo, aucun enregistrement.
// Le module sert l'app autonome et l'app Tray, qui regroupe les outils sous une seule icône.
import AppKit
import AVFoundation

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

/// L'outil, sans élément de barre des menus : l'app qui l'accueille lui donne le bouton sous
/// lequel ouvrir l'aperçu (`anchor`) et ajoute ses entrées à son menu.
public final class MirrorTool: NSObject, NSPopoverDelegate {
    /// Le bouton de la barre des menus sous lequel l'aperçu s'ouvre.
    public weak var anchor: NSStatusBarButton?
    /// Appelé quand une autre caméra est choisie.
    public var onCameraChange: (() -> Void)?
    private let session = AVCaptureSession()
    private let popover = NSPopover()
    private var previewView: PreviewView!
    private var currentInput: AVCaptureDeviceInput?
    private let sessionQueue = DispatchQueue(label: "mirror.session")
    /// Le domaine de l'app autonome, pour que la caméra choisie et la grille soient les mêmes dans les deux apps.
    private let defaults = UserDefaults(suiteName: "local.mirror") ?? .standard

    public override init() {
        super.init()
        previewView = PreviewView(session: session)
        previewView.showGrid = defaults.bool(forKey: gridKey)
        let controller = NSViewController()
        controller.view = previewView
        popover.contentViewController = controller
        popover.contentSize = previewView.frame.size
        popover.behavior = .transient
        popover.delegate = self
    }

    // MARK: - Ouverture et fermeture

    public func togglePreview() {
        if popover.isShown { popover.performClose(nil) } else { open() }
    }

    private func open() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startCamera()
            if let button = anchor {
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

    public func popoverDidClose(_ notification: Notification) {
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
        if let id = defaults.string(forKey: selectedCameraKey),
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

    // MARK: - Menu

    /// L'entrée qui ouvre l'aperçu, pour une app où un clic sur l'icône ouvre un menu.
    public func openItem() -> NSMenuItem {
        let entry = item("Se voir", #selector(openClicked))
        entry.image = MirrorTool.icon(size: 16)
        entry.subtitle = cameraName
        return entry
    }

    public var cameraName: String? { preferredCamera()?.localizedName }

    /// Pour que Tray donne la même caméra à ses autres outils.
    public var cameraID: String? { preferredCamera()?.uniqueID }

    /// Le miroir à main, en image modèle.
    public static func icon(size: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            HandMirror.draw(in: rect, color: .black)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Ouvre l'aperçu une fois le menu refermé, sous `anchor`.
    public func openAfterMenu() {
        DispatchQueue.main.async { self.open() }
    }

    /// Le choix de la caméra en sous-menu (dès qu'il y en a plusieurs, iPhone compris), et la
    /// grille de cadrage.
    public func settingsItems() -> [NSMenuItem] { [cameraItem(), gridItem()].compactMap { $0 } }

    /// Le choix de la caméra, absent quand il n'y en a qu'une.
    public func cameraItem() -> NSMenuItem? {
        let current = preferredCamera()?.uniqueID
        let all = cameras()
        guard all.count > 1 else { return nil }
        let choice = NSMenuItem(title: "Caméra", action: nil, keyEquivalent: "")
        choice.image = NSImage(systemSymbolName: "camera", accessibilityDescription: nil)
        let submenu = NSMenu()
        for device in all {
            let entry = item(device.localizedName, #selector(cameraChosen(_:)))
            entry.representedObject = device.uniqueID
            entry.state = device.uniqueID == current ? .on : .off
            submenu.addItem(entry)
        }
        choice.submenu = submenu
        return choice
    }

    public func gridItem() -> NSMenuItem {
        let grid = item("Grille de cadrage", #selector(toggleGrid))
        grid.state = previewView.showGrid ? .on : .off
        grid.image = NSImage(systemSymbolName: "grid", accessibilityDescription: nil)
        return grid
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        return entry
    }

    @objc private func openClicked() { openAfterMenu() }

    @objc private func cameraChosen(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as? String, forKey: selectedCameraKey)
        if popover.isShown { startCamera() }
        onCameraChange?()
    }

    @objc private func toggleGrid() {
        previewView.showGrid.toggle()
        defaults.set(previewView.showGrid, forKey: gridKey)
    }

    private func showCameraDeniedAlert() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Pas d'accès à la caméra"
        alert.informativeText = "Autorise-la dans Réglages Système > Confidentialité et sécurité > Caméra."
        alert.addButton(withTitle: "Ouvrir les réglages")
        alert.addButton(withTitle: "Annuler")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }
}
