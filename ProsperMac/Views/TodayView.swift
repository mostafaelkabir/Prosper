import SwiftUI

struct TodayView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.snapshotMode) private var snapshotMode
    var openLock: () -> Void
    var openSettings: () -> Void

    var body: some View {
        ScreenScroll {
            if !model.settings.onboarded {
                // The launch reveal, once, the first time the app is opened.
                GlanceReveal(markSize: 112, autoplay: !snapshotMode)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
            }
            if model.needsSetupCard {
                SetupCard(openSettings: openSettings)
            }

            AuroraHeroCard {
              VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Today").labelCaps()
                        HeroNumber(value: model.today.distractingSeconds.usageFormatted, unit: "distracting")
                        Text(goalLine).font(.system(size: 13)).foregroundStyle(ProsperColor.ink2)
                    }
                    Spacer()
                    TimeRing(balance: model.today.balance, size: 110, thickness: 9)
                }
                CategoryBreakdown(balance: model.today.balance).padding(.top, 14)
              }
            }

            if let end = model.lockEndsAt {
                ActiveLockBanner(endsAt: end, openLock: openLock)
            } else {
                LockNowCard(topDistraction: topDistraction, openLock: openLock)
            }

            ForEach(model.devices) { device in
                RemoteDeviceCard(device: device, now: model.now)
            }

            ProsperCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Where it went").labelCaps()
                    if model.today.rows.isEmpty {
                        Text(model.agentRunning ? "Nothing measured yet today. Time appears here as you use the Mac." : "Stolen Glance isn't measuring yet. Finish setup to start.")
                            .font(.system(size: 13)).foregroundStyle(ProsperColor.ink2).padding(.vertical, 8)
                    }
                    let top = Array(model.today.rows.prefix(12))
                    ForEach(Array(top.enumerated()), id: \.element.id) { index, row in
                        UsageRowView(row: row, maxSeconds: top.first?.seconds ?? 1, order: index) { model.setClass($0, for: row) }
                    }
                    Text("Exact, measured on this Mac. Idle and locked time is never counted. Click a label to file a row.")
                        .font(.system(size: 11)).foregroundStyle(ProsperColor.unclassified).padding(.top, 6)
                }
            }
        }
        .navigationTitle("Today")
    }

    private var goalLine: String {
        let goal = Double(model.settings.dailyDistractingGoalMinutes * 60)
        let left = goal - model.today.distractingSeconds
        return left >= 0 ? "\(left.usageFormatted) left of your \(goal.usageFormatted) goal" : "\((-left).usageFormatted) over your \(goal.usageFormatted) goal"
    }

    /// The biggest distracting item today, named on the Lock now card.
    private var topDistraction: UsageRow? {
        model.today.rows.first { $0.timeClass == .distracting && $0.seconds >= 15 * 60 }
    }
}

/// Today's one way to close off distractions (UX-32): what the regular lock
/// covers, and a button to it. The hold itself stays on the Lock screen, where
/// the seal plays.
struct LockNowCard: View {
    @EnvironmentObject var model: AppModel
    var topDistraction: UsageRow?
    var openLock: () -> Void

    var body: some View {
        let lock = model.settings.effectiveRegularLock
        HStack(spacing: 14) {
            Image(systemName: "lock.open")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(ProsperColor.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(topDistraction.map { "\($0.name) has had \($0.seconds.usageFormatted) today" } ?? "Nothing is locked")
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(ProsperColor.ink)
                Text(lock.isEmpty ? "Choose what your regular lock covers, then hold to lock." : RegularLockCard.summary(lock))
                    .font(.system(size: 12)).foregroundStyle(ProsperColor.ink2).lineLimit(2)
            }
            Spacer()
            Button(action: openLock) {
                Label("Lock now", systemImage: "lock.fill").font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 6).padding(.vertical, 2)
            }
            .buttonStyle(.borderedProminent).tint(ProsperColor.accent)
            .keyboardShortcut("l", modifiers: [.command, .shift])
            .help("Opens Lock with your regular lock ready to hold (⇧⌘L)")
        }
        .padding(16)
        .background(ProsperColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(ProsperColor.line, lineWidth: 1))
    }
}

struct ActiveLockBanner: View {
    let endsAt: Date
    var openLock: () -> Void

    var body: some View {
        Button(action: openLock) {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill").font(.system(size: 20)).foregroundStyle(ProsperColor.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Locked").font(.system(size: 15, weight: .semibold)).foregroundStyle(ProsperColor.ink)
                    Text("Until \(endsAt.formatted(date: .omitted, time: .shortened)). No cancel button, by design.")
                        .font(.system(size: 12)).foregroundStyle(ProsperColor.ink2)
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(DurationText.countdown(endsAt.timeIntervalSince(context.date)))
                        .font(.system(size: 26, weight: .semibold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(ProsperColor.ink)
                }
            }
            .padding(16)
            .background(ProsperColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(ProsperColor.accent.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct SetupCard: View {
    @EnvironmentObject var model: AppModel
    var openSettings: () -> Void

    private var title: String {
        if !model.settings.onboarded { return "Welcome to Stolen Glance for Mac" }
        if !SystemSetup.bundleHasFilter && model.agentRunning { return "Running without the network filter" }
        return "Protection is not fully on"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "exclamationmark.shield.fill").foregroundStyle(ProsperColor.distracting)
                Text(title)
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(ProsperColor.ink)
            }
            if !SystemSetup.bundleHasFilter && model.agentRunning {
                Text(SystemSetup.noFilterMessage)
                    .font(.system(size: 13)).foregroundStyle(ProsperColor.ink2).fixedSize(horizontal: false, vertical: true)
                Button("See what's on", action: openSettings).buttonStyle(.bordered)
            } else {
            Text("Stolen Glance needs three things from macOS: its network filter (blocks sites in every browser), a DNS proxy (SafeSearch and the adult guard), and a background helper (measures time and closes locked apps). macOS asks you to approve each once.")
                .font(.system(size: 13)).foregroundStyle(ProsperColor.ink2).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Set up now") {
                    model.setup.installEverything()
                    model.finishOnboarding()
                    openSettings()
                }
                .buttonStyle(.borderedProminent).tint(ProsperColor.accent)
                Button("See what's missing", action: openSettings).buttonStyle(.bordered)
            }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ProsperColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(ProsperColor.distracting.opacity(0.5), lineWidth: 1))
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
