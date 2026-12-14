import UIKit

/// A rounded horizontal bar that shows how much of a budget is used (design system owner: Kristina).
///
/// Colour is never the only signal: screens always put the status in text next to it as well
/// (HIG, "Differentiate without color"). The bar gets thicker with Dynamic Type.
final class BudgetProgressView: UIView {
    enum Tone: Equatable {
        /// Within budget.
        case normal
        /// Close to the limit.
        case warning
        /// Limit reached or overspent.
        case critical

        var color: UIColor {
            switch self {
            case .normal: return Palette.positive
            case .warning: return Palette.warning
            case .critical: return Palette.negative
            }
        }
    }

    /// Always between 0 and 1. An overspent budget is shown as a full bar.
    private(set) var progress: Double = 0
    private(set) var tone: Tone = .normal

    private let fillView = UIView()
    private let baseHeight: CGFloat
    private lazy var heightConstraint = heightAnchor.constraint(equalToConstant: baseHeight)

    init(height: CGFloat = 8) {
        baseHeight = height
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = Palette.track
        clipsToBounds = true
        layer.cornerCurve = .continuous
        addSubview(fillView)
        heightConstraint.isActive = true

        isAccessibilityElement = true
        accessibilityLabel = "Budget used"
        accessibilityTraits = .updatesFrequently

        updateHeight()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: BudgetProgressView, _) in
            view.updateHeight()
        }
        setProgress(0, tone: .normal)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// `value` is clamped to 0...1. VoiceOver reads the percentage unless `accessibilityValue` is set afterwards.
    func setProgress(_ value: Double, tone: Tone, animated: Bool = false) {
        progress = value.isFinite ? min(max(value, 0), 1) : 0
        self.tone = tone
        fillView.backgroundColor = tone.color
        accessibilityValue = progress.formatted(.percent.precision(.fractionLength(0)))

        if animated && window != nil && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.3) { self.layoutFill() }
        } else {
            setNeedsLayout()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutFill()
    }

    private func layoutFill() {
        layer.cornerRadius = bounds.height / 2
        fillView.layer.cornerRadius = bounds.height / 2
        let width = bounds.width * progress
        // Right-to-left languages fill from the right.
        let x = effectiveUserInterfaceLayoutDirection == .rightToLeft ? bounds.width - width : 0
        fillView.frame = CGRect(x: x, y: 0, width: width, height: bounds.height)
    }

    private func updateHeight() {
        heightConstraint.constant = min(Typography.scaled(baseHeight), baseHeight * 2)
    }
}
