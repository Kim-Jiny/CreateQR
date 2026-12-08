//
//  CreateQRTypeView.swift
//  CreateQR
//
//  Created by 김미진 on 11/8/24.
//

import Foundation
import UIKit

protocol QRTypeDelegate: AnyObject {
    func generateQR(url : String)
    func saveImage()
    func shareImage()
    func colorPicker()
    func addLogo()
    
    func wifiTitlePopup()
}

enum ColorAreaType {
    case contents, back
}

protocol QRPreviewDisplayable where Self: UIView {
    var qrPreviewImageView: UIImageView { get }
    var qrPreviewStackView: UIStackView { get }
}

extension QRPreviewDisplayable {
    func displayGeneratedQR(_ image: UIImage) {
        qrPreviewImageView.image = image
        qrPreviewStackView.isHidden = false
        // 생성 전 안내 플레이스홀더 숨김
        (qrPreviewStackView.superview as? UIStackView)?
            .arrangedSubviews.first { $0.tag == DSFormLayout.placeholderTag }?.isHidden = true
    }
}

enum DSFormLayout {
    static let placeholderTag = 9001
    static let styledID = "ds.styled"
}

protocol QRActionHandling: QRPreviewDisplayable where Self: CreateQRTypeView {
    var primaryActionButton: UIButton? { get }
    var saveActionButton: UIButton! { get }
    var shareActionButton: UIButton! { get }
    var colorActionButton: UIButton! { get }
    var logoActionButton: UIButton! { get }
    var saveActivityIndicator: UIActivityIndicatorView! { get set }
}

extension QRActionHandling {
    func configureQRActionButtons(primaryTitle: String = NSLocalizedString("Generate", comment: "")) {
        let buttonConfigs: [(UIButton?, String)] = [
            (primaryActionButton, primaryTitle),
            (saveActionButton, NSLocalizedString("Save", comment: "Save")),
            (shareActionButton, NSLocalizedString("Share", comment: "Share")),
            (colorActionButton, NSLocalizedString("Color", comment: "Color")),
            (logoActionButton, NSLocalizedString("Add logo", comment: "Add logo"))
        ]

        for (button, title) in buttonConfigs {
            button?.setTitle(title, for: .normal)
        }
    }

    /// XIB의 2x2 텍스트 버튼을 한 줄 아이콘 액션 바로 재구성하고, 생성 전 안내 플레이스홀더를 추가한다.
    func restructureForForm() {
        guard let outer = qrPreviewStackView as? UIStackView,
              let rowStack = saveActionButton?.superview as? UIStackView,
              let rowContainer = rowStack.superview, rowContainer.superview === outer,
              let colorBtn = colorActionButton, let logoBtn = logoActionButton,
              let saveBtn = saveActionButton, let shareBtn = shareActionButton
        else { return }

        // 기존 두 줄(컨테이너)을 숨기고 버튼을 새 액션 바로 이동
        let oldContainers = outer.arrangedSubviews.filter { view in
            view.subviews.contains { $0 is UIStackView }
        }
        let bar = UIStackView()
        bar.axis = .horizontal
        bar.distribution = .fillEqually
        bar.spacing = DS.Spacing.m

        let specs: [(UIButton, String, DS.ButtonKind)] = [
            (colorBtn, "paintpalette.fill", .tinted),
            (logoBtn, "photo.badge.plus", .tinted),
            (saveBtn, "arrow.down.to.line", .filled),
            (shareBtn, "square.and.arrow.up", .filled)
        ]
        for (button, symbol, kind) in specs {
            button.removeFromSuperview()
            button.constraints.filter { $0.firstAttribute == .height || $0.firstAttribute == .width }.forEach { $0.isActive = false }
            button.applyDSStyle(kind)
            button.accessibilityIdentifier = DSFormLayout.styledID
            button.configuration?.image = UIImage(systemName: symbol)
            button.configuration?.imagePlacement = .top
            button.configuration?.imagePadding = DS.Spacing.s
            button.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 4, bottom: 12, trailing: 4)
            button.configuration?.titleLineBreakMode = .byTruncatingTail
            button.configuration?.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
            bar.addArrangedSubview(button)
            button.snp.makeConstraints { $0.height.equalTo(76) }
        }
        oldContainers.forEach { $0.isHidden = true }

