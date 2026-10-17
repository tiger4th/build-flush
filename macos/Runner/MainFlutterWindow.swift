import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    let defaultFrame = NSRect(
      x: windowFrame.origin.x,
      y: windowFrame.origin.y,
      width: 1024,
      height: 760
    )
    self.setFrame(defaultFrame, display: true)
    self.minSize = NSSize(width: 820, height: 600)
    self.title = "BuildFlush — Developer Cache Cleaner"

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
