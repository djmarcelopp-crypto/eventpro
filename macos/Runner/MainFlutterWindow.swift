import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var playLocalSpeechPlugin: PlayLocalSpeechPlugin?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    playLocalSpeechPlugin = PlayLocalSpeechPlugin(
      messenger: flutterViewController.engine.binaryMessenger
    )

    super.awakeFromNib()
  }
}
