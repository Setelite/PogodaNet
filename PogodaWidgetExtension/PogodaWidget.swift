import WidgetKit
import SwiftUI

struct PogodaWidgetEntry: TimelineEntry {
    let date: Date
    let city: String
    let summary: String
    let temperature: Int
    let topIcon: String
    let days: [PogodaWidgetDay]
}

struct PogodaWidgetDay: Hashable {
    let weekday: String
    let precipitation: Int
    let icon: String
    let minTemp: Int
    let maxTemp: Int
}

struct PogodaWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PogodaWidgetEntry {
        PogodaWidgetEntry.sample
    }

    func getSnapshot(in context: Context, completion: @escaping (PogodaWidgetEntry) -> Void) {
        completion(PogodaWidgetEntry.sample)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PogodaWidgetEntry>) -> Void) {
        let current = Self.loadFromSharedDefaults() ?? PogodaWidgetEntry.sample
        let refreshDate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [current], policy: .after(refreshDate)))
    }

    // Optional App Group payload:
    // - city: String
    // - summary: String
    // - temperature: Int
    // - days: [[weekday, precipitation, icon, minTemp, maxTemp]]
    private static func loadFromSharedDefaults() -> PogodaWidgetEntry? {
        guard let defaults = UserDefaults(suiteName: "group.pogoda.net") else { return nil }
        guard
            let city = defaults.string(forKey: "widget.city"),
            let summary = defaults.string(forKey: "widget.summary")
        else { return nil }

        let temperature = defaults.integer(forKey: "widget.temperature")
        let icon = defaults.string(forKey: "widget.topIcon") ?? "cloud.sun.fill"

        var days = [PogodaWidgetDay]()
        if let rawDays = defaults.array(forKey: "widget.days") as? [[String: Any]] {
            for day in rawDays.prefix(5) {
                guard
                    let weekday = day["weekday"] as? String,
                    let icon = day["icon"] as? String
                else { continue }

                days.append(
                    PogodaWidgetDay(
                        weekday: weekday,
                        precipitation: day["precipitation"] as? Int ?? 0,
                        icon: icon,
                        minTemp: day["minTemp"] as? Int ?? 0,
                        maxTemp: day["maxTemp"] as? Int ?? 0
                    )
                )
            }
        }

        let normalizedDays = days.isEmpty ? PogodaWidgetEntry.sample.days : days
        return PogodaWidgetEntry(
            date: Date(),
            city: city,
            summary: summary,
            temperature: temperature,
            topIcon: icon,
            days: normalizedDays
        )
    }
}

struct PogodaWidgetEntryView: View {
    var entry: PogodaWidgetProvider.Entry

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(red: 0.13, green: 0.31, blue: 0.78))

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    HStack(spacing: 6) {
                        Image(systemName: entry.topIcon)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.96))
                        Text("\(entry.temperature)°")
                            .font(.system(size: 42, weight: .medium))
                            .foregroundStyle(.white)
                    }

                    Spacer(minLength: 8)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(entry.summary)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                        Text(entry.city)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 0) {
                    ForEach(entry.days, id: \.self) { day in
                        ForecastColumn(day: day)
                        if day != entry.days.last {
                            Spacer(minLength: 6)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
        .widgetURL(URL(string: "pogoda://open"))
        .widgetBackgroundCompat(Color.clear)
    }
}

private struct ForecastColumn: View {
    let day: PogodaWidgetDay

    var body: some View {
        VStack(spacing: 4) {
            Text(day.weekday)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.96))

            Text("\(day.precipitation)%")
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(.white.opacity(0.9))

            Image(systemName: day.icon)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(.white.opacity(0.95))
                .frame(height: 18)

            Text("\(day.minTemp)°/\(day.maxTemp)°")
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(.white.opacity(0.9))
        }
        .frame(maxWidth: .infinity)
    }
}

struct PogodaWidget: Widget {
    let kind: String = "PogodaWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PogodaWidgetProvider()) { entry in
            PogodaWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Погода")
        .description("Краткий прогноз на 5 дней.")
        .supportedFamilies([.systemMedium])
    }
}



private extension PogodaWidgetEntry {
    static let sample = PogodaWidgetEntry(
        date: Date(),
        city: "Харьков",
        summary: "Переменная облачность",
        temperature: 19,
        topIcon: "cloud.sun.fill",
        days: [
            .init(weekday: "чт", precipitation: 74, icon: "cloud.fill", minTemp: 5, maxTemp: 15),
            .init(weekday: "пт", precipitation: 74, icon: "cloud.bolt.rain.fill", minTemp: 5, maxTemp: 15),
            .init(weekday: "сб", precipitation: 74, icon: "cloud.fill", minTemp: 5, maxTemp: 15),
            .init(weekday: "вс", precipitation: 74, icon: "cloud.bolt.rain.fill", minTemp: 5, maxTemp: 15),
            .init(weekday: "пн", precipitation: 74, icon: "cloud.fill", minTemp: 5, maxTemp: 15)
        ]
    )
}

private extension View {
    @ViewBuilder
    func widgetBackgroundCompat(_ color: Color) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(for: .widget) { color }
        } else {
            background(color)
        }
    }
}
