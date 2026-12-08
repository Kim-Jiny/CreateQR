//
//  GradientSettingsViewController.swift
//  CreateQR
//
//  QR 그라데이션 세부 설정 시트: 시작 색, 끝 색, 방향.
//

import UIKit
import SnapKit

extension QRGradientDirection {
    var title: String {
        switch self {
        case .leftToRight: return NSLocalizedString("Left to Right", comment: "")
        case .topToBottom: return NSLocalizedString("Top to Bottom", comment: "")
        case .diagonalDown: return NSLocalizedString("Diagonal Down", comment: "")
        case .diagonalUp: return NSLocalizedString("Diagonal Up", comment: "")
        case .radial: return NSLocalizedString("Radial", comment: "")
        }
    }

    var symbol: String {
        switch self {
        case .leftToRight: return "arrow.right"
        case .topToBottom: return "arrow.down"
        case .diagonalDown: return "arrow.down.right"
        case .diagonalUp: return "arrow.up.right"
        case .radial: return "circle.circle"
        }
    }

    /// UIKit 좌표계(좌상단 원점)의 미리보기용 시작/끝 점
    var previewPoints: (CGPoint, CGPoint) {
        switch self {
        case .leftToRight: return (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5))
        case .topToBottom: return (CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: 1))
        case .diagonalDown: return (CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 1))
        case .diagonalUp: return (CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 0))
        case .radial: return (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
        }
    }
}

final class GradientSettingsViewController: UIViewController {

    /// nil이면 그라데이션 끔
    var onChange: ((QRGradient?) -> Void)?

    private var gradient: QRGradient
    private let preview = GradientView(colors: [.black, .white])
    private let startWell = UIColorWell()
    private let endWell = UIColorWell()
    private let directionControl: UISegmentedControl
    private let directionLabel = UILabel()

    init(initial: QRGradient) {
        self.gradient = initial
        self.directionControl = UISegmentedControl(items: QRGradientDirection.allCases.map {
            UIImage(systemName: $0.symbol) as Any
        })
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.medium()]
            sheet.prefersGrabberVisible = true
            sheet.largestUndimmedDetentIdentifier = .medium // 뒤의 QR 미리보기를 보면서 조절
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DS.Color.background

        let title = UILabel()
        title.text = NSLocalizedString("Gradient", comment: "Gradient")
        title.font = DS.Font.rounded(.title3, weight: .bold)
        title.textColor = DS.Color.textPrimary

        preview.layer.cornerRadius = DS.Radius.m
        preview.layer.cornerCurve = .continuous
        preview.clipsToBounds = true
        preview.snp.makeConstraints { $0.height.equalTo(56) }

        startWell.title = NSLocalizedString("Start Color", comment: "")
        startWell.selectedColor = gradient.start
        startWell.supportsAlpha = false
        endWell.title = NSLocalizedString("End Color", comment: "")
        endWell.selectedColor = gradient.end
        endWell.supportsAlpha = false
        startWell.addTarget(self, action: #selector(colorChanged), for: .valueChanged)
        endWell.addTarget(self, action: #selector(colorChanged), for: .valueChanged)

        directionControl.selectedSegmentIndex = gradient.direction.rawValue
        directionControl.selectedSegmentTintColor = DS.Color.brand
        directionControl.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        directionControl.addTarget(self, action: #selector(directionChanged), for: .valueChanged)
        directionLabel.font = DS.Font.rounded(.footnote)
        directionLabel.textColor = DS.Color.textSecondary

        var offCfg = UIButton.Configuration.tinted()
        offCfg.title = NSLocalizedString("Gradient Off", comment: "Turn gradient off")
        offCfg.baseForegroundColor = .systemRed
        offCfg.baseBackgroundColor = .systemRed
        offCfg.cornerStyle = .large
        let offButton = UIButton(configuration: offCfg)
        offButton.addTarget(self, action: #selector(turnOff), for: .touchUpInside)

        var doneCfg = UIButton.Configuration.filled()
        doneCfg.title = NSLocalizedString("Done", comment: "Done")
        doneCfg.baseBackgroundColor = DS.Color.brand
        doneCfg.cornerStyle = .large
        let doneButton = UIButton(configuration: doneCfg)
        doneButton.addTarget(self, action: #selector(done), for: .touchUpInside)
        let buttons = UIStackView(arrangedSubviews: [offButton, doneButton])
        buttons.distribution = .fillEqually
        buttons.spacing = DS.Spacing.m
        buttons.snp.makeConstraints { $0.height.equalTo(50) }

        let directionHeader = makeRow(NSLocalizedString("Direction", comment: ""), trailing: directionLabel)
        let stack = UIStackView(arrangedSubviews: [
            title, preview,
            makeRow(NSLocalizedString("Start Color", comment: ""), trailing: startWell),
            makeRow(NSLocalizedString("End Color", comment: ""), trailing: endWell),
            directionHeader, directionControl, buttons
        ])
        stack.axis = .vertical
        stack.spacing = DS.Spacing.l
        view.addSubview(stack)
        stack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(DS.Spacing.xxl)
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl)
        }
        refresh(notify: false)
    }

    private func makeRow(_ text: String, trailing: UIView) -> UIView {
        let label = UILabel()
        label.text = text
        label.font = DS.Font.rounded(.body, weight: .medium)
        label.textColor = DS.Color.textPrimary
        let row = UIStackView(arrangedSubviews: [label, UIView(), trailing])
        row.alignment = .center
        return row
    }

    private func refresh(notify: Bool) {
        let (start, end) = gradient.direction.previewPoints
        if let layer = preview.layer as? CAGradientLayer {
            layer.type = gradient.direction == .radial ? .radial : .axial
            layer.colors = [gradient.start.cgColor, gradient.end.cgColor]
            layer.startPoint = start
            layer.endPoint = end
        }
        directionLabel.text = gradient.direction.title
        if notify { onChange?(gradient) }
    }

    @objc private func colorChanged() {
        gradient.start = startWell.selectedColor ?? gradient.start
        gradient.end = endWell.selectedColor ?? gradient.end
        refresh(notify: true)
    }

    @objc private func directionChanged() {
        gradient.direction = QRGradientDirection(rawValue: directionControl.selectedSegmentIndex) ?? .diagonalDown
        DS.Haptic.select()
        refresh(notify: true)
    }

    @objc private func turnOff() {
        onChange?(nil)
        dismiss(animated: true)
    }

    @objc private func done() {
        onChange?(gradient)
        dismiss(animated: true)
    }
}
