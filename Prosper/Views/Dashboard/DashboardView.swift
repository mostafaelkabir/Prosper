import SwiftUI
import SwiftData
import DeviceActivity

/// Today (UX-10, simplified in UX-32): today's ring, then the two moves the app
/// is for, Label and Lock now, then the streak as the reward. The ring is live:
/// the ProsperReport extension classifies real Screen Time by the user's labels
/// (UX-9/E2.5b). Ranges, insights and the rest live on Insights.
struct DashboardView: View {
    var onResumeSetup: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var connected = ConnectedDevices.shared
    @ObservedObject private var checkIn = NightlyCheckInCenter.shared

    @Query(sort: \BlockSession.startedAt, order: .reverse) private var sessions: [BlockSession]
    @Query private var allSettings: [UserSettings]

    @State private var showCreateBlock = false
    @State private var showClassify = false
    @State private var pendingPrefill: BlockPrefill?
    /// Start of the day the report filters were built for; see `ReportDayTracker`.
    @State private var reportDay = Calendar.current.startOfDay(for: .now)

    private var settings: UserSettings? { allSettings.first }
    private var activeSession: BlockSession? { sessions.first { $0.isActive } }
    private var hasWasteList: Bool {
        (settings?.wasteAppCount ?? 0) > 0 || !(settings?.wasteDomains.isEmpty ?? true)
    }

    /// Whether the user has labelled anything in any of the three classes. Drives
    /// the "classify your apps" nudge — without labels the hero is all
    /// Unclassified, and this is the honest fix (not fake data).
    private var hasAnyClassification: Bool {
        guard let s = settings else { return false }
        return (s.wasteAppCount > 0)
            || !s.wasteDomains.isEmpty
            || s.productiveSelectionData != nil || !s.productiveDomains.isEmpty
            || s.restSelectionData != nil || !s.restDomains.isEmpty
    }

    /// A fingerprint of the current four-class labels. The `.todayBalance` report
    /// is rendered by the ProsperReport extension in a separate process and iOS
    /// caches it by `(context, filter)` — `SharedClassification.load()` only runs
    /// inside `makeConfiguration`, which the system will not call again while the
    /// context and filter are unchanged. So after the user tags a site or app the
    /// hero would keep showing the stale, pre-classification split. Folding this
    /// signature into the report's `.id` re-embeds it on any label change, forcing
    /// a fresh `makeConfiguration` that re-reads the snapshot. Derived from the
    /// SwiftData `settings` (updated by the editor via @Query), so it changes
    /// whether the labels were edited from Settings or the Today "Classify" sheet.
    private var classificationSignature: Int { settings?.labelSignature ?? 0 }

    /// The report day as an id component.
    private var dayKey: Int { Int(reportDay.timeIntervalSince1970) }

    // MARK: - Real focus streak (UX-13)

    /// Genuine focus sessions only — completed *and* at least the meaningful
    /// minimum (UX-21). A short trial block never counts toward the streak, so
    /// it means something and the numbers are true.
    private var focusSessions: [BlockSession] {
        sessions.filter { $0.countsAsFocus }
    }
    private var completedCount: Int { focusSessions.count }

    private func dayHasSession(_ day: Date) -> Bool {
        let cal = Calendar.current
        return focusSessions.contains { cal.isDate($0.startedAt, inSameDayAs: day) }
    }

