import UIKit

final class BarChartView: UIView {
    struct Group: Equatable {
        let label: String
        let income: CGFloat
        let expenses: CGFloat
        let isSelected: Bool
        let accessibilityLabel: String
    }

    private let gridLayer = CAShapeLayer()
    private let scaleLabel = MonoLabel(size: 10)
    private let zeroLabel = MonoLabel(size: 10)
    private var incomeLayers: [CAShapeLayer] = []
    private var expenseLayers: [CAShapeLayer] = []
    private var monthLabels: [MonoLabel] = []
    private var monthPills: [UIView] = []
    private(set) var groups: [Group] = []
    private var needsGrowAnimation = false
    private let gridLines = 4

    override init(frame: CGRect) {
        super.init(frame: frame)
        gridLayer.fillColor = nil
        gridLayer.lineWidth = 1
        layer.addSublayer(gridLayer)
        zeroLabel.monoText = "0"
        [scaleLabel, zeroLabel].forEach(addSubview)

        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitPreferredContentSizeCategory.self]) { (view: BarChartView, _: UITraitCollection) in
            view.setNeedsLayout()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var plotRect: CGRect {
        let top = scaleLabel.intrinsicContentSize.height + 6
        let bottom = (monthLabels.first?.intrinsicContentSize.height ?? 14) + 14
        return CGRect(x: 0, y: top, width: bounds.width, height: max(bounds.height - top - bottom, 0))
    }

    func setGroups(_ groups: [Group], scaleText: String, animated: Bool) {
        self.groups = groups
        scaleLabel.monoText = scaleText
        (incomeLayers + expenseLayers).forEach { $0.removeFromSuperlayer() }
        (monthLabels as [UIView] + monthPills).forEach { $0.removeFromSuperview() }

        incomeLayers = groups.map { _ in makeBarLayer() }
        expenseLayers = groups.map { _ in makeBarLayer() }
        monthPills = groups.map { group in
            let pill = UIView()
            pill.backgroundColor = AnalyticsTheme.accent
            pill.isHidden = !group.isSelected
            addSubview(pill)
            return pill
        }
        monthLabels = groups.map { group in
            let label = MonoLabel(size: 10, weight: group.isSelected ? .bold : .medium)
            label.monoColor = group.isSelected ? AnalyticsTheme.onAccent : AnalyticsTheme.secondaryText
            label.monoText = group.label
            label.textAlignment = .center
            label.numberOfLines = 1
            addSubview(label)
            return label
        }

        needsGrowAnimation = animated && !UIAccessibility.isReduceMotionEnabled
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let plot = plotRect
        let pixel = 1 / max(traitCollection.displayScale, 1)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let gridPath = UIBezierPath()
        for index in 0..<gridLines {
            let y = plot.minY + plot.height * CGFloat(index) / CGFloat(gridLines - 1)
            let alignedY = (y / pixel).rounded() * pixel + pixel / 2
            gridPath.move(to: CGPoint(x: plot.minX, y: alignedY))
            gridPath.addLine(to: CGPoint(x: plot.maxX, y: alignedY))
        }
        gridLayer.frame = bounds
        gridLayer.lineWidth = pixel
        gridLayer.path = gridPath.cgPath
        gridLayer.strokeColor = AnalyticsTheme.grid.resolvedColor(with: traitCollection).cgColor

        let scaleSize = scaleLabel.intrinsicContentSize
        scaleLabel.frame = CGRect(x: plot.minX, y: 0, width: scaleSize.width, height: scaleSize.height)
        let zeroSize = zeroLabel.intrinsicContentSize
        zeroLabel.frame = CGRect(x: plot.maxX - zeroSize.width, y: plot.maxY - zeroSize.height - 4, width: zeroSize.width, height: zeroSize.height)
        zeroLabel.isHidden = groups.isEmpty

        var elements: [UIAccessibilityElement] = []
        let count = max(groups.count, 1)
        let columnWidth = plot.width / CGFloat(count)
        let barWidth = min(max(columnWidth * 0.22, 4), 18)
        let barGap = min(4, columnWidth * 0.05)
        let incomeColor = AnalyticsTheme.accent.resolvedColor(with: traitCollection).cgColor
        let expensesColor = AnalyticsTheme.expenses.resolvedColor(with: traitCollection).cgColor

        for (index, group) in groups.enumerated() {
            let column = CGRect(x: plot.minX + columnWidth * CGFloat(index), y: plot.minY, width: columnWidth, height: plot.height)
            let incomeX = column.midX - barGap / 2 - barWidth
            let expensesX = column.midX + barGap / 2
            incomeLayers[index].fillColor = incomeColor
            expenseLayers[index].fillColor = expensesColor
            layoutBar(incomeLayers[index], x: incomeX, width: barWidth, fraction: group.income, in: plot)
            layoutBar(expenseLayers[index], x: expensesX, width: barWidth, fraction: group.expenses, in: plot)

            let label = monthLabels[index]
            let labelSize = label.intrinsicContentSize
            let labelFrame = CGRect(
                x: column.midX - labelSize.width / 2,
                y: plot.maxY + 8,
                width: labelSize.width,
                height: labelSize.height
            )
            label.frame = labelFrame
            let pillFrame = labelFrame.insetBy(dx: -6, dy: -3)
            monthPills[index].frame = pillFrame
            monthPills[index].layer.cornerRadius = pillFrame.height / 2

            let element = UIAccessibilityElement(accessibilityContainer: self)
            element.accessibilityLabel = group.accessibilityLabel
            element.accessibilityTraits = group.isSelected ? [.staticText, .selected] : .staticText
            element.accessibilityFrameInContainerSpace = CGRect(
                x: column.minX,
                y: 0,
                width: column.width,
                height: labelFrame.maxY
            )
            elements.append(element)
        }
        accessibilityElements = elements
        CATransaction.commit()

        if needsGrowAnimation, plot.height > 0 {
            needsGrowAnimation = false
            addGrowAnimations()
        }
    }

    func barHeight(for fraction: CGFloat, plotHeight: CGFloat) -> CGFloat {
        guard fraction > 0, plotHeight > 0 else { return 0 }
        return max(min(fraction, 1) * plotHeight, 2)
    }

    private func layoutBar(_ shape: CAShapeLayer, x: CGFloat, width: CGFloat, fraction: CGFloat, in plot: CGRect) {
        let height = barHeight(for: fraction, plotHeight: plot.height)
        shape.anchorPoint = CGPoint(x: 0.5, y: 1)
        shape.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        shape.position = CGPoint(x: x + width / 2, y: plot.maxY)
        let radius = min(4, width / 2, height / 2)
        shape.path = UIBezierPath(
            roundedRect: shape.bounds,
            byRoundingCorners: [.topLeft, .topRight],
            cornerRadii: CGSize(width: radius, height: radius)
        ).cgPath
    }

    private func addGrowAnimations() {
        let start = CACurrentMediaTime()
        for (index, pair) in zip(incomeLayers, expenseLayers).enumerated() {
            for shape in [pair.0, pair.1] {
                let grow = CABasicAnimation(keyPath: "transform.scale.y")
                grow.fromValue = 0
                grow.toValue = 1
                grow.duration = 0.45
                grow.beginTime = start + Double(index) * 0.05
                grow.fillMode = .backwards
                grow.timingFunction = CAMediaTimingFunction(name: .easeOut)
                shape.add(grow, forKey: "grow")
            }
        }
    }

    private func makeBarLayer() -> CAShapeLayer {
        let shape = CAShapeLayer()
        layer.addSublayer(shape)
        return shape
    }
}
