import SwiftUI
import SwiftData
import UserNotifications

/// Settings ▸ Warnings (UX-32). What used to sit open on the Settings screen:
/// the switch, the threshold, the third warning and notifications. The list it
/// watches is the block list, built on the Lock tab, so it is not edited here.
/// Turning warnings or the phrase off takes a hold; turning them on is a tap.
struct WarningsSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var warningsEnabled = true
    @State private var thresholdMinutes: Double = 30
    @State private var requirePhrase = false
    @State private var notificationStatus: UNAuthorizationStatus?
    @State private var scheduleFailure: String?
    @State private var loaded = false
    /// True while a finger is on the slider: only where it lands is saved, so
    /// iOS's count for the day is not restarted on every step (QA-9).
    @State private var draggingThreshold = false

    private var settings: UserSettings { UserSettings.current(context: modelContext) }

    var body: some View {
        AuroraForm {
            Section {
                LoosenToggle(
                    title: "Warn me about distracting time",
                    onDetail: "After \(Int(thresholdMinutes)) min a day in your block list",
                    offTitle: "Hold to turn off warnings",
                    isOn: $warningsEnabled
                )
                if warningsEnabled, let scheduleFailure {
                    Label(scheduleFailure, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            } footer: {
                Text("Counts time in the apps on your block list. Change the list on the Lock tab.")
            }

            if warningsEnabled {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Warn after")
                            Spacer()
                            Text("\(Int(thresholdMinutes)) min")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $thresholdMinutes, in: 5...240, step: 5) { editing in
                            draggingThreshold = editing
                            if !editing { saveThreshold() }
                        }
                    }
                } footer: {
                    Text("Then again: \(WarningLevel.ladderText(base: Int(thresholdMinutes)))")
                }

                Section {
                    LoosenToggle(
                        title: "Type a phrase to dismiss",
                        onDetail: "\u{201C}\(InterventionView.phrase)\u{201D}",
                        offTitle: "Hold to stop asking",
                        isOn: $requirePhrase
                    )
                } header: {
                    Text("Third warning")
                } footer: {
                    Text("At three times your threshold the warning takes over the screen.")
                }

                notificationsSection
            }
        }
        .navigationTitle("Warnings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .task { await refreshNotificationStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshNotificationStatus() } }
        }
        .onChange(of: warningsEnabled) { _, value in
            guard loaded else { return }
            save { $0.warningsEnabled = value }
        }
        .onChange(of: requirePhrase) { _, value in
            guard loaded else { return }
            save { $0.level3PhraseRequired = value }
        }
        .onChange(of: thresholdMinutes) { _, _ in
            // Keyboard and VoiceOver have no drag to end.
            if loaded && !draggingThreshold { saveThreshold() }
        }
    }

    @ViewBuilder
    private var notificationsSection: some View {
        switch notificationStatus {
        case .denied:
            Section {
                Label("Notifications are off, so warnings can't reach you", systemImage: "bell.slash.fill")
                    .foregroundStyle(.orange)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        case .notDetermined:
            Section {
                Button("Turn on notifications") {
                    Task {
                        _ = await NotificationService.shared.requestPermission()
                        await refreshNotificationStatus()
                    }
                }
            } footer: {
                Text("Warnings arrive as notifications.")
            }
        default:
            EmptyView()
        }
    }

    private func load() {
        let s = settings
        warningsEnabled = s.warningsEnabled
        thresholdMinutes = Double(max(5, s.wasteWarningThresholdMinutes))
        requirePhrase = s.level3PhraseRequired
        scheduleFailure = WarningService.shared.lastFailure
        // A turn later, so the loads above are not saved back as edits.
        DispatchQueue.main.async { loaded = true }
    }

    private func saveThreshold() {
        save { $0.wasteWarningThresholdMinutes = Int(thresholdMinutes) }
    }

    /// One field at a time, then the warnings are rescheduled from what is
    /// stored, never from this screen's copies (QA-9).
    private func save(_ change: (UserSettings) -> Void) {
        let s = settings
        change(s)
        try? modelContext.save()
        s.syncClassificationSnapshot()
        WarningService.shared.refreshSchedule(
            enabled: s.warningsEnabled,
            selection: WasteSelectionCodec.decode(s.wasteAppSelectionData),
            typedDomains: s.wasteDomains,
            thresholdMinutes: s.wasteWarningThresholdMinutes
        ) {
            scheduleFailure = WarningService.shared.lastFailure
        }
    }

    private func refreshNotificationStatus() async {
        notificationStatus = await NotificationService.shared.authorizationStatus()
    }
}
