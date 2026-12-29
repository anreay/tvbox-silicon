import SwiftUI
import TVCore

/// What airs this week, as Discover's Airing Today shelves and their week page show it. Read only.
@MainActor enum CommunityTools {
    static func make(_ context: AgentToolContext) -> [AppTool] {
        var tools: [AppTool] = []
        if context.isAvailable(.discover) {
            tools += [
                AppTool("discover_calendar", .read, """
                    What airs this week, as Discover's Anime Airing Today and Series Airing Today shelves and their week \
                    page show it: each title with its episode, air time (the device's time zone) and network. Titles \
                    TMDB knows come as cards that open their Discover page (title_id for discover_open).
                    """, Schema.object([
                        "kind": Schema.string("Anime or series (default anime).", enum: ["anime", "tv"]),
                        "day": Schema.string("Which day (default today); week gives all seven.",
                                             enum: ["today", "tomorrow", "week"] + weekdays),
                    ])) { args in try await calendar(args, context) },
            ]
        }
        return tools
    }

    private static let weekdays = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

    /// A local time for the model: the device's zone, to the minute.
    private static func local(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd HH:mm"
        return format.string(from: date)
    }

    private static func card(_ item: TMDBCatalog.Item, subtitle: String?) -> AgentCard {
        AgentCard(id: item.key, title: item.name, subtitle: subtitle, poster: item.poster,
                  play: ["title_id": .str(item.key), "title": .str(item.name)], action: "discover_open",
                  symbol: item.mediaType == .tv ? "tv" : "film")
    }

    // MARK: Calendar

    private static func calendar(_ args: AgentArguments, _ context: AgentToolContext) async throws -> JSONValue {
        try context.require(.discover)
        let kind: TMDBCalendar.Kind = try args.choice("kind", ["anime", "tv"]) == "tv" ? .tv : .anime
        let day = try args.choice("day", ["today", "tomorrow", "week"] + weekdays) ?? "today"
        let week = try await AgentToolKit.withTimeout(30, "The calendar") { try await TMDBCalendar.week(kind) }
        let days: [TMDBCalendar.Day]
        switch day {
        case "week": days = week.days
        case "today": days = week.today().map { [$0] } ?? []
        case "tomorrow":
            guard let tomorrow = week.today(Date().addingTimeInterval(24 * 3600)) else {
                throw AgentToolError("Tomorrow is in next week's calendar, which isn't out yet.")
            }
            days = [tomorrow]
        default:
            let number = (weekdays.firstIndex(of: day) ?? 0) + 1
            days = week.days.filter { $0.weekday == number }
        }
        var cards: [AgentCard] = []
        var listed: [JSONValue] = []
        for entry in days {
            let items: [JSONValue] = entry.items.map { item in
                var titleID: String?
                if let work = item.tmdb {
                    let catalog = TMDBCatalog.Item(id: work.id, mediaType: work.type, name: item.title, originalName: item.originalTitle,
                                                   year: nil, overview: item.overview ?? "", poster: item.cover, backdrop: nil,
                                                   rating: item.rating, genreIDs: [])
                    context.titles[catalog.key] = catalog
                    titleID = catalog.key
                    let episode = item.episode.map { L10n.text("Episode %@", String($0)) }
                    let time = item.airDate?.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: L10n.locale))
                    let subtitle = [episode, time].compactMap { $0 }.joined(separator: " · ")
                    if cards.count < 30 { cards.append(card(catalog, subtitle: subtitle.isEmpty ? item.network : subtitle)) }
                }
                return .obj([
                    "title": .str(item.title), "original_title": item.originalTitle == item.title ? nil : .text(item.originalTitle),
                    "season": item.season.map { .num($0) }, "episode": item.episode.map { .num($0) },
                    "airs": item.airDate.map { .str(local($0)) }, "network": .text(item.network),
                    "rating": item.rating.flatMap { $0 > 0 ? .num($0) : nil }, "title_id": titleID.map { .str($0) },
                ])
            }
            listed.append(.obj(["date": .str(entry.date), "weekday": .str(weekdays[max(0, min(6, entry.weekday - 1))]),
                                "titles": .capped("items", items, limit: day == "week" ? 15 : 40)]))
        }
        var note: JSONValue?
        if listed.isEmpty { note = .str("Nothing is listed for that day.") } else if week.stale { note = .str("The calendar couldn't be refreshed; this is an older copy.") }
        return AgentCard.attach(cards, to: .obj([
            "kind": .str(kind.rawValue), "days": .list(listed), "now": .str(local(Date())),
            "note": note,
        ]))
    }
}
