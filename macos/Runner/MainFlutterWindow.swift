import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var playLocalSpeechPlugin: PlayLocalSpeechPlugin?
  private var agendaLocationPlugin: AgendaLocationPlugin?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    playLocalSpeechPlugin = PlayLocalSpeechPlugin(
      messenger: flutterViewController.engine.binaryMessenger
    )
    // CLIMA DA AGENDA: localização do sistema (CoreLocation), com autorização
    // pedida no momento do uso. Registrado como o plugin de fala já existente.
    agendaLocationPlugin = AgendaLocationPlugin(
      messenger: flutterViewController.engine.binaryMessenger
    )

    super.awakeFromNib()
  }
}
