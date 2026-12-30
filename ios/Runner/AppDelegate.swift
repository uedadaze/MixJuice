import UniformTypeIdentifiers
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MixJuiceDocuments") {
      let channel = FlutterMethodChannel(name: "mixjuice/documents", binaryMessenger: registrar.messenger())
      let documents = ButtonDocuments()
      channel.setMethodCallHandler { call, result in
        documents.pick(call, result)
      }
    }
  }
}

private final class ButtonDocuments: NSObject, UIDocumentPickerDelegate {
  private var pending: FlutterResult?
  private var staging: URL?

  func pick(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard pending == nil,
          let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
          var presenter = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      result(FlutterError(code: "picker", message: "Picker unavailable", details: nil))
      return
    }
    while let top = presenter.presentedViewController { presenter = top }
    let picker: UIDocumentPickerViewController
    pending = result
    if call.method == "read" {
      picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
    } else if call.method == "save", let args = call.arguments as? [String: Any],
              let name = args["name"] as? String, let bytes = args["bytes"] as? FlutterStandardTypedData {
      do {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        staging = dir
        let url = dir.appendingPathComponent(name)
        try bytes.data.write(to: url, options: .atomic)
        picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
      } catch {
        finish(FlutterError(code: "write", message: error.localizedDescription, details: nil))
        return
      }
    } else {
      finish(FlutterMethodNotImplemented)
      return
    }
    picker.delegate = self
    picker.modalPresentationStyle = .fullScreen
    presenter.present(picker, animated: true)
  }

  private func finish(_ value: Any?) {
    if let dir = staging { try? FileManager.default.removeItem(at: dir) }
    staging = nil
    let result = pending
    pending = nil
    result?(value)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(nil) }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let url = urls.first else { finish(nil); return }
    if staging != nil { finish(true); return }
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let bytes = try Data(contentsOf: url)
        DispatchQueue.main.async { self.finish(FlutterStandardTypedData(bytes: bytes)) }
      } catch {
        DispatchQueue.main.async {
          self.finish(FlutterError(code: "read", message: error.localizedDescription, details: nil))
        }
      }
    }
  }
}
