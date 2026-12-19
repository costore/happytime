import UIKit

// The shield runs in a separate process and can inherit a different appearance.
// Keep its foregrounds and backgrounds paired in both light and dark mode.
enum BrandColors {
    static let ink = UIColor(red: 0.095, green: 0.18, blue: 0.305, alpha: 1)
    static let sun = UIColor(red: 1, green: 0.845, blue: 0.284, alpha: 1)
    static let lockMessage = UIColor(red: 0.25, green: 0.34, blue: 0.47, alpha: 1)
    static let shieldBackground = UIColor(red: 0.965, green: 0.985, blue: 1, alpha: 1)
}