    /// Consecutive days with a completed session, counting back from today. A
    /// pending (not-yet-completed) today does not break yesterday's streak.
    private var currentStreak: Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: .now)
        if !dayHasSession(day) {
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var streak = 0
        while dayHasSession(day) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return streak
    }

    /// This calendar week's seven cells (locale week-to-date).
    private var weekDays: [StreakDay] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        guard let week = cal.dateInterval(of: .weekOfYear, for: today) else { return [] }
        return (0..<7).compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: offset, to: week.start) else { return nil }
            let label = d.formatted(.dateTime.weekday(.abbreviated)).uppercased()
            let state: StreakDay.State
            if cal.isDate(d, inSameDayAs: today) {
                state = .current
            } else if d > today {
                state = .upcoming
            } else {
                state = dayHasSession(d) ? .done : .upcoming
            }
            return StreakDay(label: label, state: state)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    if let settings, !settings.hasCompletedSetup {
                        setupCard
                    }

                    // First on the screen: the two moves the app is for.
                    actions

                    // E10.1: tonight's question, or the winning streak.
                    if checkIn.isEnabled {
                        NightlyCheckInCard()
                    }

                    if let session = activeSession {
                        activeBlockCard(session)
                    }

                    heroCard

                    // M7.5: the Mac's day, from the user's iCloud account.
                    ForEach(connected.devices) { device in
                        RemoteDeviceCard(device: device)
                    }

                    // The reward, once there is one to show. Before the first
                    // lock the Lock now button is the whole ask (UX-32).
                    if completedCount > 0 {
                        StreakStrip(
                            title: "\(currentStreak)-day focus streak",
                            days: weekDays,
                            onGoal: {}
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(ProsperColor.background)
            .toolbar(.hidden, for: .navigationBar)
            .tracksReportDay($reportDay)
            .sheet(isPresented: $showCreateBlock) { CreateBlockView() }
            .sheet(isPresented: $showClassify) { NavigationStack { LabelDayView() } }
            .sheet(item: $pendingPrefill) { CreateBlockView(prefill: $0) }
        }
    }

    // MARK: - Header

    /// The mark and the name, then the day (DS-13). Still: the reveal plays
    /// only on the Screen Time screen and in Settings ▸ About.
    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                GlanceTile(size: 30)
                Text("Stolen Glance")
                    .scaledFont(15, weight: .semibold)
                    .tracking(-0.2)
                    .foregroundStyle(ProsperColor.ink)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Stolen Glance")
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).month().day()).uppercased())
                    .labelCaps()
                Text("Today")
                    .scaledFont(30, weight: .semibold)
                    .foregroundStyle(ProsperColor.ink)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    // MARK: - Hero

    /// Live balance: the report extension classifies real Screen Time and renders
    /// the waste-first hero (`TodayHeroReportView`). The app never sees the raw
    /// numbers — it just hosts the extension inside the Aurora card. Today
    /// only: the ranges live on Insights (UX-32).
    private var heroCard: some View {
        AuroraHeroCard {
            UsageReportView(filter: UsageReportFilter.today(), context: .todayBalance)
                // Re-embed on any classification edit or a new day, so the
                // extension re-runs makeConfiguration instead of serving iOS's
                // cached (context, filter) result. See `classificationSignature`
                // and `ReportDayTracker` (QA-9).
                .id("\(classificationSignature)-\(dayKey)")
                // DeviceActivityReport renders in a separate process and does not
                // report its content height back to us; inside this ScrollView the
                // frame is the only thing reserving space (QA-7). It grows with
                // the user's text size, measured in ReportLayoutTests (UX-27).
                .frame(minHeight: ReportLayout.heroHeight(for: typeSize), alignment: .top)
        }
    }

    // MARK: - The two things to do (UX-32)

    /// At the top of Today, the two moves the app is for: say what an app is, and
    /// close off the distracting ones. Both one tap from Today. Lock now opens
    /// the one lock sheet with the block list already in it, then a hold.
    private var actions: some View {
        HStack(spacing: 10) {
            actionTile(
                hasAnyClassification ? "Label" : "Label apps",
                caption: hasAnyClassification ? "Where it went" : "Start here",
                symbol: "tag.fill",
                filled: !hasAnyClassification
            ) { showClassify = true }
            .accessibilityHint("Label each app and site Distracting, Productive or Rest.")

            if activeSession == nil {
                actionTile(
                    "Lock now",
                    caption: hasWasteList ? "Your block list" : "Choose what",
                    symbol: "lock.fill",
                    filled: hasAnyClassification
                ) { startPlan() }
                .accessibilityHint("Opens the lock sheet. Locking takes a hold and cannot be undone.")
            }
        }
    }

    private func actionTile(
        _ title: String, caption: String, symbol: String, filled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .scaledFont(17, weight: .semibold)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .scaledFont(16, weight: .semibold)
                    Text(caption)
                        .scaledFont(12)
                        .opacity(0.8)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(filled ? ProsperColor.onAccent : ProsperColor.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(filled ? ProsperColor.accent : ProsperColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(filled ? .clear : ProsperColor.line, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Active block

    private func activeBlockCard(_ session: BlockSession) -> some View {
        AuroraHeroCard {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = max(0, session.endTime.timeIntervalSince(context.date))
                let progress = session.duration > 0 ? remaining / session.duration : 0
                HStack(spacing: 16) {
                    CountdownRing(progress: progress, centerText: "", caption: nil, size: 56, lineWidth: 5,
                                  emphasize: remaining <= 60)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Locked").labelCaps()
                        Text(Self.remainingText(remaining))
                            .scaledFont(20, weight: .semibold)
                            .monospacedDigit()
                            .foregroundStyle(ProsperColor.ink)
                        Text("until \(session.endTime.formatted(date: .omitted, time: .shortened))")
                            .scaledFont(12)
                            .foregroundStyle(ProsperColor.ink2)
                    }
                    Spacer()
                }
            }
        }
    }

    // MARK: - Setup

    private var setupCard: some View {
        Button(action: onResumeSetup) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Finish setting up")
                        .scaledFont(15, weight: .semibold)
                        .foregroundStyle(ProsperColor.ink)
                    Text("Choose the apps and sites that eat your time, so Stolen Glance can watch for you.")
                        .scaledFont(12)
                        .foregroundStyle(ProsperColor.ink2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ProsperColor.accent)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ProsperColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(ProsperColor.line, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    private func startPlan() {
        if hasWasteList, let settings {
            pendingPrefill = QuickPreset.all.first?.prefill(from: settings)
        } else {
            showCreateBlock = true
        }
    }

    private static func remainingText(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 { return "\(hours)h \(minutes)m left" }
        return "\(minutes)m left"
    }
}
