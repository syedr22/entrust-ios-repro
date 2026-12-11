import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// Engine for the second Flutter screen (mode B). Kept while it is on screen.
  private var modalEngine: FlutterEngine?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let launched = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    if let root = window?.rootViewController as? FlutterViewController {
      registerChannel(on: root.binaryMessenger)
    }
    return launched
  }

  private func registerChannel(on messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "idv_repro/native", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "openFullScreen":
          let args = call.arguments as? [String: Any]
          self?.openFullScreen(route: args?["route"] as? String ?? "/market?m=MY")
          result(nil)
        case "closeFullScreen":
          self?.closeFullScreen()
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  /// Presents a second Flutter screen showing [route] full-screen from the
  /// window's root view controller, the way the YouTrip app shows its MY and AU
  /// flows (`modalPresentationStyle = .fullScreen`).
  private func openFullScreen(route: String) {
    guard let root = window?.rootViewController, root.presentedViewController == nil else { return }
    let engine = FlutterEngine(name: "full_screen_modal")
    engine.run(withEntrypoint: nil, initialRoute: route)
    GeneratedPluginRegistrant.register(with: engine)
    registerChannel(on: engine.binaryMessenger)
    modalEngine = engine

    let modal = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    modal.modalPresentationStyle = .fullScreen
    root.present(modal, animated: true)
  }

  private func closeFullScreen() {
    window?.rootViewController?.dismiss(animated: true) { [weak self] in
      self?.modalEngine?.destroyContext()
      self?.modalEngine = nil
    }
  }
}
