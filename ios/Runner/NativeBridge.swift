import ContactsUI
import CoreHaptics
import Flutter
import UIKit
import WidgetKit

/// The few things Flutter cannot do, on the channel `intercept/native`:
///
///   lowPower           → Bool
///   swell{ms,from,to}  → Bool, a haptic that rises or falls like a breath
///   stopSwell
///   launch             → where a widget or shortcut wants to go, once
///   pickContact        → {name, phone} or nil; the system picker needs no permission
///   widget{json}       → stores what the widgets show and redraws them
///   open               ← a widget was tapped while the app is running
final class NativeBridge: NSObject, CNContactPickerDelegate {
  static let group = "group.com.mhamara.intercept"
  static let widgetKey = "widget"

  private let channel: FlutterMethodChannel
  private var engine: CHHapticEngine?
  private var player: CHHapticPatternPlayer?
  private var contact: FlutterResult?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "intercept/native", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    NotificationCenter.default.addObserver(forName: Launch.changed, object: nil, queue: .main) { [weak self] _ in
      self?.channel.invokeMethod("open", arguments: nil)
    }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "lowPower":
      result(ProcessInfo.processInfo.isLowPowerModeEnabled)
    case "swell":
      result(swell(ms: args["ms"] as? Int ?? 0, from: args["from"] as? Double ?? 0, to: args["to"] as? Double ?? 0))
    case "stopSwell":
      try? player?.stop(atTime: CHHapticTimeImmediate)
      result(nil)
    case "launch":
      result(Launch.take())
    case "pickContact":
      pickContact(result)
    case "widget":
      let shared = UserDefaults(suiteName: Self.group)
      shared?.set(args["json"] as? String, forKey: Self.widgetKey)
      WidgetCenter.shared.reloadAllTimelines()
      result(shared != nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func swell(ms: Int, from: Double, to: Double) -> Bool {
    guard ms > 0, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
    do {
      if engine == nil {
        engine = try CHHapticEngine()
        engine?.playsHapticsOnly = true
        engine?.isAutoShutdownEnabled = true
        engine?.resetHandler = { [weak self] in try? self?.engine?.start() }
      }
      try engine?.start()
      let length = Double(ms) / 1000
      let event = CHHapticEvent(
        eventType: .hapticContinuous,
        parameters: [
          CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
          CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.12),
        ],
        relativeTime: 0, duration: length)
      let curve = CHHapticParameterCurve(
        parameterID: .hapticIntensityControl,
        controlPoints: [
          .init(relativeTime: 0, value: Float(from)),
          .init(relativeTime: length, value: Float(to)),
        ],
        relativeTime: 0)
      try? player?.stop(atTime: CHHapticTimeImmediate)
      player = try engine?.makePlayer(with: CHHapticPattern(events: [event], parameterCurves: [curve]))
      try player?.start(atTime: CHHapticTimeImmediate)
      return true
    } catch {
      return false
    }
  }

  private func pickContact(_ result: @escaping FlutterResult) {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    guard var top = scene?.keyWindow?.rootViewController else { return result(nil) }
    while let next = top.presentedViewController { top = next }
    contact?(nil)
    contact = result
    let picker = CNContactPickerViewController()
    picker.delegate = self
    picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
    picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
    top.present(picker, animated: true)
  }

  private func finish(_ person: CNContact, _ phone: String?) {
    let name = CNContactFormatter.string(from: person, style: .fullName) ?? ""
    contact?(phone.map { ["name": name, "phone": $0] })
    contact = nil
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect person: CNContact) {
    finish(person, person.phoneNumbers.first?.value.stringValue)
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect property: CNContactProperty) {
    finish(property.contact, (property.value as? CNPhoneNumber)?.stringValue)
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    contact?(nil)
    contact = nil
  }
}
