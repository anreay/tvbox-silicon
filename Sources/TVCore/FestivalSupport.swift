import Foundation

// The few feed types the holidays still need, kept here after the messages and release feeds were removed from this
// build. Festivals aim at a build the same way messages did (platform, channel, version, build number, dates), so the
// shapes they share live on without the message and update features themselves.

/// Text in several languages, keyed by the app's localization names ("en", "zh-Hans", ...).
/// A plain string in the feed counts as English.
public struct LocalizedText: Codable, Sendable, Hashable, ExpressibleByStringLiteral {
    public var values: [String: String]
    public init(_ values: [String: String]) { self.values = values }
    public init(stringLiteral value: String) { values = ["en": value] }
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) { values = ["en": text] }
        else { values = try container.decode([String: String].self) }
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(values)
    }
    /// The text in the app's current language, else English.
    public func text(language: String? = nil) -> String {
        values[L10n.resolvedLanguage(language)] ?? values["en"] ?? values.values.first ?? ""
    }
}

/// A dotted version number; missing parts count as zero, so 1.1 == 1.1.0.
public struct AppVersion: Comparable, Hashable, Sendable {
    public let parts: [Int]
    public init(_ text: String) {
        var parts = text.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        while parts.count > 1, parts.last == 0 { parts.removeLast() }
        self.parts = parts
    }
    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        for index in 0..<max(lhs.parts.count, rhs.parts.count) {
            let left = index < lhs.parts.count ? lhs.parts[index] : 0
            let right = index < rhs.parts.count ? rhs.parts[index] : 0
            if left != right { return left < right }
        }
        return false
    }
}

/// What a feed entry can be aimed at, and the validator a holiday feed is read with.
public enum MessageFeed {
    /// The response headers that name a version of a feed file. Sent back, they let the server answer
    /// 304 Not Modified without a body.
    public struct Validator: Codable, Sendable, Equatable {
        public var etag: String?
        public var lastModified: String?
        public init(etag: String? = nil, lastModified: String? = nil) { self.etag = etag; self.lastModified = lastModified }
    }

    /// This app, as a feed entry aims at it: the platform, the channel, the version and the build number.
    public struct Build: Sendable {
        public static var platform: String {
            #if os(macOS)
            "macos"
            #elseif os(tvOS)
            "tvos"
            #else
            "ios"
            #endif
        }
        public var platform: String
        public var appStore: Bool
        public var version: String
        public var number: Int
        public init(platform: String = Build.platform, appStore: Bool, version: String, number: Int) {
            self.platform = platform; self.appStore = appStore; self.version = version; self.number = number
        }
    }

    public enum Message {
        /// When a `start` or `end` is: an ISO 8601 time, or a date (UTC).
        public static func date(_ text: String) -> Date? {
            let formatter = ISO8601DateFormatter()
            if let date = formatter.date(from: text) { return date }
            formatter.formatOptions = [.withFullDate]
            return formatter.date(from: text)
        }
    }
}
