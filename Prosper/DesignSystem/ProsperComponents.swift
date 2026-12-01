import SwiftUI

/// The Prosper surface: 20pt continuous-radius card on the `card` colour.
struct ProsperCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ProsperColor.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// The title of a tab, drawn by the app so Today and Insights open the same
/// way: a line of caps saying which days, then the name (UX-35).
struct PageTitle: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(eyebrow)
                .labelCaps()
                .contentTransition(.opacity)
            Text(title)
                .scaledFont(30, weight: .semibold)
                .foregroundStyle(ProsperColor.ink)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The one big number that owns a screen. Value is SF Rounded tabular; an
/// optional unit sits in ink2, and an optional delta reads sage (good) or ember.
struct HeroNumber: View {
    let value: String
    var unit: String? = nil
    var delta: String? = nil
    var deltaIsGood: Bool = true
    var size: CGFloat = 48

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(ProsperFont.hero(size))
                    .monospacedDigit()
                    .foregroundStyle(ProsperColor.ink)
                    // Numbers roll over when the value refreshes — "this is live".
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: value)
                if let unit {
                    Text(unit)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ProsperColor.ink2)
                }
            }
            if let delta {
                Text(delta)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(deltaIsGood ? ProsperColor.sage : ProsperColor.ember)
            }
        }
    }
}

/// A sentence the user actually reads — serif, with an optional footnote metric.
struct InsightSentence: View {
    let text: String
    var footnote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(ProsperFont.insight)
                .foregroundStyle(ProsperColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let footnote {
                Text(footnote)
                    .font(.footnote)
                    .foregroundStyle(ProsperColor.ink3)
            }
        }
    }
}

/// Icon + label capsule on the `card2` surface. Replaces the old ChipShape.
struct Chip<Content: View>: View {
    /// The roomier chip used where the icon is the point: the lists of apps
    /// and sites a lock covers (UX-28).
    var large = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .font(large ? .subheadline.weight(.medium) : .caption.weight(.medium))
            .foregroundStyle(large ? ProsperColor.ink : ProsperColor.ink2)
            .lineLimit(1)
            .imageScale(large ? .medium : .small)
            .padding(.horizontal, large ? 12 : 10)
            .padding(.vertical, large ? 8 : 6)
            .background(ProsperColor.card2)
            .clipShape(Capsule())
    }
}

/// Two-segment bar: waste (ember) then everything else (slate), 2pt gap.
struct StackedBar: View {
    /// Waste portion (any unit; only the ratio matters).
    let waste: Double
    /// The rest.
    let other: Double
    var height: CGFloat = 10

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    var body: some View {
        GeometryReader { geo in
            let total = max(waste + other, 0.0001)
            let wasteWidth = geo.size.width * (waste / total)
            HStack(spacing: 2) {
                Capsule()
                    .fill(ProsperColor.ember)
                    .frame(width: max(waste > 0 ? 4 : 0, wasteWidth))
                Capsule()
                    .fill(ProsperColor.slate)
            }
            // Draw in from the leading edge on first appear.
            .scaleEffect(x: drawn ? 1 : 0, anchor: .leading)
        }
        .frame(height: height)
        .onAppear {
            if reduceMotion {
                drawn = true
            } else {
                withAnimation(.easeOut(duration: 0.4)) { drawn = true }
            }
        }
    }
}

/// Text tabs with an underline under the selected one. Used by Insights (DS-3).
struct SectionIndex: View {
    let sections: [String]
    @Binding var selection: Int
    /// Slides the underline between sections instead of hard-cutting, so moving
    /// between Overview / When / What / Patterns feels quick (PERF-1).
    @Namespace private var underline

    var body: some View {
        HStack(spacing: 20) {
            ForEach(Array(sections.enumerated()), id: \.offset) { index, title in
                let selected = index == selection
                Button {
                    withAnimation(.snappy(duration: 0.26)) { selection = index }
                } label: {
                    VStack(spacing: 6) {
                        Text(title)
                            .font(.subheadline.weight(selected ? .semibold : .regular))
                            .foregroundStyle(selected ? ProsperColor.ink : ProsperColor.ink3)
                            // Three names on one line: shrink before
                            // breaking a word across two (UX-27).
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        ZStack {
                            Rectangle().fill(.clear).frame(height: 2)
                            if selected {
                                Rectangle()
                                    .fill(ProsperColor.slate)
                                    .frame(height: 2)
                                    .matchedGeometryEffect(id: "sectionUnderline", in: underline)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}
