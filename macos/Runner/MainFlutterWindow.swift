import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  private static let maxAspectRatio: CGFloat = 3.0 / 4.0

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    var windowFrame = self.frame
    windowFrame.size = NSSize(width: 432, height: 768)
    self.contentViewController = flutterViewController
    self.minSize = NSSize(width: 360, height: 640)
    self.collectionBehavior.remove(.fullScreenPrimary)
    self.collectionBehavior.insert(.fullScreenNone)
    self.delegate = self
    self.setFrame(windowFrame, display: true)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

  func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
    let height = max(frameSize.height, self.minSize.height)
    let maxWidth = max(floor(height * Self.maxAspectRatio), self.minSize.width)
    let width = min(max(frameSize.width, self.minSize.width), maxWidth)
    return NSSize(width: width, height: height)
  }

  func windowWillUseStandardFrame(_ window: NSWindow, defaultFrame newFrame: NSRect) -> NSRect {
    let height = max(newFrame.size.height, self.minSize.height)
    let maxWidth = max(floor(height * Self.maxAspectRatio), self.minSize.width)
    let width = min(newFrame.size.width, maxWidth)
    var frame = newFrame
    frame.size = NSSize(width: width, height: height)
    return frame
  }
}