        let barContainer = UIView()
        barContainer.addSubview(bar)
        bar.snp.makeConstraints {
            $0.top.equalToSuperview().offset(DS.Spacing.l)
            $0.bottom.equalToSuperview().inset(DS.Spacing.l)
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl - 4)
        }
        outer.addArrangedSubview(barContainer)

        // 생성 전 플레이스홀더
        if let parent = outer.superview as? UIStackView, let index = parent.arrangedSubviews.firstIndex(of: outer) {
            let placeholder = UIView()
            placeholder.tag = DSFormLayout.placeholderTag
            let icon = UIImageView(image: UIImage(systemName: "qrcode"))
            icon.tintColor = DS.Color.brand.withAlphaComponent(0.35)
            icon.contentMode = .scaleAspectFit
            icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 72, weight: .light)
            let label = UILabel()
            label.text = NSLocalizedString("Your QR code will appear here", comment: "")
            label.font = DS.Font.rounded(.callout, weight: .medium)
            label.textColor = DS.Color.textSecondary
            label.textAlignment = .center
            label.numberOfLines = 0
            let box = UIStackView(arrangedSubviews: [icon, label])
            box.axis = .vertical
            box.alignment = .center
            box.spacing = DS.Spacing.m
            placeholder.addSubview(box)
            box.snp.makeConstraints {
                $0.top.equalToSuperview().offset(DS.Spacing.xxl + DS.Spacing.l)
                $0.bottom.equalToSuperview().inset(DS.Spacing.xxl)
                $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl)
            }
            parent.insertArrangedSubview(placeholder, at: index)
            placeholder.isHidden = !outer.isHidden
        }
    }

    func configureSaveIndicator() {
        let indicator = UIActivityIndicatorView(style: .medium)
        indicator.color = DS.Color.brand
        indicator.translatesAutoresizingMaskIntoConstraints = false
        saveActionButton.addSubview(indicator)
        indicator.snp.makeConstraints {
            $0.center.equalTo(saveActionButton.snp.center)
        }
        saveActivityIndicator = indicator
    }

    func handleSaveTap() {
        guard qrPreviewImageView.image != nil else { return }
        saveActionButton.isEnabled = false
        saveActivityIndicator.startAnimating()
        delegate?.saveImage()
    }

    func handleShareTap() {
        guard qrPreviewImageView.image != nil else { return }
        delegate?.shareImage()
    }

    func handleColorTap() {
        delegate?.colorPicker()
    }

    func handleLogoTap() {
        delegate?.addLogo()
    }

    func finishSaveAction() {
        saveActivityIndicator.stopAnimating()
        saveActionButton.isEnabled = true
    }
}

struct CreateQRTypeViewFactory {
    func makeView(for type: CreateType) -> CreateQRTypeView {
        switch type {
        case .url:
            return CreateQRURLType()
        case .card:
            return CreateQRCardType()
        case .menu:
            return CreateQRBetaType()
        case .other:
            return CreateQRCardType()
        case .wifi:
            return CreateQRWifiType()
        case .contact:
            return CreateQRContactType()
        case .instagram:
            return CreateQRInstagramType()
        case .youtube:
            return CreateQRYouTubeType()
        case .tiktok:
            return CreateQRTikTokType()
        case .email:
            return CreateQREmailType()
        case .phone:
            return CreateQRPhoneType()
        case .sms:
            return CreateQRSMSType()
        case .geo:
            return CreateQRGeoType()
        case .calendar:
            return CreateQRCalendarType()
        }
    }
}

class CreateQRTypeView: UIView {
    weak var delegate: QRTypeDelegate?

    /// Name of the XIB to load. Defaults to the concrete class name.
    /// Subclasses that reuse another type's layout (e.g. the single-field URL layout)
    /// override this to point at that XIB.
    class var nibName: String { String(describing: self) }

    // MARK: - Initialization

    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        commonInit()
    }

    // MARK: - XIB 로드 및 설정

    func commonInit() {
        // XIB 로드
        let nib = UINib(nibName: Self.nibName, bundle: Bundle(for: type(of: self)))
        guard let loadedView = nib.instantiate(withOwner: self, options: nil).first as? UIView else {
            return
        }
        
        // XIB에서 로드된 뷰를 현재 뷰에 추가
        loadedView.frame = self.bounds
        loadedView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(loadedView)
        setupUI()
        loadedView.backgroundColor = .clear
        // 버튼은 재구성 단계에서 스타일링하므로, 테마 적용 전에 먼저 이동시킨다.
        (self as? QRActionHandling)?.restructureForForm()
        loadedView.applyDSTheme()
    }
    
    func trimmedText(from textField: UITextField?) -> String? {
        guard let text = textField?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            return nil
        }
        return text
    }

    func showInputAlert(message: String) {
        let alert = UIAlertController(
            title: NSLocalizedString("Input Required", comment: "Input Required"),
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: "OK"), style: .default))
        parentViewController?.present(alert, animated: true)
    }
    
    func setupUI() {}
    func imageSaveCompleted() {}
}

private extension UIView {
    var parentViewController: UIViewController? {
        sequence(first: self.next, next: { $0?.next })
            .first { $0 is UIViewController } as? UIViewController
    }
}
