import WidgetKit
import SwiftUI
import AppIntents

private let group = "group.com.fynux.nex30.kuralwidget"

struct KuralEntry: TimelineEntry {
    let date: Date
    let tamil: String
    let english: String
    let author: String
    let mood: String
    let language: String
    let isPro: Bool
    let background: [Color]
    let text: Color
    let muted: Color
    let accent: Color
    /// The same four colours for a light app, and which the reader chose:
    /// "system", "light" or "dark".
    let lightBackground: [Color]
    let lightText: Color
    let lightMuted: Color
    let lightAccent: Color
    let appearance: String

    /// This entry in the colours to draw on a phone that is light or dark.
    func dressed(for scheme: ColorScheme) -> KuralEntry {
        guard appearance == "light" || (appearance == "system" && scheme == .light) else {
            return self
        }
        return KuralEntry(date: date, tamil: tamil, english: english, author: author,
                          mood: mood, language: language, isPro: isPro,
                          background: lightBackground, text: lightText,
                          muted: lightMuted, accent: lightAccent,
                          lightBackground: lightBackground, lightText: lightText,
                          lightMuted: lightMuted, lightAccent: lightAccent,
                          appearance: appearance)
    }

    /// The line to lead with, in the reader's language.
    var primary: String { language == "english" ? english : tamil }
}

private extension Color {
    /// Reads the "#RRGGBB" strings the app publishes for the chosen design.
    init(hex: String) {
        let value = UInt32(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}

struct KuralProvider: TimelineProvider {
    func placeholder(in context: Context) -> KuralEntry { entry(at: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (KuralEntry) -> Void) {
        completion(entry(at: Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<KuralEntry>) -> Void) {
        let now = Date()
        let prefs = UserDefaults(suiteName: group)
        let rate = prefs?.string(forKey: "widget_refresh_rate") ?? "daily"
        let hours = rate == "hourly" ? 1 : (rate == "three_hour" ? 3 : 24)
        // A daily thought changes at midnight, so redraw then.
        let next = hours == 24
            ? Calendar.current.startOfDay(for: now.addingTimeInterval(86400))
            : now.addingTimeInterval(TimeInterval(hours * 3600))
        completion(Timeline(entries: [entry(at: now)], policy: .after(next)))
    }

    private func entry(at date: Date) -> KuralEntry {
        let prefs = UserDefaults(suiteName: group)
        let pro = prefs?.bool(forKey: "is_pro") ?? false
        let mood = pro ? (prefs?.string(forKey: "active_mood") ?? "daily") : "daily"
        let rate = pro ? (prefs?.string(forKey: "widget_refresh_rate") ?? "daily") : "daily"
        let hours: TimeInterval = rate == "hourly" ? 3600 : (rate == "three_hour" ? 10800 : 86400)
        var tamil = prefs?.string(forKey: "active_quote_ta") ?? "Open Nex30 for today's thought"
        var english = prefs?.string(forKey: "active_quote_en") ?? ""
        var author = prefs?.string(forKey: "active_author") ?? "Nex30"
        if let raw = prefs?.string(forKey: "pool_\(mood)"),
           let data = raw.data(using: .utf8),
           let pool = try? JSONSerialization.jsonObject(with: data) as? [[String: String]],
           !pool.isEmpty {
            // Counted as in quote.dart: daily follows the reader's own midnight.
            let offset = hours >= 86400 ? TimeInterval(TimeZone.current.secondsFromGMT(for: date)) : 0
            let skips = pro ? (prefs?.integer(forKey: "thought_skips") ?? 0) : 0
            let index = (Int((date.timeIntervalSince1970 + offset) / hours) + skips) % pool.count
            tamil = pool[index]["ta"] ?? tamil
            english = pool[index]["en"] ?? english
            author = pool[index]["author"] ?? author
        }
        func color(_ key: String, _ fallback: String) -> Color {
            Color(hex: prefs?.string(forKey: key) ?? fallback)
        }
        return KuralEntry(date: date, tamil: tamil, english: english, author: author,
                          mood: mood, language: prefs?.string(forKey: "widget_language") ?? "bilingual",
                          isPro: pro,
                          background: [color("widget_bg_start", "#1E4453"), color("widget_bg_middle", "#17283F"),
                                       color("widget_bg_end", "#24334B")],
                          text: color("widget_text", "#F5F8FB"),
                          muted: color("widget_muted", "#B8C7D6"),
                          accent: color("widget_accent", "#59D2CC"),
                          lightBackground: [color("widget_light_bg_start", "#1E4453"),
                                            color("widget_light_bg_middle", "#17283F"),
                                            color("widget_light_bg_end", "#24334B")],
                          lightText: color("widget_light_text", "#F5F8FB"),
                          lightMuted: color("widget_light_muted", "#B8C7D6"),
                          lightAccent: color("widget_light_accent", "#59D2CC"),
                          appearance: prefs?.string(forKey: "widget_appearance") ?? "dark")
    }
}

/// A kolam-like flower for the widget's corner: eight petals in a ring.
private struct Kolam: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: centre.x + (x * cos(angle) - y * sin(angle)) * radius,
                        y: centre.y + (x * sin(angle) + y * cos(angle)) * radius)
            }
            path.move(to: centre)
            path.addCurve(to: point(0, -0.88), control1: point(-0.2, -0.28), control2: point(-0.2, -0.64))
            path.addCurve(to: centre, control1: point(0.2, -0.64), control2: point(0.2, -0.28))
        }
        path.addEllipse(in: CGRect(x: centre.x - radius * 0.94, y: centre.y - radius * 0.94,
                                   width: radius * 1.88, height: radius * 1.88))
        return path
    }
}

