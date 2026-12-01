import SwiftUI
import SwiftData

struct SettingsView: View {
    /// Reopens the post-authorization setup flow ("Set up again").
    var onOpenSetup: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Query private var settingsQuery: [UserSettings]

    @State private var showDeleteConfirmation = false
    @State private var deleteResult: DeleteResult?
    /// Whether the Adult Content Guard is on. Read, never cached: it can only
    /// ever go from off to on (E9).
    @State private var guardOn = false
    /// The install window's rule, re-read on appearance (E9.6).
    @State private var installWindow: InstallWindowRule?

    @Environment(\.openURL) private var openURL

    /// What the wipe actually did, so the confirmation is specific rather than
    /// a generic "done".
    private struct DeleteResult: Identifiable {
        let keptActiveBlock: Bool
        var id: Bool { keptActiveBlock }
    }

    @ObservedObject private var connected = ConnectedDevices.shared
    @ObservedObject private var checkIn = NightlyCheckInCenter.shared

    private var settings: UserSettings {
        UserSettings.current(context: modelContext)
    }

    /// Four groups, each a row that opens its own page (UX-32). The block list
    /// is built on the Lock tab and labels are given from Today and Insights,
    /// so neither has a second editor here.
    var body: some View {
        NavigationStack {
            AuroraForm {
                protectionSection
                habitsSection
                connectedSection
                aboutSection
                dataSection
            }
            .navigationTitle("Settings")
            .onAppear(perform: load)
            .confirmationDialog(
                "Delete everything Stolen Glance has stored?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete my data", role: .destructive, action: deleteData)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your usage history, warnings, block history, lists and settings are erased from this iPhone. This cannot be undone. A block that is still running keeps running — deleting data is not a way to end one.")
            }
            .alert(item: $deleteResult) { result in
                Alert(
                    title: Text("Data deleted"),
                    message: Text(result.keptActiveBlock
                        ? "Everything stored on this iPhone is gone. Your running block is untouched and still ends at its own time."
                        : "Everything Stolen Glance had stored on this iPhone is gone."),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }

    // MARK: - Sections

    /// E9, E9.6. The doors closed for good, first: each row says which side
    /// of it the user is on.
    private var protectionSection: some View {
        Section {
            NavigationLink {
                AdultContentGuardView()
            } label: {
                row("Adult Content Guard", symbol: guardOn ? "checkmark.shield.fill" : "shield",
                    value: guardOn ? "On" : "Off")
            }
            NavigationLink {
                InstallWindowView()
            } label: {
                row("Install window", symbol: installWindow != nil ? "lock.app.dashed" : "arrow.down.app",
                    value: installWindow.map(InstallWindowView.describe) ?? "Off")
            }
        } header: {
            Text("Protection")
        } footer: {
            Text("Both are easy to switch on and slow to loosen, on purpose.")
        }
    }

    /// E10.1 and the warning ladder.
    private var habitsSection: some View {
        Section {
            NavigationLink {
                NightlyCheckInSettingsView()
            } label: {
                row("Nightly check-in", symbol: "moon.stars",
                    value: checkIn.isEnabled ? checkIn.reminderTimeText : "Off")
            }
            NavigationLink {
                WarningsSettingsView()
            } label: {
                row("Warnings", symbol: "bell.badge",
                    value: settingsQuery.first?.warningsEnabled == false
                        ? "Off"
                        : "\(settingsQuery.first?.wasteWarningThresholdMinutes ?? 30) min")
            }
        } header: {
            Text("Habits")
        }
    }

    /// M7.5: the Mac, through the iCloud account. Nothing to sign in to.
    private var connectedSection: some View {
        Section {
            NavigationLink {
                ConnectedDevicesScreen()
            } label: {
                row("Connected devices", symbol: "laptopcomputer.and.iphone",
                    value: connected.devices.isEmpty ? "Not yet" : "\(connected.devices.count + 1) devices")
            }
            Button {
                onOpenSetup()
            } label: {
                Label("Set up again", systemImage: "sparkles")
            }
        }
    }

    private func row(_ title: String, symbol: String, value: String) -> some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
    }

    /// REL-8: how a block ends is said where a user will meet it.
    private var aboutSection: some View {
        Section {
            // The mark, tap to watch the reveal again (DS-11).
            GlanceReveal(markSize: 76, replayable: true, autoplay: false)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            Button {
                openURL(AppInfo.supportURL)
            } label: {
                Label("Support and feedback", systemImage: "questionmark.circle")
            }
            Button {
                openURL(AppInfo.privacyPolicyURL)
            } label: {
                Label("Privacy policy", systemImage: "hand.raised")
            }
            LabeledContent("Version", value: AppInfo.versionString)
                .foregroundStyle(.secondary)
        } header: {
            Text("About")
        } footer: {
            Text("\(LockExitCopy.full)\n\nStolen Glance has no account and no server of its own. Your per-app usage never leaves this iPhone. A summary of your locks and warnings is kept in your own iCloud for your other devices.\n\nApp and site logos belong to their owners. They are shown only so you can tell what you are locking or labelling.")
        }
    }

    private var dataSection: some View {
        Section {
            Button(role: .destructive) {
                showDeleteConfirmation = true
            } label: {
                Label("Delete my data", systemImage: "trash")
            }
        } footer: {
            Text("Erases everything stored on this iPhone. A running block still ends at its own time.")
        }
    }

    private func deleteData() {
        let outcome = DataReset.deleteEverything(context: modelContext)
        // Re-read the freshly created defaults so the form is not showing
        // values that no longer exist.
        load()
        deleteResult = DeleteResult(keptActiveBlock: outcome.keptActiveBlock)
    }

    private func load() {
        guardOn = AdultContentGuard.shared.isEnabled
        installWindow = InstallWindowService.shared.rule
    }
}
