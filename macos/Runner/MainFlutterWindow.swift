import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Versión Mac: ventana grande de escritorio, centrada, con tamaño mínimo
    // para que siempre se vea el tablero (no la vista de teléfono).
    let size = NSSize(width: 1320, height: 860)
    var frame = NSRect(origin: .zero, size: size)
    if let screen = NSScreen.main?.visibleFrame {
      frame.size.width = min(size.width, screen.width - 40)
      frame.size.height = min(size.height, screen.height - 40)
      frame.origin.x = screen.midX - frame.width / 2
      frame.origin.y = screen.midY - frame.height / 2
    }
    self.setFrame(frame, display: true)
    self.minSize = NSSize(width: 960, height: 640)
    self.title = "Pulso Financiero"

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
