import SwiftUI

/// A switch that is easy to turn on and hard to turn off (UX-32).
///
/// Off, it is an ordinary toggle: one tap turns the good habit on. On, the
/// switch is gone and the only way back is an ember hold, the friction a
/// loosening deserves (Opal "hold to leave",
/// 60fps.design/shots/opal-hold-to-leave-button-interaction).
struct LoosenToggle: View {
    let title: String
    /// Said under the title while it is on, e.g. "Warns after 30 min".
    var onDetail: String?
    /// The hold's label, e.g. "Hold to turn off warnings".
    let offTitle: String
    @Binding var isOn: Bool

    var body: some View {
        if isOn {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(ProsperColor.sage)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .foregroundStyle(ProsperColor.ink)
                        if let onDetail {
                            Text(onDetail)
                                .scaledFont(13)
                                .foregroundStyle(ProsperColor.ink2)
                        }
                    }
                    Spacer(minLength: 0)
                    Text("On")
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                HoldToLock(
                    title: offTitle,
                    doneTitle: "Off",
                    symbol: "lock.open",
                    duration: 3.0,
                    tint: ProsperColor.ember,
                    prominent: false,
                    accessibilityHint: "Turns this off. It is meant to take effort."
                ) {
                    isOn = false
                }
            }
            .padding(.vertical, 4)
        } else {
            Toggle(title, isOn: $isOn)
        }
    }
}
