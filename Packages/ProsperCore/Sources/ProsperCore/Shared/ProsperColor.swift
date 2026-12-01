import SwiftUI

/// Prosper's colour system — the approved **Aurora** palette (2026-09-17).
/// Defined in code (not an asset catalog) so the same tokens compile into the
/// app and the report extension without a shared catalog. Each token resolves
/// light/dark at runtime.
///
/// The four time classes are strict and shared everywhere:
/// `productive` (mint), `distracting` (coral), `rest` (cyan), `unclassified`
/// (muted). `accent` (violet) is the brand accent and NEVER means productivity.
///
/// Every text colour meets WCAG AA (4.5:1) on `background`, `surface` and
/// `surface2` in both appearances (UX-27); check before changing a value.
///
/// One meaning per colour (UX-35):
/// - On anything that shows time (the ring, a ledger card, a row's bar, a
///   badge) a label colour means that label and nothing else.
/// - `accent` is the brand and what you can tap or have selected. On a chart
///   it marks time that is not split by label (a day's total, a share).
/// - Away from the numbers, `ember` is a caution (a warning, an error, a
///   control that loosens) and `sage` is a protection that is on or a job
///   done. Use those two names there, and the label names on usage.
/// - `ink` commits (`HoldToLock`); `ink2` and `ink3` are quiet text.
/// - Tints behind a control or a chosen cell come from `accentWash`,
///   `accentWashStrong` and `wash(_:)`, not a new opacity each time.
public enum ProsperColor {
    // MARK: Aurora surfaces & text
    public static let background = dynamic(dark: 0x090D18, light: 0xF3F2FC)
    public static let surface    = dynamic(dark: 0x141B2B, light: 0xFFFFFF)
    /// A slightly elevated fill for chips / inner tiles.
    public static let surface2   = dynamic(dark: 0x1C2740, light: 0xECEAF9)
    public static let ink        = dynamic(dark: 0xF0F3FF, light: 0x1C2440)
    public static let ink2       = dynamic(dark: 0xA8B3CD, light: 0x4B5570)
    public static let line       = dynamic(dark: 0x28334B, light: 0xE0E4F0)

    // MARK: Brand + on-accent
    public static let accent     = dynamic(dark: 0xA58AFF, light: 0x6144DE)
    public static let onAccent   = dynamic(dark: 0x111524, light: 0xFFFFFF)
    /// The tint behind a quiet control, an icon tile or a chosen row.
    public static let accentWash = accent.opacity(0.14)
    /// A filled cell that is not the current one (a won night, a done day).
    public static let accentWashStrong = accent.opacity(0.22)
    /// A bar that is part of a set but not the one in focus.
    public static let accentMuted = accent.opacity(0.45)

    /// The tint behind a badge or chip in a label's colour.
    public static func wash(_ color: Color) -> Color { color.opacity(0.14) }

    // MARK: The four time classes
    public static let productive    = dynamic(dark: 0x58E4B3, light: 0x08765C)
    public static let distracting   = dynamic(dark: 0xFF8974, light: 0xB74236)
    public static let rest          = dynamic(dark: 0x64CBE6, light: 0x187290)
    public static let unclassified  = dynamic(dark: 0x8291AC, light: 0x5F697B)

    // MARK: Back-compat aliases (DS-1 names, now Aurora)
    /// The old DS-1 tokens are kept as aliases so existing consumers pick up
    /// Aurora without edits. New code should use the semantic names above.
    public static let ground = background
    public static let card   = surface
    public static let card2  = surface2
    public static let ink3   = unclassified
    public static let slate  = accent
    /// A caution: a warning, an error, anything that loosens.
    public static let ember  = distracting
    /// A protection that is on, or a job done.
    public static let sage   = productive

    private static func dynamic(dark: UInt, light: UInt) -> Color {
        #if canImport(UIKit)
        Color(UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
        })
        #else
        Color(NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua, .vibrantDark, .vibrantLight]).map { $0 == .darkAqua || $0 == .vibrantDark } ?? false
            return NSColor(rgb: isDark ? dark : light)
        })
        #endif
    }
}

#if canImport(UIKit)
import UIKit

private extension UIColor {
    convenience init(rgb: UInt) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
#else
import AppKit

private extension NSColor {
    convenience init(rgb: UInt) {
        self.init(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif
