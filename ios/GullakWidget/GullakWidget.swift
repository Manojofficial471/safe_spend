import SwiftUI
import WidgetKit

// Shared with the app (lib/core/home_widget_sync.dart).
private let appGroup = "group.com.safespend.safeSpend"

/// One snapshot of what the app last wrote.
struct GullakEntry: TimelineEntry {
  let date: Date
  let safeToday: String
  let overToday: String
  let safePct: Int
  let spentToday: String
  let coins: String
  let streak: Int
  let loggedToday: Bool
  let next: String
  let quick: [(label: String, amount: String)]
  let hasData: Bool

  static let sample = GullakEntry(
    date: Date(), safeToday: "₹840", overToday: "", safePct: 62, spentToday: "₹520",
    coins: "₹18,450", streak: 6, loggedToday: true, next: "Netflix ₹649 · due tomorrow",
    quick: [("Tea", "₹20"), ("Auto", "₹60"), ("Lunch", "₹150")], hasData: true)

  /// Reads the snapshot. On a new day (before the app has been opened) it
  /// shows tomorrow's limit and nothing spent yet.
  static func load(at date: Date) -> GullakEntry {
    let d = UserDefaults(suiteName: appGroup)
    let day = d?.string(forKey: "day") ?? ""
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    let fresh = day == f.string(from: date)
    var quick: [(String, String)] = []
    let n = d?.integer(forKey: "quickCount") ?? 0
    for i in 0..<min(n, 3) {
      if let l = d?.string(forKey: "quick\(i)Label"), let a = d?.string(forKey: "quick\(i)Amount") {
        quick.append((l, a))
      }
    }
    return GullakEntry(
      date: date,
      safeToday: fresh
        ? (d?.string(forKey: "safeToday") ?? "₹0") : (d?.string(forKey: "safeTomorrow") ?? "₹0"),
      overToday: fresh ? (d?.string(forKey: "overToday") ?? "") : "",
      safePct: fresh ? (d?.integer(forKey: "safePct") ?? 0) : 100,
      spentToday: fresh ? (d?.string(forKey: "spentToday") ?? "₹0") : "₹0",
      coins: d?.string(forKey: "coins") ?? "₹0",
      streak: d?.integer(forKey: "streak") ?? 0,
      loggedToday: fresh && (d?.bool(forKey: "loggedToday") ?? false),
      next: d?.string(forKey: "next") ?? "",
      quick: quick,
      hasData: !day.isEmpty)
  }
}

struct GullakProvider: TimelineProvider {
  func placeholder(in context: Context) -> GullakEntry { .sample }

  func getSnapshot(in context: Context, completion: @escaping (GullakEntry) -> Void) {
    let e = GullakEntry.load(at: Date())
    completion(context.isPreview && !e.hasData ? .sample : e)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<GullakEntry>) -> Void) {
    let now = Date()
    let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
    // Redraw at midnight so "spent today" resets even if the app isn't opened.
    let entries = [GullakEntry.load(at: now), GullakEntry.load(at: midnight)]
    completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(3_600))))
  }
}

// MARK: - Views

private func link(_ action: String, _ query: String = "") -> URL {
  URL(string: "kaasuwise://\(action)?\(query)\(query.isEmpty ? "" : "&")homeWidget")!
}

private let muted = Color(white: 0.55)
private let track = Color(white: 0.16)

private struct Label: View {
  let text: String
  var body: some View {
    Text(text).font(.system(size: 9, weight: .bold)).tracking(1.4).foregroundColor(muted)
  }
}

/// Safe-to-spend block shared by the small and medium widgets.
private struct SafeBlock: View {
  let e: GullakEntry
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 5) {
        Image("GullakMark").resizable().scaledToFit().frame(width: 16, height: 16)
        Text("KaasuWise").font(.system(size: 12, weight: .heavy, design: .rounded))
        Spacer(minLength: 0)
        if e.streak > 0 {
          HStack(spacing: 2) {
            Image(systemName: "flame.fill").font(.system(size: 9))
            Text("\(e.streak)").font(.system(size: 10, weight: .bold))
          }
          .foregroundColor(e.loggedToday ? .white : muted)
        }
      }
      Spacer(minLength: 6)
      Label(text: e.overToday.isEmpty ? "SAFE TODAY" : "OVER TODAY")
      Text(e.overToday.isEmpty ? e.safeToday : e.overToday)
        .font(.system(size: 26, weight: .heavy, design: .rounded))
        .minimumScaleFactor(0.5).lineLimit(1)
        .padding(.top, 1)
      GeometryReader { g in
        ZStack(alignment: .leading) {
          Capsule().fill(track)
          Capsule().fill(Color.white)
            .frame(width: max(4, g.size.width * CGFloat(e.safePct) / 100))
        }
      }
      .frame(height: 4)
      .padding(.top, 6)
      Text("Spent \(e.spentToday) today")
        .font(.system(size: 10, weight: .medium)).foregroundColor(muted)
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.top, 6)
    }
  }
}

