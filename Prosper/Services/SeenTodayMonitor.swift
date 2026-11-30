import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings
import os.log

private let logger = Logger(subsystem: "com.mostafa.prosper", category: "seenToday")

/// Starts and reads the "used today" watch (UX-33): one small event per tier
/// for every app and website token Stolen Glance knows. App only; the monitor
/// records what fires through `SeenToday`.
enum SeenTodayMonitor {
    /// Tokens watched at most. Unlabelled ones go first, so they are always
    /// in. iOS does not say how many events one activity may hold; if it
    /// refuses, the watch falls back to the first tier only.
    static let maxItems = 120
    fileprivate static let fingerprintKey = "seenToday.fingerprint"

    /// One thing that can be labelled from the Used today list.
    enum Item: Hashable {
        case app(ApplicationToken)
        case web(WebDomainToken)
    }

    /// Watches `apps` and `web` from now on, every day. Cheap to call often:
    /// nothing is restarted unless the set of tokens changed. Pass unlabelled
    /// ones first: past `maxItems`, the first ones are kept.
    static func refresh(apps: [ApplicationToken], web: [WebDomainToken]) {
        var index: [String: Data] = [:]
        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        var firstTier: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        let encoder = JSONEncoder()

        func add(_ kind: SeenToday.Kind, data: Data, event: (Int) -> DeviceActivityEvent) {
            let key = SeenToday.key(for: data)
            index["\(kind.rawValue).\(key)"] = data
            for minutes in SeenToday.tiers {
                let name = SeenToday.eventName(kind: kind, key: key, minutes: minutes)
                events[name] = event(minutes)
                if minutes == SeenToday.tiers[0] { firstTier[name] = event(minutes) }
            }
        }

        var room = maxItems
        for token in apps where room > 0 {
            guard let data = try? encoder.encode(token) else { continue }
            add(.app, data: data) { event(applications: [token], webDomains: [], minutes: $0) }
            room -= 1
        }
        for token in web where room > 0 {
            guard let data = try? encoder.encode(token) else { continue }
            add(.web, data: data) { event(applications: [], webDomains: [token], minutes: $0) }
            room -= 1
        }

        let fingerprint = index.keys.sorted().joined(separator: ",")
        let defaults = SeenToday.appGroup
        guard !index.isEmpty, defaults?.string(forKey: fingerprintKey) != fingerprint else { return }
        SeenToday.saveIndex(index)

        // Off the main thread: startMonitoring can block for a long time
        // (QA-10). The box carries the events across; nothing else touches
        // them.
        let job = Job(all: events, fallback: firstTier, fingerprint: fingerprint, count: index.count)
        Task.detached(priority: .utility) { job.run() }
    }

    /// The events to install, handed to a background task whole.
    private final class Job: @unchecked Sendable {
        let allEvents: [DeviceActivityEvent.Name: DeviceActivityEvent]
        let fallback: [DeviceActivityEvent.Name: DeviceActivityEvent]
        let fingerprint: String
        let count: Int

        init(all: [DeviceActivityEvent.Name: DeviceActivityEvent],
             fallback: [DeviceActivityEvent.Name: DeviceActivityEvent], fingerprint: String, count: Int) {
            self.allEvents = all
            self.fallback = fallback
            self.fingerprint = fingerprint
            self.count = count
        }

        func run() {
            let center = DeviceActivityCenter()
            let schedule = DeviceActivitySchedule(
                intervalStart: DateComponents(hour: 0, minute: 0),
                intervalEnd: DateComponents(hour: 23, minute: 59),
                repeats: true
            )
            do {
                do {
                    try center.startMonitoring(SeenToday.activityName, during: schedule, events: allEvents)
                } catch {
                    logger.error("Used today: all tiers refused (\(self.allEvents.count) events), first tier only: \(String(describing: error), privacy: .public)")
                    try center.startMonitoring(SeenToday.activityName, during: schedule, events: fallback)
                }
                SeenToday.appGroup?.set(fingerprint, forKey: SeenTodayMonitor.fingerprintKey)
                logger.notice("Used today: watching \(self.count) items")
            } catch {
                logger.error("Used today: not watching: \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// What was used today, heaviest first, with its tier in minutes.
    static func usedToday() -> [(item: Item, minutes: Int)] {
        let index = SeenToday.index()
        let decoder = JSONDecoder()
        return SeenToday.today()
            .compactMap { id, minutes -> (Item, Int)? in
                guard let data = index[id] else { return nil }
                if id.hasPrefix(SeenToday.Kind.app.rawValue + "."),
                   let token = try? decoder.decode(ApplicationToken.self, from: data) {
                    return (.app(token), minutes)
                }
                if id.hasPrefix(SeenToday.Kind.web.rawValue + "."),
                   let token = try? decoder.decode(WebDomainToken.self, from: data) {
                    return (.web(token), minutes)
                }
                return nil
            }
            .sorted { $0.1 > $1.1 }
    }

    /// Counts the whole day on iOS 17.4+, so a watch started at 3 PM still
    /// knows about the morning.
    private static func event(applications: Set<ApplicationToken>, webDomains: Set<WebDomainToken>,
                              minutes: Int) -> DeviceActivityEvent {
        if #available(iOS 17.4, *) {
            return DeviceActivityEvent(applications: applications, webDomains: webDomains,
                                       threshold: DateComponents(minute: minutes), includesPastActivity: true)
        }
        return DeviceActivityEvent(applications: applications, webDomains: webDomains,
                                   threshold: DateComponents(minute: minutes))
    }
}
