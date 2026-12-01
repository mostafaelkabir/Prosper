import SwiftUI

/// Where the hours went, one card per label (UX-29). Rendered in the report
/// extension, which is the only place iOS shows per-app time; the app hosts it
/// above its label buttons.
struct DayLedgerView: View {
    let ledger: DayLedger

    /// Cards lift in one after another and their bars grow (`ChartMotion`).
    @State private var shown = false
    /// The label picked in the legend. Nil shows every label.
    @State private var focus: TimeClass?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The biggest row anywhere, so bars compare across the cards.
    private var peak: TimeInterval {
        ledger.groups.flatMap(\.rows).map(\.duration).max() ?? 1
    }

    private var visibleGroups: [DayLedger.Group] {
        guard let focus else { return ledger.groups }
        return ledger.groups.filter { $0.timeClass == focus }
    }

    var body: some View {
        ScrollView {
            if ledger.isEmpty {
                emptyState
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    summary
                        .riseIn(shown, order: 0)
                    ForEach(Array(visibleGroups.enumerated()), id: \.element.id) { index, group in
                        card(group)
                            .riseIn(shown, order: 1 + index)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                // Clears the floating tab bar when Insights hosts this list.
                .padding(.bottom, 96)
            }
        }
        .onFirstAppear($shown)
        .sensoryFeedback(.selection, trigger: focus)
    }

    // MARK: - The whole day in one bar

    /// The total, the day as one bar in the label colours, and a legend that
    /// is also the filter: tap a label and the number, the bar and the list
    /// become that label's; tap it again for everything (Telegram's storage
    /// chart, where a tapped slice takes over the centre figure,
    /// 60fps.design/shots/telegram-storage-pie-chart-interaction).
    private var summary: some View {
        let shownTime = focus.map(ledger.balance.value) ?? ledger.balance.total
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(focus?.ledgerTitle ?? "On this iPhone")
                    .labelCaps()
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(shownTime.usageFormatted)
                        .font(ProsperFont.hero(40))
                        .monospacedDigit()
                        .foregroundStyle(ProsperColor.ink)
                        .contentTransition(.numericText())
                    if let focus {
                        Text("\(Int((ledger.balance.fraction(focus) * 100).rounded()))% of screen time")
                            .scaledFont(14)
                            .foregroundStyle(ProsperColor.ink2)
                            .transition(.opacity)
                    }
                }
            }
            .accessibilityElement(children: .combine)

            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(DayLedger.order, id: \.self) { timeClass in
                        let fraction = ledger.balance.fraction(timeClass)
                        if fraction > 0 {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(timeClass.color)
                                .opacity(focus == nil || focus == timeClass ? 1 : 0.25)
                                .frame(width: max(3, (geo.size.width - 6) * fraction))
                        }
                    }
                }
                // The day fills in from the left, label by label.
                .growIn(shown, delay: 0.1)
            }
            .frame(height: 12)
            .accessibilityHidden(true)

            legend
        }
    }

    /// One pill per label with time in it, in the order of the bar.
    private var legend: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(DayLedger.order, id: \.self) { timeClass in
                    if ledger.balance.value(timeClass) > 0 {
                        legendPill(timeClass)
                    }
                }
            }
            .padding(.horizontal, 20)
        }
        // Edge to edge, so a pill slides under the screen edge, not a margin.
        .padding(.horizontal, -20)
    }

    private func legendPill(_ timeClass: TimeClass) -> some View {
        let selected = focus == timeClass
        return Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) {
                focus = selected ? nil : timeClass
            }
        } label: {
            HStack(spacing: 6) {
                Circle().fill(timeClass.color).frame(width: 8, height: 8)
                Text(timeClass.legendTitle)
                    .scaledFont(13, weight: .semibold)
                    .foregroundStyle(ProsperColor.ink)
                Text(ledger.balance.value(timeClass).usageFormatted)
                    .scaledFont(13)
                    .monospacedDigit()
                    .foregroundStyle(ProsperColor.ink2)
            }
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(selected ? ProsperColor.wash(timeClass.color) : ProsperColor.surface, in: Capsule())
            .overlay(
                Capsule().strokeBorder(selected ? timeClass.color.opacity(0.55) : ProsperColor.line,
                                       lineWidth: selected ? 1.5 : 1)
            )
            .frame(minHeight: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(AuroraPressStyle(depth: 0.95))
        .accessibilityLabel("\(timeClass.ledgerTitle), \(ledger.balance.value(timeClass).usageFormatted)")
        .accessibilityHint(selected ? "Shows every label again" : "Shows only this label")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - One label

    /// "Social 1h 12m of it", with a thin bar of its share (UX-34). Social is
    /// a view on the time, not a label: Instagram stays Distracting and on
    /// the block list, Messages stays in Rest & people.
    private func socialLine(_ group: DayLedger.Group) -> some View {
        let share = group.total > 0 ? min(1, group.social / group.total) : 0
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "person.2.fill")
                    .scaledFont(12, weight: .semibold)
                    .foregroundStyle(ProsperColor.ink2)
                    .accessibilityHidden(true)
                Text("Social")
                    .scaledFont(13, weight: .semibold)
                    .foregroundStyle(ProsperColor.ink)
                Text("\(group.social.usageFormatted) of it")
                    .scaledFont(13)
                    .monospacedDigit()
                    .foregroundStyle(ProsperColor.ink2)
                Spacer(minLength: 0)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(ProsperColor.surface2)
                    Capsule()
                        .fill(group.timeClass.color.opacity(0.55))
                        .frame(width: max(3, geo.size.width * share))
                        .growIn(shown, delay: 0.2)
                }
            }
            .frame(height: 5)
            .accessibilityHidden(true)
        }
        .padding(10)
        .background(ProsperColor.surface2.opacity(0.5), in: RoundedRectangle(cornerRadius: AuroraShape.inset, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Social: \(group.social.usageFormatted) of \(group.timeClass.ledgerTitle)")
    }

    private func card(_ group: DayLedger.Group) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Circle()
                    .fill(group.timeClass.color)
                    .frame(width: 10, height: 10)
                Text(group.timeClass.ledgerTitle)
                    .scaledFont(17, weight: .semibold)
                    .foregroundStyle(ProsperColor.ink)
                Spacer(minLength: 8)
                Text(group.total.usageFormatted)
                    .scaledFont(17, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(group.timeClass.color)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            if group.social >= 60 {
                socialLine(group)
            }

            if group.timeClass == .unclassified {
                Text(group.rows.isEmpty
                    ? "Time iOS did not tie to a single app or site."
                    : "Nothing here counts as productive or distracting until you label it with Label.")
                    .scaledFont(13)
                    .foregroundStyle(ProsperColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(group.rows) { item in
                rowContent(item, color: group.timeClass.color)
            }

            if group.hiddenCount > 0 {
                Text("and \(group.hiddenCount) more, \(group.hiddenDuration.usageFormatted) together")
                    .scaledFont(13)
                    .foregroundStyle(ProsperColor.ink2)
            }
        }
        .auroraCard()
    }

    private func rowContent(_ item: UsageItem, color: Color) -> some View {
        HStack(spacing: 12) {
            UsageIcon(item, size: 36)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(item.name)
                        .scaledFont(15, weight: .medium)
                        .foregroundStyle(ProsperColor.ink)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(item.duration.usageFormatted)
                        .scaledFont(15, weight: .semibold)
                        .monospacedDigit()
                        .foregroundStyle(ProsperColor.ink)
                }
                GeometryReader { geo in
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, geo.size.width * item.duration / max(peak, 1)))
                        .growIn(shown, delay: 0.25)
                }
                .frame(height: 5)
                .background(Capsule().fill(ProsperColor.surface2))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.name), \(item.duration.usageFormatted)")
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "hourglass")
                .scaledFont(36)
                .foregroundStyle(ProsperColor.ink2)
            Text("No usage recorded yet")
                .scaledFont(17, weight: .semibold)
                .foregroundStyle(ProsperColor.ink)
            Text("Your apps and sites appear here as you use your iPhone. Apple updates it every few minutes.")
                .scaledFont(14)
                .foregroundStyle(ProsperColor.ink2)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

extension TimeClass {
    /// The label as a heading in the ledger and on the label buttons.
    var ledgerTitle: String {
        switch self {
        case .productive: "Productive"
        case .distracting: "Distracting"
        case .rest: "Rest & people"
        case .unclassified: "Not labelled yet"
        }
    }

    /// The label on a legend pill, short enough for four to a row.
    var legendTitle: String {
        self == .unclassified ? "Not labelled" : shortTitle
    }
}
