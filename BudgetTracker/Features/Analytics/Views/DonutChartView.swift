import UIKit

final class DonutChartView: UIView {
    struct Segment: Equatable {
        let fraction: CGFloat
        let color: UIColor
    }

    let valueLabel = UILabel()
    let captionLabel = AnalyticsTheme.label(.footnote, color: AnalyticsTheme.secondaryText)

    var lineWidth: CGFloat = 22 {
        didSet { setNeedsLayout() }
    }

    private let trackLayer = CAShapeLayer()
    private let segmentsLayer = CALayer()
    private let revealMask = CAShapeLayer()
    private(set) var segmentLayers: [CAShapeLayer] = []
    private(set) var segments: [Segment] = []
    private let gap: CGFloat = 0.006

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .image

        trackLayer.fillColor = nil
        trackLayer.lineCap = .butt
        layer.addSublayer(trackLayer)

        revealMask.fillColor = nil
        revealMask.strokeColor = UIColor.black.cgColor
        revealMask.strokeEnd = 1
        segmentsLayer.mask = revealMask
        layer.addSublayer(segmentsLayer)

        valueLabel.font = AnalyticsTheme.moneyFont(.title2, size: 22)
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.textColor = AnalyticsTheme.primaryText
        valueLabel.textAlignment = .center
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.5
        captionLabel.textAlignment = .center

        let center = UIStackView(arrangedSubviews: [captionLabel, valueLabel])
        center.axis = .vertical
        center.alignment = .center
        center.spacing = 2
        center.translatesAutoresizingMaskIntoConstraints = false
        addSubview(center)
        NSLayoutConstraint.activate([
            center.centerXAnchor.constraint(equalTo: centerXAnchor),
            center.centerYAnchor.constraint(equalTo: centerYAnchor),
            center.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.62)
        ])

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: DonutChartView, _: UITraitCollection) in
            view.setNeedsLayout()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSegments(_ segments: [Segment], animated: Bool) {
        self.segments = segments
        segmentLayers.forEach { $0.removeFromSuperlayer() }
        segmentLayers = segments.map { _ in
            let shape = CAShapeLayer()
            shape.fillColor = nil
            shape.lineCap = .butt
            segmentsLayer.addSublayer(shape)
            return shape
        }
        updateStrokeRanges()
        setNeedsLayout()

        revealMask.removeAllAnimations()
        guard animated, !UIAccessibility.isReduceMotionEnabled, !segments.isEmpty else { return }
        let reveal = CABasicAnimation(keyPath: "strokeEnd")
        reveal.fromValue = 0
        reveal.toValue = 1
        reveal.duration = 0.7
        reveal.timingFunction = CAMediaTimingFunction(name: .easeOut)
        revealMask.add(reveal, forKey: "reveal")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let side = min(bounds.width, bounds.height)
        let radius = max((side - lineWidth) / 2, 0)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let path = UIBezierPath(
            arcCenter: center,
            radius: radius,
            startAngle: -.pi / 2,
            endAngle: .pi * 1.5,
            clockwise: true
        ).cgPath

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        segmentsLayer.frame = bounds
        for shape in [trackLayer, revealMask] + segmentLayers {
            shape.frame = bounds
            shape.path = path
            shape.lineWidth = lineWidth
        }
        trackLayer.strokeColor = AnalyticsTheme.track.resolvedColor(with: traitCollection).cgColor
        for (shape, segment) in zip(segmentLayers, segments) {
            shape.strokeColor = segment.color.resolvedColor(with: traitCollection).cgColor
        }
        CATransaction.commit()
    }

    private func updateStrokeRanges() {
        let total = segments.reduce(0) { $0 + max($1.fraction, 0) }
        guard total > 0 else { return }
        let halfGap = segments.count > 1 ? gap / 2 : 0
        var start: CGFloat = 0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (shape, segment) in zip(segmentLayers, segments) {
            let end = start + max(segment.fraction, 0) / total
            shape.strokeStart = min(start + halfGap, end)
            shape.strokeEnd = max(end - halfGap, shape.strokeStart)
            start = end
        }
        CATransaction.commit()
    }
}
