import Foundation
import CryptoKit
import DeviceActivity

/// Which of the apps and websites Stolen Glance knows were used today, and
/// roughly how much (UX-33). Compiled into the app and ProsperMonitor.
///
/// The usage report can show every app used today, but it cannot hand a tap
/// back to the app (UX-31), so nothing in it can be labelled. The monitor
/// can write to the App Group, though. So the app watches each known app and
/// website token with its own small events (1, 15 and 60 minutes, counting
/// the whole day), and the monitor notes each one reached here. The app then
/// draws its own "Used today" list from it, one tap per label.
///
/// Items are keyed by a short hash of their token, which stays the same from
/// one day to the next, so a record always points at the right token.
enum SeenToday {
    nonisolated(unsafe) static let activityName = DeviceActivityName("prosper.seen")
    static let eventPrefix = "prosper.seen."
    /// Minutes of use that each raise an item's tier. The first says "used".
    static let tiers = [1, 15, 60]

    enum Kind: String, Codable, Sendable { case app = "a", web = "w" }

    /// One item's event name: `prosper.seen.<kind>.<key>.<minutes>`.
    static func eventName(kind: Kind, key: String, minutes: Int) -> DeviceActivityEvent.Name {
        DeviceActivityEvent.Name("\(eventPrefix)\(kind.rawValue).\(key).\(minutes)")
    }

    /// The item and tier an event stands for; nil for anyone else's event.
    static func parse(_ event: DeviceActivityEvent.Name) -> (id: String, minutes: Int)? {
        guard event.rawValue.hasPrefix(eventPrefix) else { return nil }
        let parts = event.rawValue.dropFirst(eventPrefix.count).split(separator: ".")
        guard parts.count == 3, Kind(rawValue: String(parts[0])) != nil, let minutes = Int(parts[2]) else { return nil }
        return ("\(parts[0]).\(parts[1])", minutes)
    }

    /// A short, stable key for a token's encoded form.
    static func key(for tokenData: Data) -> String {
        SHA256.hash(data: tokenData).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - The record (written by the monitor, read by the app)

    static var appGroup: UserDefaults? { UserDefaults(suiteName: PersistenceConfig.appGroupID) }
    private static let recordKey = "seenToday"
    private static let indexKey = "seenToday.index"

    /// Notes that an item reached `minutes` today. Only the highest tier is
    /// kept; a monitor restarted mid-day re-delivers lower ones.
    static func record(_ event: DeviceActivityEvent.Name, at date: Date = .now,
                       defaults: UserDefaults? = appGroup, calendar: Calendar = .current) {
        guard let defaults, let (id, minutes) = parse(event) else { return }
        let day = DayReport.key(for: date, calendar: calendar)
        var all = load(defaults)
        var items = all[day] ?? [:]
        items[id] = max(items[id] ?? 0, minutes)
        all[day] = items
        // Today and yesterday only.
        let keep = Set([day, DayReport.key(for: date.addingTimeInterval(-86_400), calendar: calendar)])
        all = all.filter { keep.contains($0.key) }
        if let data = try? JSONEncoder().encode(all) { defaults.set(data, forKey: recordKey) }
    }

    /// Every item seen today (`"a.<key>"` or `"w.<key>"`) and its tier.
    static func today(at date: Date = .now, defaults: UserDefaults? = appGroup,
                      calendar: Calendar = .current) -> [String: Int] {
        guard let defaults else { return [:] }
        return load(defaults)[DayReport.key(for: date, calendar: calendar)] ?? [:]
    }

    private static func load(_ defaults: UserDefaults) -> [String: [String: Int]] {
        guard let data = defaults.data(forKey: recordKey) else { return [:] }
        return (try? JSONDecoder().decode([String: [String: Int]].self, from: data)) ?? [:]
    }

    // MARK: - The index (written by the app when it schedules)

    /// The encoded token behind each item id, so the app can turn a record
    /// back into something it can draw and label.
    static func saveIndex(_ index: [String: Data], defaults: UserDefaults? = appGroup) {
        guard let defaults, let data = try? JSONEncoder().encode(index) else { return }
        defaults.set(data, forKey: indexKey)
    }

    static func index(defaults: UserDefaults? = appGroup) -> [String: Data] {
        guard let defaults, let data = defaults.data(forKey: indexKey) else { return [:] }
        return (try? JSONDecoder().decode([String: Data].self, from: data)) ?? [:]
    }

    /// Words for a tier, as the row shows it.
    static func tierText(_ minutes: Int) -> String {
        switch minutes {
        case 60...: "1h or more"
        case 15...: "15 min or more"
        default: "A little"
        }
    }
}