/// As `moods` in quote.dart.
private let moods = [("daily", "✨"), ("sad", "😢"), ("focus", "🎯"),
                     ("calm", "😌"), ("anxious", "😰"), ("angry", "😠")]

@available(iOS 17.0, *)
struct SelectMoodIntent: AppIntent {
    static var title: LocalizedStringResource = "Choose Nex30 mood"
    @Parameter(title: "Mood") var mood: String
    init() {}
    init(mood: String) { self.mood = mood }
    func perform() async throws -> some IntentResult {
        let prefs = UserDefaults(suiteName: group)
        if prefs?.bool(forKey: "is_pro") == true && moods.contains(where: { $0.0 == mood }) {
            prefs?.set(mood, forKey: "active_mood")
            prefs?.set(mood, forKey: "chosen_mood")
            WidgetCenter.shared.reloadTimelines(ofKind: "KuralWidget")
        }
        return .result()
    }
}

@available(iOS 17.0, *)
struct NextThoughtIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Nex30 thought"
    func perform() async throws -> some IntentResult {
        let prefs = UserDefaults(suiteName: group)
        if prefs?.bool(forKey: "is_pro") == true {
            prefs?.set((prefs?.integer(forKey: "thought_skips") ?? 0) + 1, forKey: "thought_skips")
            WidgetCenter.shared.reloadTimelines(ofKind: "KuralWidget")
        }
        return .result()
    }
}

struct KuralWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let stored: KuralEntry

    init(entry: KuralEntry) { stored = entry }

    private var entry: KuralEntry { stored.dressed(for: scheme) }

    var body: some View {
        switch family {
        // The lock screen draws these in one tint, with very little room.
        case .accessoryInline:
            Text(entry.primary)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.primary).font(.system(size: 13, weight: .semibold))
                    .lineLimit(3).minimumScaleFactor(0.8)
                Text(entry.author).font(.system(size: 10)).lineLimit(1).opacity(0.7)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }
        default:
            home
        }
    }

    /// The shorter the thought, the bigger it is set.
    private var primarySize: CGFloat {
        entry.primary.count <= 30 ? 24 : (entry.primary.count <= 60 ? 20 : 16)
    }

    private var home: some View {
        VStack(alignment: .center, spacing: 6) {
            HStack {
                Text("✦  Nex30").font(.caption2.bold()).foregroundStyle(entry.accent)
                Spacer()
                Text(entry.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                    .font(.caption2).foregroundStyle(entry.muted)
            }
            Text(entry.primary)
                .font(.system(size: primarySize, weight: .semibold)).lineLimit(4)
                .minimumScaleFactor(0.6).multilineTextAlignment(.center)
                .foregroundStyle(entry.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if entry.language == "bilingual" {
                Text(entry.english).font(.caption2).lineLimit(2).foregroundStyle(entry.muted)
            }
            Text(entry.author).font(.caption2).lineLimit(1).foregroundStyle(entry.muted)
            if entry.isPro {
                HStack(spacing: 5) {
                    ForEach(moods, id: \.0) { mood, emoji in
                        Button(intent: SelectMoodIntent(mood: mood)) {
                            Text(emoji).font(.system(size: 13)).padding(4)
                                .accessibilityLabel(mood.capitalized)
                                .foregroundStyle(entry.text)
                                .background(entry.mood == mood ? entry.accent.opacity(0.4) : entry.text.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                        }.buttonStyle(.plain)
                    }
                    Button(intent: NextThoughtIntent()) {
                        Text("Next ›").font(.system(size: 9)).padding(5)
                            .foregroundStyle(entry.text)
                            .background(entry.text.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }.buttonStyle(.plain)
                }
            }
        }
        .padding(4)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(for: .widget) {
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(colors: entry.background, startPoint: .topLeading, endPoint: .bottomTrailing)
                Kolam().stroke(entry.accent.opacity(0.2), lineWidth: 1.2)
                    .frame(width: 130, height: 130).offset(x: 34, y: 34)
            }
        }
    }
}

@main
struct KuralWidget: Widget {
    let kind = "KuralWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: KuralProvider()) { entry in
            KuralWidgetView(entry: entry)
        }
        .configurationDisplayName("Nex30 thought")
        .description("A Tamil thought for your day")
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}
