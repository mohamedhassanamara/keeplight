import AppIntents
import Foundation

/// Where a tapped widget, control, shortcut or link wants to go. Read once by
/// the app, which may still be starting.
enum Launch {
  static let changed = Notification.Name("keeplight.launch")
  private(set) static var target: String?

  static func open(_ place: String) {
    target = place
    NotificationCenter.default.post(name: changed, object: nil)
  }

  static func take() -> String? {
    defer { target = nil }
    return target
  }
}

/// Opens SOS. Used by the Shortcuts app, Siri, the Action button and the
/// Control Center button. The name says nothing about smoking.
@available(iOS 16.0, *)
struct OpenSOSIntent: AppIntent {
  static var title: LocalizedStringResource = "Open SOS"
  static var description = IntentDescription("Opens the three minutes straight away.")
  static var openAppWhenRun = true

  @MainActor
  func perform() async throws -> some IntentResult {
    Launch.open("sos")
    return .result()
  }
}
