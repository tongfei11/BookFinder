import Cocoa
import FlutterMacOS
import Security

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  private static let maxAspectRatio: CGFloat = 3.0 / 4.0
  private static let keychainService = "com.tongfei11.bookfinder.credentials"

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
    registerSecureStorageChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  private func registerSecureStorageChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "bookfinder/secure_storage",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any]
      guard let key = args?["key"] as? String, !key.isEmpty else {
        result(FlutterError(code: "invalid_args", message: "Missing key", details: nil))
        return
      }
      switch call.method {
      case "read":
        let query: [String: Any] = [
          kSecClass as String: kSecClassGenericPassword,
          kSecAttrService as String: Self.keychainService,
          kSecAttrAccount as String: key,
          kSecReturnData as String: true,
          kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
          result(nil)
        } else if status == errSecSuccess, let data = item as? Data,
                  let value = String(data: data, encoding: .utf8) {
          result(value)
        } else {
          result(FlutterError(
            code: "keychain_read_failed",
            message: "SecItemCopyMatching failed with status \(status)",
            details: Int(status)
          ))
        }
      case "write":
        guard let value = args?["value"] as? String,
              let data = value.data(using: .utf8) else {
          result(FlutterError(code: "invalid_args", message: "Missing value", details: nil))
          return
        }
        let baseQuery: [String: Any] = [
          kSecClass as String: kSecClassGenericPassword,
          kSecAttrService as String: Self.keychainService,
          kSecAttrAccount as String: key,
        ]
        let attributes: [String: Any] = [
          kSecValueData as String: data,
          kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        var status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
          var addQuery = baseQuery
          addQuery[kSecValueData as String] = data
          addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
          status = SecItemAdd(addQuery as CFDictionary, nil)
        }
        if status == errSecSuccess {
          result(true)
        } else {
          result(FlutterError(
            code: "keychain_write_failed",
            message: "Keychain write failed with status \(status)",
            details: Int(status)
          ))
        }
      case "delete":
        let query: [String: Any] = [
          kSecClass as String: kSecClassGenericPassword,
          kSecAttrService as String: Self.keychainService,
          kSecAttrAccount as String: key,
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecSuccess || status == errSecItemNotFound {
          result(true)
        } else {
          result(FlutterError(
            code: "keychain_delete_failed",
            message: "SecItemDelete failed with status \(status)",
            details: Int(status)
          ))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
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
