import Testing
import Foundation
import SwiftUI
@testable import Prosper

/// The parts of the Insights and control pass that are arithmetic or a fixed
/// rule, not a look (UX-35).
@MainActor
struct InsightsChromeTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        return calendar
    }

    private let locale = Locale(identifier: "en_US")

    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test func todayIsNamedInFull() {
        let caption = StatsView.Range.day.caption(endingOn: day(2026, 12, 1), calendar: calendar, locale: locale)
        #expect(caption == "Tuesday, Dec 1")
    }

    @Test func sevenDaysCountsTodayAsTheSeventh() {
        let caption = StatsView.Range.week.caption(endingOn: day(2026, 12, 1), calendar: calendar, locale: locale)
        #expect(caption == "Nov 25 – Dec 1")
    }

    @Test func thirtyDaysCountsTodayAsTheThirtieth() {
        let caption = StatsView.Range.month.caption(endingOn: day(2026, 12, 1), calendar: calendar, locale: locale)
        #expect(caption == "Nov 2 – Dec 1")
    }

    /// The caption and the report must describe the same days, at any hour.
    @Test(arguments: [0, 9, 23])
    func captionStartsWhereTheFilterStarts(hour: Int) {
        let now = day(2026, 3, 10, hour: hour)
        for range in StatsView.Range.allCases {
            let start = UsageReportFilter.startDate(daysBack: range.daysBack, now: now, calendar: calendar)
            let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: now)).day
            #expect(days == range.daysBack)
        }
    }

    /// A legend pill has to fit four to a row, and never reads "Label", which
    /// is the unlabelled chip's call to action elsewhere.
    @Test func legendTitlesAreShortAndSayWhatTheyAre() {
        #expect(TimeClass.unclassified.legendTitle == "Not labelled")
        #expect(TimeClass.rest.legendTitle == "Rest")
        for timeClass in TimeClass.allCases {
            #expect(timeClass.legendTitle.count <= 12)
        }
    }

    /// Three radii, in order: a card is rounder than a control, a control
    /// rounder than a tile inside a card.
    @Test func shapesStepDown() {
        #expect(AuroraShape.card > AuroraShape.control)
        #expect(AuroraShape.control > AuroraShape.inset)
    }
}
