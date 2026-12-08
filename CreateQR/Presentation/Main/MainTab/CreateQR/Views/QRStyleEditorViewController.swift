//
//  QRStyleEditorViewController.swift
//  CreateQR
//
//  저장된 QR의 모양(색, 배경, 그라데이션, 단순화 정도, 로고)을 내용은 그대로 두고 다시 고르는 화면.
//

import UIKit
import SnapKit

final class QRStyleEditorViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    var onSave: ((QRItem) -> Void)?

    private let original: QRItem
    private var qrColor: UIColor
    private var backColor: UIColor
    private var gradient: QRGradient?
    private var level: QRCorrectionLevel
    private var logoData: Data?
    private var logoStyle: LogoStyle
    private let generator = QRCodeImageGenerator()

    private let previewImage = UIImageView()
    private let qrWell = UIColorWell()
    private let backWell = UIColorWell()
    private let gradientValue = UILabel()
    private let levelControl = UISegmentedControl(items: [
        NSLocalizedString("Simple", comment: ""),
        NSLocalizedString("Normal", comment: ""),
        NSLocalizedString("Dense", comment: "")
    ])
    private let levels: [QRCorrectionLevel] = [.medium, .quartile, .high]
    private let levelHint = UILabel()
    private let logoShape = UISegmentedControl(items: [
        NSLocalizedString("Circle", comment: ""),
        NSLocalizedString("Square", comment: "")
    ])
    private let logoButton = UIButton(type: .system)
    private let logoRemove = UIButton(type: .system)

    init(item: QRItem) {
        original = item
        qrColor = UIColor(hex: item.qrColor) ?? .black
        backColor = UIColor(hex: item.backColor) ?? .white
        gradient = item.gradient
        level = item.correctionLevel
        logoData = item.logo
        logoStyle = item.logoStyle
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DS.Color.background
        buildUI()
        refresh()
    }

    // MARK: - UI

    private func buildUI() {
        let title = UILabel()
        title.text = NSLocalizedString("Edit Style", comment: "")
        title.font = DS.Font.rounded(.title3, weight: .bold)
        title.textColor = DS.Color.textPrimary
        title.textAlignment = .center

        previewImage.contentMode = .scaleAspectFit
        previewImage.backgroundColor = .white
        previewImage.layer.cornerRadius = DS.Radius.m
        previewImage.layer.cornerCurve = .continuous
        previewImage.clipsToBounds = true
        previewImage.snp.makeConstraints { $0.width.height.equalTo(200) }
        let previewHolder = UIStackView(arrangedSubviews: [previewImage])
        previewHolder.alignment = .center
        previewHolder.axis = .vertical

        qrWell.selectedColor = qrColor
        qrWell.supportsAlpha = false
        qrWell.title = NSLocalizedString("QR code", comment: "")
        qrWell.addTarget(self, action: #selector(colorsChanged), for: .valueChanged)
        backWell.selectedColor = backColor
        backWell.supportsAlpha = false
        backWell.title = NSLocalizedString("Background", comment: "")
        backWell.addTarget(self, action: #selector(colorsChanged), for: .valueChanged)

        gradientValue.font = DS.Font.rounded(.subheadline)
        gradientValue.textColor = DS.Color.textSecondary
        let gradientButton = UIButton(type: .system)
        gradientButton.setTitle(NSLocalizedString("Gradient", comment: ""), for: .normal)
        gradientButton.applyDSStyle(.tinted)
        gradientButton.addTarget(self, action: #selector(openGradient), for: .touchUpInside)
        gradientButton.snp.makeConstraints { $0.width.greaterThanOrEqualTo(96) }

        let colorCard = makeCard([
            row(NSLocalizedString("QR code", comment: ""), trailing: qrWell),
            row(NSLocalizedString("Background", comment: ""), trailing: backWell),
            row(NSLocalizedString("Gradient", comment: ""), trailing: {
                let s = UIStackView(arrangedSubviews: [gradientValue, gradientButton])
                s.spacing = DS.Spacing.m
                s.alignment = .center
                return s
            }())
        ])

        levelControl.selectedSegmentTintColor = DS.Color.brand
        levelControl.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        levelControl.addTarget(self, action: #selector(levelChanged), for: .valueChanged)
        levelHint.font = DS.Font.rounded(.caption1)
        levelHint.textColor = DS.Color.textSecondary
        levelHint.numberOfLines = 0
        levelHint.text = NSLocalizedString("Simpler codes are easier to scan. Denser codes survive scratches or printing better. QR codes with a logo automatically use Dense.", comment: "")
        let levelCard = makeCard([sectionTitle(NSLocalizedString("QR Simplicity", comment: "")), levelControl, levelHint])

        logoShape.selectedSegmentTintColor = DS.Color.brand
        logoShape.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        logoShape.addTarget(self, action: #selector(logoShapeChanged), for: .valueChanged)
        logoButton.applyDSStyle(.tinted)
        logoButton.addTarget(self, action: #selector(pickLogo), for: .touchUpInside)
        logoRemove.setTitle(NSLocalizedString("Remove Logo", comment: ""), for: .normal)
        logoRemove.applyDSStyle(.tinted)
        logoRemove.configuration?.baseForegroundColor = DS.Color.danger
        logoRemove.configuration?.baseBackgroundColor = DS.Color.danger.withAlphaComponent(0.12)
        logoRemove.addTarget(self, action: #selector(removeLogo), for: .touchUpInside)
        let logoButtons = UIStackView(arrangedSubviews: [logoButton, logoRemove])
        logoButtons.distribution = .fillEqually
        logoButtons.spacing = DS.Spacing.m
        let logoCard = makeCard([sectionTitle(NSLocalizedString("Logo", comment: "")), logoShape, logoButtons])

        let cancel = UIButton(type: .system)
        cancel.setTitle(NSLocalizedString("Cancel", comment: ""), for: .normal)
        cancel.applyDSStyle(.tinted)
        cancel.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        let save = UIButton(type: .system)
        save.setTitle(NSLocalizedString("Save", comment: ""), for: .normal)
        save.applyDSStyle(.filled)
        save.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        let buttons = UIStackView(arrangedSubviews: [cancel, save])
        buttons.distribution = .fillEqually
        buttons.spacing = DS.Spacing.m
        buttons.snp.makeConstraints { $0.height.greaterThanOrEqualTo(50) }

        let content = UIStackView(arrangedSubviews: [title, previewHolder, colorCard, levelCard, logoCard, buttons])
        content.axis = .vertical
        content.spacing = DS.Spacing.l

        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = true
        scroll.keyboardDismissMode = .interactive
        view.addSubview(scroll)
        scroll.addSubview(content)
        scroll.snp.makeConstraints { $0.edges.equalTo(view.safeAreaLayoutGuide) }
        content.snp.makeConstraints {
            $0.top.equalToSuperview().offset(DS.Spacing.xl)
            $0.bottom.equalToSuperview().inset(DS.Spacing.xl)
            $0.leading.trailing.equalTo(view).inset(DS.Spacing.xl)
        }
    }

    private func sectionTitle(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = DS.Font.rounded(.subheadline, weight: .semibold)
        l.textColor = DS.Color.textPrimary
        return l
    }

    private func row(_ text: String, trailing: UIView) -> UIView {
        let label = UILabel()
        label.text = text
        label.font = DS.Font.rounded(.body, weight: .medium)
        label.textColor = DS.Color.textPrimary
        label.numberOfLines = 0
        let r = UIStackView(arrangedSubviews: [label, UIView(), trailing])
        r.alignment = .center
        return r
    }

    private func makeCard(_ views: [UIView]) -> UIView {
        let card = UIView()
        card.backgroundColor = DS.Color.surface
        card.layer.cornerRadius = DS.Radius.l
        card.layer.cornerCurve = .continuous
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = DS.Spacing.m
        card.addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(DS.Spacing.l) }
        return card
    }

    // MARK: - State

    private func effectiveLevel() -> QRCorrectionLevel { logoData != nil ? .high : level }

    private func render() -> UIImage? {
        generator.generate(
            from: original.qrData,
            color: qrColor,
            backgroundColor: backColor,
            logo: logoData.flatMap(UIImage.init(data:)),
            logoStyle: logoStyle,
            correctionLevel: effectiveLevel(),
            gradient: gradient.map { var g = $0; g.start = qrColor; return g }
        )
    }

    private func refresh() {
        previewImage.image = render()
        gradientValue.text = gradient.map { $0.direction.title } ?? NSLocalizedString("Off", comment: "")
        levelControl.selectedSegmentIndex = levels.firstIndex(of: effectiveLevel()) ?? 1
        levelControl.isEnabled = logoData == nil
        logoShape.selectedSegmentIndex = logoStyle == .circle ? 0 : 1
        logoShape.isEnabled = logoData != nil
        logoRemove.isEnabled = logoData != nil
        logoButton.setTitle(NSLocalizedString(logoData == nil ? "Add Logo" : "Change Logo", comment: ""), for: .normal)
    }

    // MARK: - Actions

    @objc private func colorsChanged() {
        qrColor = qrWell.selectedColor ?? qrColor
        backColor = backWell.selectedColor ?? backColor
        refresh()
    }

    @objc private func levelChanged() {
        level = levels[levelControl.selectedSegmentIndex]
        DS.Haptic.select()
        refresh()
    }

    @objc private func logoShapeChanged() {
        logoStyle = logoShape.selectedSegmentIndex == 0 ? .circle : .square
        DS.Haptic.select()
        refresh()
    }

    @objc private func openGradient() {
        let initial = gradient ?? QRGradient(start: qrColor, end: UIColor(hex: "7C5CE6") ?? .systemPurple)
        let vc = GradientSettingsViewController(initial: initial)
        vc.onChange = { [weak self] g in
            self?.gradient = g
            self?.refresh()
        }
        present(vc, animated: true)
    }

    @objc private func pickLogo() {
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = .photoLibrary
        present(picker, animated: true)
    }

    @objc private func removeLogo() {
        logoData = nil
        refresh()
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        if let image = info[.originalImage] as? UIImage {
            logoData = image.pngData()
            refresh()
        }
    }

    @objc private func cancelTapped() { dismiss(animated: true) }

    @objc private func saveTapped() {
        guard let image = render() else { return }
        var item = original
        item = QRItem(
            id: original.id,
            title: original.title,
            qrImageData: image.pngData(),
            createdAt: original.createdAt,
            qrType: original.qrType,
            qrData: original.qrData,
            qrColor: qrColor.toHex() ?? original.qrColor,
            backColor: backColor.toHex() ?? original.backColor,
            logo: logoData,
            logoStyle: logoStyle,
            isPinned: original.isPinned,
            folderName: original.folderName,
            gradientEndColor: gradient?.end.toHex(),
            gradientDirectionRaw: gradient?.direction.rawValue,
            correctionLevelRaw: effectiveLevel().rawValue
        )
        onSave?(item)
        dismiss(animated: true)
    }
}
