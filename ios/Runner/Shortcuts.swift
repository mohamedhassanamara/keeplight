import AppIntents

/// Makes "Open SOS" available to Siri, Spotlight and the Action button without
/// any setting up.
@available(iOS 16.0, *)
struct InterceptShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: OpenSOSIntent(),
      phrases: [
        "Open \(.applicationName) SOS",
        "Start \(.applicationName)",
        "Keep the light on with \(.applicationName)",
      ],
      shortTitle: "SOS",
      systemImageName: "light.beacon.max.fill"
    )
  }
}
