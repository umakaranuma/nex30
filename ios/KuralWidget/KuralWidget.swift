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
        let next = Calendar.current.date(byAdding: .hour, value: hours, to: now) ?? now.addingTimeInterval(86400)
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
            let index = Int(date.timeIntervalSince1970 / hours) % pool.count
            tamil = pool[index]["ta"] ?? tamil
            english = pool[index]["en"] ?? english
            author = pool[index]["author"] ?? author
        }
        return KuralEntry(date: date, tamil: tamil, english: english, author: author,
                          mood: mood, language: prefs?.string(forKey: "widget_language") ?? "bilingual", isPro: pro)
    }
}

@available(iOS 17.0, *)
struct SelectMoodIntent: AppIntent {
    static var title: LocalizedStringResource = "Choose Nex30 mood"
    @Parameter(title: "Mood") var mood: String
    init() {}
    init(mood: String) { self.mood = mood }
    func perform() async throws -> some IntentResult {
        let prefs = UserDefaults(suiteName: group)
        if prefs?.bool(forKey: "is_pro") == true && ["daily", "sad", "focus", "calm"].contains(mood) {
            prefs?.set(mood, forKey: "active_mood")
            WidgetCenter.shared.reloadTimelines(ofKind: "KuralWidget")
        }
        return .result()
    }
}

struct KuralWidgetView: View {
    let entry: KuralEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("✦  Nex30").font(.caption2.bold()).foregroundStyle(Color(red: 0.35, green: 0.82, blue: 0.80))
            Text(entry.language == "english" ? entry.english : entry.tamil)
                .font(.system(size: 16, weight: .semibold)).lineLimit(4).foregroundStyle(.white)
            if entry.language == "bilingual" {
                Text(entry.english).font(.caption2).lineLimit(2).foregroundStyle(.white.opacity(0.75))
            }
            Text(entry.author).font(.caption2).lineLimit(1).foregroundStyle(.white.opacity(0.65))
            if entry.isPro {
                if #available(iOS 17.0, *) {
                    HStack(spacing: 5) {
                        ForEach(["daily", "sad", "focus", "calm"], id: \.self) { mood in
                            Button(intent: SelectMoodIntent(mood: mood)) {
                                Text(mood.capitalized).font(.system(size: 9)).padding(5)
                                    .background(entry.mood == mood ? Color.teal.opacity(0.5) : Color.white.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color(red: 0.08, green: 0.14, blue: 0.22) }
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
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
    }
}
