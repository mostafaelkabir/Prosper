import Foundation
import Testing
@testable import Prosper

/// The Used today record (UX-33): written by ProsperMonitor, where nobody can
/// watch it, and read by Label your day.
struct SeenTodayTests {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "SeenTodayTests.\(UUID().uuidString)")!
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        return calendar
    }

    private func date(_ day: Int, hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    @Test func eventNamesRoundTrip() {
        let name = SeenToday.eventName(kind: .app, key: "abc123", minutes: 15)
        let parsed = SeenToday.parse(name)
        #expect(parsed?.id == "a.abc123")
        #expect(parsed?.minutes == 15)
    }

    @Test func otherEventsAreNotOurs() {
        #expect(SeenToday.parse(WasteMarkLog.eventName(15)) == nil)
        #expect(SeenToday.parse(.init("prosper.seen.x.abc.1")) == nil)
        #expect(SeenToday.parse(.init("prosper.seen.a.abc")) == nil)
    }

    @Test func keysAreStableAndShort() {
        let data = Data("token".utf8)
        #expect(SeenToday.key(for: data) == SeenToday.key(for: data))
        #expect(SeenToday.key(for: data) != SeenToday.key(for: Data("other".utf8)))
        #expect(SeenToday.key(for: data).count == 16)
    }

    @Test func keepsTheHighestTierOnly() {
        let defaults = freshDefaults()
        let now = date(30, hour: 14)
        // A restarted monitor re-delivers a lower tier after a higher one.
        SeenToday.record(SeenToday.eventName(kind: .app, key: "k", minutes: 15), at: now, defaults: defaults, calendar: calendar)
        SeenToday.record(SeenToday.eventName(kind: .app, key: "k", minutes: 1), at: now, defaults: defaults, calendar: calendar)
        SeenToday.record(SeenToday.eventName(kind: .web, key: "w", minutes: 1), at: now, defaults: defaults, calendar: calendar)
        let today = SeenToday.today(at: now, defaults: defaults, calendar: calendar)
        #expect(today == ["a.k": 15, "w.w": 1])
    }

    @Test func aNewDayStartsEmptyAndOldDaysAreDropped() {
        let defaults = freshDefaults()
        SeenToday.record(SeenToday.eventName(kind: .app, key: "old", minutes: 60), at: date(27, hour: 10), defaults: defaults, calendar: calendar)
        SeenToday.record(SeenToday.eventName(kind: .app, key: "y", minutes: 1), at: date(29, hour: 22), defaults: defaults, calendar: calendar)
        #expect(SeenToday.today(at: date(30, hour: 1), defaults: defaults, calendar: calendar).isEmpty)
        SeenToday.record(SeenToday.eventName(kind: .app, key: "t", minutes: 1), at: date(30, hour: 9), defaults: defaults, calendar: calendar)
        #expect(SeenToday.today(at: date(30, hour: 9), defaults: defaults, calendar: calendar) == ["a.t": 1])
        // Yesterday is still there; three days ago is gone.
        #expect(SeenToday.today(at: date(29, hour: 23), defaults: defaults, calendar: calendar) == ["a.y": 1])
        #expect(SeenToday.today(at: date(27, hour: 11), defaults: defaults, calendar: calendar).isEmpty)
    }

    @Test func tierWords() {
        #expect(SeenToday.tierText(1) == "A little")
        #expect(SeenToday.tierText(15) == "15 min or more")
        #expect(SeenToday.tierText(60) == "1h or more")
    }
}
