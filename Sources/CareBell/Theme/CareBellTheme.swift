import AppKit
import CareBellCore
import SwiftUI

public enum CareBellTheme {
    public static let warmIvoryBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.086, green: 0.102, blue: 0.090, alpha: 1.0)
            : NSColor(red: 0.980, green: 0.969, blue: 0.941, alpha: 1.0)
    })

    public static let cardSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.125, green: 0.149, blue: 0.133, alpha: 1.0)
            : NSColor(red: 1.000, green: 0.996, blue: 0.984, alpha: 1.0)
    })

    public static let subtleSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.157, green: 0.184, blue: 0.165, alpha: 1.0)
            : NSColor(red: 0.945, green: 0.925, blue: 0.886, alpha: 1.0)
    })

    public static let sageAccent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.494, green: 0.678, blue: 0.537, alpha: 1.0)
            : NSColor(red: 0.345, green: 0.525, blue: 0.396, alpha: 1.0)
    })

    public static let sageSoft = sageAccent.opacity(0.14)

    public static let warmAmber = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.910, green: 0.706, blue: 0.369, alpha: 1.0)
            : NSColor(red: 0.769, green: 0.533, blue: 0.180, alpha: 1.0)
    })

    public static let cardBorder = Color.primary.opacity(0.08)

    public static func colorScheme(for mode: AppearanceMode) -> ColorScheme? {
        switch mode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
