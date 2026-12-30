import AppIntents
import SwiftUI
import WidgetKit

// Two widgets: "SOS" opens the three minutes with one tap, "Coast" shows how
// far the light reaches. Neither mentions smoking: other people see phones.

private let sosURL = URL(string: "intercept://sos")!

/// Written by the app (lib/services/native.dart).
struct Shown: Decodable {
  var days = 0
  var lanterns = 0
  /// Epoch ms of the quit time; in the future it counts down.
  var quitAt: Double = 0
  var clear: Double = 0

  static func load() -> Shown? {
    guard let json = UserDefaults(suiteName: "group.com.mhamara.intercept")?.string(forKey: "widget") else { return nil }
    return try? JSONDecoder().decode(Shown.self, from: Data(json.utf8))
  }
  static let sample = Shown(days: 24, lanterns: 31, quitAt: 0, clear: 0.6)
}

struct CoastEntry: TimelineEntry {
  let date: Date
  let shown: Shown?
}

struct CoastProvider: TimelineProvider {
  func placeholder(in context: Context) -> CoastEntry { CoastEntry(date: .now, shown: .sample) }
  func getSnapshot(in context: Context, completion: @escaping (CoastEntry) -> Void) {
    completion(CoastEntry(date: .now, shown: Shown.load() ?? (context.isPreview ? .sample : nil)))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<CoastEntry>) -> Void) {
    // The sky follows the day, so a new picture every two hours is enough.
    let shown = Shown.load()
    let entries = (0..<6).map { CoastEntry(date: .now.addingTimeInterval(Double($0) * 7200), shown: shown) }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

private extension Color {
  init(hex: UInt32) {
    self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
  }
  static let light = Color(hex: 0xFFC55C)
  static let onLight = Color(hex: 0x2A1B00)
  static let cream = Color(hex: 0xF3EFE4)
}

private struct Tower: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: r.midX - r.width * 0.32, y: r.minY))
    p.addLine(to: CGPoint(x: r.midX + r.width * 0.32, y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
    p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
    p.closeSubpath()
    return p
  }
}

private struct Beam: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: r.maxX, y: r.midY))
    p.addLine(to: CGPoint(x: r.minX, y: r.minY))
    p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
    p.closeSubpath()
    return p
  }
}

/// The coast in a few shapes, in the light of the hour.
private struct Scene: View {
  let date: Date
  let clear: Double

  private var night: Bool {
    let h = Calendar.current.component(.hour, from: date)
    return h < 7 || h >= 19
  }

  var body: some View {
    GeometryReader { g in
      let w = g.size.width, h = g.size.height
      let lamp = CGPoint(x: w - 34, y: h * 0.34)
      ZStack(alignment: .topLeading) {
        LinearGradient(
          colors: night ? [Color(hex: 0x071421), Color(hex: 0x28495A)] : [Color(hex: 0x2C6E92), Color(hex: 0x8FC0C6)],
          startPoint: .top, endPoint: .bottom)
        if night {
          Canvas { c, s in
            for i in 0..<Int(6 + 26 * clear) {
              let x = abs(sin(Double(i) * 127.1) * 43758.5).truncatingRemainder(dividingBy: 1) * s.width
              let y = abs(sin(Double(i) * 311.7) * 23421.6).truncatingRemainder(dividingBy: 1) * s.height * 0.6
              c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(.cream.opacity(0.7)))
            }
          }
        }
        Beam().fill(LinearGradient(colors: [.light.opacity(0), .light.opacity(night ? 0.5 : 0.25)], startPoint: .leading, endPoint: .trailing))
          .frame(width: lamp.x, height: h * 0.34).position(x: lamp.x / 2, y: lamp.y)
        Circle().fill(RadialGradient(colors: [.light.opacity(0.75), .light.opacity(0)], center: .center, startRadius: 1, endRadius: 34))
          .frame(width: 68, height: 68).position(lamp)
        Ellipse().fill(Color(hex: night ? 0x122B33 : 0x3F6D55))
          .frame(width: w * 1.2, height: h * 0.8).position(x: w * 0.86, y: h * 1.16)
        Tower().fill(Color(hex: night ? 0xA8A9A2 : 0xEFE9DB))
          .frame(width: 15, height: h * 0.46).position(x: lamp.x, y: lamp.y + 6 + h * 0.23)
        RoundedRectangle(cornerRadius: 1.5).fill(Color(hex: 0xFFE2A0)).frame(width: 9, height: 11).position(lamp)
        RoundedRectangle(cornerRadius: 1).fill(Color(hex: 0x2F4F5C)).frame(width: 15, height: 3).position(x: lamp.x, y: lamp.y + 7)
        Capsule().fill(Color(hex: 0x2F4F5C)).frame(width: 13, height: 5).position(x: lamp.x, y: lamp.y - 7)
      }
    }
  }
}

private struct SOSLabel: View {
  var body: some View {
    Label("SOS", systemImage: "light.beacon.max.fill")
      .font(.system(size: 15, weight: .semibold, design: .rounded))
      .foregroundStyle(Color.onLight)
      .padding(.horizontal, 14).padding(.vertical, 9)
      .background(Capsule().fill(Color.light))
  }
}

private extension View {
  @ViewBuilder func ground<B: View>(@ViewBuilder _ b: () -> B) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget, content: b)
    } else {
      padding().background(b())
    }
  }
}

// MARK: - SOS

struct SOSWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SOS", provider: CoastProvider()) { SOSView(entry: $0).widgetURL(sosURL) }
      .configurationDisplayName("SOS")
      .description("One tap, and the three minutes start.")
      .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
  }
}

private struct SOSView: View {
  @Environment(\.widgetFamily) private var family
  let entry: CoastEntry

  var body: some View {
    switch family {
    case .accessoryInline:
      Label("SOS", systemImage: "light.beacon.max.fill").ground { Color.clear }
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        Image(systemName: "light.beacon.max.fill").font(.system(size: 25)).widgetAccentable()
      }
      .accessibilityLabel("SOS").ground { Color.clear }
    case .accessoryRectangular:
      HStack(spacing: 10) {
        Image(systemName: "light.beacon.max.fill").font(.system(size: 26)).widgetAccentable()
        VStack(alignment: .leading) {
          Text("SOS").font(.headline).widgetAccentable()
          Text("Three minutes").font(.caption)
        }
        Spacer(minLength: 0)
      }
      .ground { Color.clear }
    default:
      VStack(alignment: .leading) {
        Spacer()
        SOSLabel()
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
      .ground { Scene(date: entry.date, clear: entry.shown?.clear ?? 0) }
    }
  }
}

// MARK: - Coast

struct CoastWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "Coast", provider: CoastProvider()) { CoastWidgetView(entry: $0) }
      .configurationDisplayName("Your coast")
      .description("Your days and lanterns, with SOS one tap away.")
      .supportedFamilies([.systemMedium, .accessoryRectangular])
  }
}

private struct CoastWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: CoastEntry

  private var headline: String {
    guard let s = entry.shown else { return String(localized: "Open the app") }
    let left = s.quitAt / 1000 - entry.date.timeIntervalSince1970
    if left > 0 { return String(localized: "In \(Int((left / 86400).rounded(.up))) days") }
    if s.days == 0 { return String(localized: "First day") }
    return String(localized: "\(s.days) days")
  }

  var body: some View {
    if family == .accessoryRectangular {
      VStack(alignment: .leading) {
        Text(headline).font(.headline).widgetAccentable()
        Text("\(entry.shown?.lanterns ?? 0) lanterns").font(.caption)
      }
      .frame(maxWidth: .infinity, alignment: .leading).ground { Color.clear }
    } else {
      VStack(alignment: .leading, spacing: 2) {
        Text(headline).font(.system(size: 30, weight: .light, design: .rounded)).foregroundStyle(.white)
        Text("\(entry.shown?.lanterns ?? 0) lanterns").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.85))
        Spacer()
        Link(destination: sosURL) { SOSLabel() }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .ground { Scene(date: entry.date, clear: entry.shown?.clear ?? 0) }
    }
  }
}

// MARK: - Control Center, Lock Screen button, Action button (iOS 18)

@available(iOS 18.0, *)
struct SOSControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "SOSControl") {
      ControlWidgetButton(action: OpenSOSIntent()) { Label("SOS", systemImage: "light.beacon.max.fill") }
    }
    .displayName("SOS")
    .description("Starts the three minutes.")
  }
}

@main
struct InterceptWidgets: WidgetBundle {
  var body: some Widget {
    SOSWidget()
    CoastWidget()
    if #available(iOS 18.0, *) { SOSControl() }
  }
}