private struct Pill: View {
  let text: String
  let amount: String?
  let filled: Bool
  var icon: String? = nil
  var body: some View {
    HStack(spacing: 4) {
      if let icon { Image(systemName: icon).font(.system(size: 10, weight: .bold)) }
      Text(text).font(.system(size: 11, weight: .semibold)).lineLimit(1)
      if let amount {
        Spacer(minLength: 2)
        Text(amount).font(.system(size: 11, weight: .heavy)).lineLimit(1)
      }
    }
    .foregroundColor(filled ? .black : .white)
    .padding(.horizontal, 10)
    .frame(maxWidth: .infinity, minHeight: 26, alignment: amount == nil ? .center : .leading)
    .background(
      RoundedRectangle(cornerRadius: 13).fill(filled ? Color.white : Color(white: 0.12)))
  }
}

struct SmallView: View {
  let e: GullakEntry
  var body: some View {
    SafeBlock(e: e).widgetURL(link("add"))
  }
}

struct MediumView: View {
  let e: GullakEntry
  var body: some View {
    HStack(spacing: 14) {
      SafeBlock(e: e).widgetURL(link("add"))
      VStack(spacing: 6) {
        Link(destination: link("add")) {
          Pill(text: "Spend", amount: nil, filled: true, icon: "arrow.up.right")
        }
        if e.quick.isEmpty {
          Link(destination: link("income")) {
            Pill(text: "Income", amount: nil, filled: false, icon: "arrow.down.left")
          }
          Link(destination: link("scan")) {
            Pill(text: "Scan & Pay", amount: nil, filled: false, icon: "qrcode.viewfinder")
          }
        } else {
          ForEach(Array(e.quick.enumerated()), id: \.offset) { i, q in
            Link(destination: link("quick", "i=\(i)")) {
              Pill(text: q.label, amount: q.amount, filled: false)
            }
          }
        }
        Spacer(minLength: 0)
        if !e.next.isEmpty {
          HStack(spacing: 4) {
            Image(systemName: "calendar").font(.system(size: 9))
            Text(e.next).font(.system(size: 9, weight: .medium)).lineLimit(1)
              .minimumScaleFactor(0.8)
          }
          .foregroundColor(muted)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .frame(maxWidth: .infinity)
    }
  }
}

@available(iOSApplicationExtension 16.0, *)
struct LockView: View {
  let e: GullakEntry
  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(e.overToday.isEmpty ? "Safe today" : "Over today")
        .font(.system(size: 11, weight: .semibold))
      Text(e.overToday.isEmpty ? e.safeToday : e.overToday)
        .font(.system(size: 20, weight: .heavy, design: .rounded))
      Text("Spent \(e.spentToday)").font(.system(size: 11))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .widgetURL(link("add"))
  }
}

struct GullakWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: GullakEntry

  var body: some View {
    content.foregroundColor(.white).widgetBackground()
  }

  @ViewBuilder var content: some View {
    switch family {
    case .systemMedium: MediumView(e: entry)
    default:
      if #available(iOSApplicationExtension 16.0, *), family == .accessoryRectangular {
        LockView(e: entry)
      } else {
        SmallView(e: entry)
      }
    }
  }
}

extension View {
  /// Black background on every iOS version (iOS 17 needs containerBackground).
  @ViewBuilder func widgetBackground() -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(for: .widget) { Color.black }
    } else {
      self.padding().background(Color.black)
    }
  }
}

struct GullakWidget: Widget {
  let kind = "GullakWidget"

  private var families: [WidgetFamily] {
    if #available(iOSApplicationExtension 16.0, *) {
      return [.systemSmall, .systemMedium, .accessoryRectangular]
    }
    return [.systemSmall, .systemMedium]
  }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: GullakProvider()) { entry in
      GullakWidgetView(entry: entry)
    }
    .configurationDisplayName("KaasuWise")
    .description("Safe to spend today, with one-tap logging.")
    .supportedFamilies(families)
  }
}

@main
struct GullakWidgetBundle: WidgetBundle {
  var body: some Widget { GullakWidget() }
}
