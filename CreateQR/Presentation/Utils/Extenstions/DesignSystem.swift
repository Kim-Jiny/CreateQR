//
//  DesignSystem.swift
//  CreateQR
//
//  앱 전체에서 공유하는 디자인 토큰과 공통 컴포넌트.
//  색상 값은 Resources/AppColors.xcassets (라이트/다크 대응)에서 관리한다.
//

import UIKit
import SnapKit

enum DS {

    // MARK: - Spacing (4pt 그리드)
    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    // MARK: - Radius
    enum Radius {
        static let s: CGFloat = 10
        static let m: CGFloat = 14
        static let l: CGFloat = 20
        static let xl: CGFloat = 28
    }

    // MARK: - Color (의미 기반 토큰)
    enum Color {
        /// 브랜드 대표색 (버튼, 선택 상태)
        static let brand = UIColor.speedMain0
        static let brandPressed = UIColor.speedMain1
        static let brandBorder = UIColor.speedMain2
        /// 브랜드 색의 연한 배경 (칩, 강조 영역)
        static let brandSoft = UIColor.speedMain3
        static let onBrand = UIColor.white

        static let background = UIColor.systemGroupedBackground
        static let surface = UIColor.secondarySystemGroupedBackground
        static let surfaceMuted = UIColor.speedMain4

        static let textPrimary = UIColor.label
        static let textSecondary = UIColor.secondaryLabel
        static let separator = UIColor.separator

        static let success = UIColor.systemGreen
        static let warning = UIColor.systemOrange
        static let danger = UIColor.systemRed
    }

    // MARK: - Typography (SF Rounded + Dynamic Type)
    enum Font {
        static func rounded(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular) -> UIFont {
            // 기준(large) 크기에서 시작해 한 번만 키운다. 고정 크기 레이아웃이 깨지지 않도록 1.3배까지만 커진다.
            let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
            var descriptor = UIFont.systemFont(ofSize: base.pointSize, weight: weight).fontDescriptor
            if let r = descriptor.withDesign(.rounded) { descriptor = r }
            return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: base.pointSize), maximumPointSize: base.pointSize * 1.3)
        }

        static var largeTitle: UIFont { rounded(.largeTitle, weight: .bold) }
        static var title: UIFont { rounded(.title2, weight: .bold) }
        static var headline: UIFont { rounded(.headline, weight: .semibold) }
        static var body: UIFont { rounded(.body) }
        static var callout: UIFont { rounded(.callout, weight: .medium) }
        static var caption: UIFont { rounded(.caption1, weight: .medium) }
    }

    // MARK: - Haptics
    enum Haptic {
        static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        static func select() { UISelectionFeedbackGenerator().selectionChanged() }
        static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        static func error() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    }

    // MARK: - Appearance (앱 시작 시 1회)
    static func applyGlobalAppearance() {
        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        nav.titleTextAttributes = [.font: Font.rounded(.headline, weight: .semibold)]
        nav.largeTitleTextAttributes = [.font: Font.largeTitle]
        let scrollEdge = UINavigationBarAppearance()
        scrollEdge.configureWithTransparentBackground()
        scrollEdge.titleTextAttributes = nav.titleTextAttributes
        scrollEdge.largeTitleTextAttributes = nav.largeTitleTextAttributes
        let navBar = UINavigationBar.appearance()
        navBar.standardAppearance = nav
        navBar.compactAppearance = nav
        navBar.scrollEdgeAppearance = scrollEdge
        navBar.tintColor = Color.brand

        let tab = UITabBarAppearance()
        tab.configureWithDefaultBackground()
        let item = UITabBarItemAppearance()
        let titleFont = Font.rounded(.caption2, weight: .semibold)
        item.normal.titleTextAttributes = [.font: titleFont]
        item.selected.titleTextAttributes = [.font: titleFont, .foregroundColor: Color.brand]
        item.selected.iconColor = Color.brand
        tab.stackedLayoutAppearance = item
        tab.inlineLayoutAppearance = item
        tab.compactInlineLayoutAppearance = item
        let tabBar = UITabBar.appearance()
        tabBar.standardAppearance = tab
        tabBar.scrollEdgeAppearance = tab
        tabBar.tintColor = Color.brand
    }
}

// MARK: - Card

/// 둥근 모서리 + 은은한 그림자의 기본 카드 컨테이너
final class DSCardView: UIView {
    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        backgroundColor = DS.Color.surface
        layer.cornerRadius = DS.Radius.l
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.06
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: 4)
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        // 다크모드에서는 그림자 대신 면 구분을 사용
        layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0 : 0.06
    }
}

// MARK: - Button

extension DS {
    enum ButtonKind { case filled, tinted, plain }
}

extension UIButton {
    /// 기존 버튼(XIB 포함)을 디자인 시스템 스타일로 교체한다. 타이틀/아이콘은 유지된다.
    func applyDSStyle(_ kind: DS.ButtonKind) {
        let title = configuration?.title ?? self.title(for: .normal) ?? self.attributedTitle(for: .normal)?.string
        let image = configuration?.image ?? self.image(for: .normal)

        var config: UIButton.Configuration
        switch kind {
        case .filled:
            config = .filled()
            config.baseBackgroundColor = DS.Color.brand
            config.baseForegroundColor = DS.Color.onBrand
        case .tinted:
            config = .filled()
            config.baseBackgroundColor = DS.Color.brandSoft
            config.baseForegroundColor = DS.Color.brand
        case .plain:
            config = .plain()
            config.baseForegroundColor = DS.Color.brand
        }
        config.cornerStyle = .large
        config.title = title
        config.image = image
        config.imagePadding = DS.Spacing.s
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
        config.titleLineBreakMode = .byTruncatingTail
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var attrs = attrs
            attrs.font = DS.Font.rounded(.subheadline, weight: .semibold)
            return attrs
        }
        configuration = config
        layer.borderWidth = 0
        backgroundColor = nil
        addTarget(self, action: #selector(dsHapticTap), for: .touchUpInside)
    }

    @objc private func dsHapticTap() { DS.Haptic.tap() }
}

// MARK: - TextField

extension UITextField {
    /// 채움형 둥근 입력창 스타일
    func applyDSStyle() {
        let placeholderText = attributedPlaceholder?.string ?? placeholder ?? ""
        borderStyle = .none
        layer.borderWidth = 0
        backgroundColor = DS.Color.surface
        layer.cornerRadius = DS.Radius.m
        layer.cornerCurve = .continuous
        font = DS.Font.body
        textColor = DS.Color.textPrimary
        tintColor = DS.Color.brand
        attributedPlaceholder = NSAttributedString(
            string: placeholderText,
            attributes: [.foregroundColor: UIColor.tertiaryLabel, .font: DS.Font.body]
        )
        leftView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 1))
        leftViewMode = .always
        clearButtonMode = .whileEditing
    }
}

// MARK: - 뷰 트리 일괄 테마

extension UIView {
    /// XIB로 만든 입력/버튼/QR 이미지에 디자인 시스템 스타일을 일괄 적용한다.
    /// 나란히 놓인 버튼 묶음(저장/공유 등)은 tinted, 단독 버튼은 filled(주 행동).
    func applyDSTheme() {
        switch self {
        case let button as UIButton:
            if button.accessibilityIdentifier == DSFormLayout.styledID { return }
            let inPair = (button.superview as? UIStackView).map { stack in
                stack.arrangedSubviews.count > 1 && stack.arrangedSubviews.allSatisfy { $0 is UIButton }
            } ?? false
            button.applyDSStyle(inPair ? .tinted : .filled)
        case let field as UITextField:
            field.applyDSStyle()
        case let imageView as UIImageView:
            imageView.backgroundColor = .white
            imageView.layer.cornerRadius = DS.Radius.l
            imageView.layer.cornerCurve = .continuous
            imageView.clipsToBounds = true
        case is UIScrollView where !(self is UITableView):
            subviews.forEach { $0.applyDSTheme() }
            (self as? UIScrollView)?.showsVerticalScrollIndicator = false
        default:
            subviews.forEach { $0.applyDSTheme() }
        }
    }
}

// MARK: - Large title header (탭 루트 화면용)

/// 내비게이션 바를 숨기는 탭 루트 화면의 큰 타이틀 헤더. 우측에 선택적으로 액션 버튼을 둘 수 있다.
final class DSTitleHeaderView: UIView {
    let titleLabel = UILabel()
    let actionButton = UIButton(type: .system)

    init(title: String, actionSymbol: String? = nil) {
        super.init(frame: .zero)
        titleLabel.text = title
        titleLabel.font = DS.Font.largeTitle
        titleLabel.textColor = DS.Color.textPrimary
        titleLabel.adjustsFontForContentSizeCategory = true
        addSubview(titleLabel)
        titleLabel.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(DS.Spacing.xl - 4)
            $0.top.equalToSuperview().offset(DS.Spacing.s)
            $0.bottom.equalToSuperview().inset(DS.Spacing.m)
        }
        if let actionSymbol {
            var config = UIButton.Configuration.filled()
            config.image = UIImage(systemName: actionSymbol)
            config.baseBackgroundColor = DS.Color.brandSoft
            config.baseForegroundColor = DS.Color.brand
            config.cornerStyle = .capsule
            actionButton.configuration = config
            addSubview(actionButton)
            actionButton.snp.makeConstraints {
                $0.trailing.equalToSuperview().inset(DS.Spacing.xl - 4)
                $0.centerY.equalTo(titleLabel)
                $0.width.height.equalTo(40)
                $0.leading.greaterThanOrEqualTo(titleLabel.snp.trailing).offset(DS.Spacing.m)
            }
        } else {
            titleLabel.snp.makeConstraints { $0.trailing.lessThanOrEqualToSuperview().inset(DS.Spacing.xl) }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

extension UIViewController {
    /// 화면 아래쪽에 잠깐 떴다 사라지는 가벼운 알림.
    func showDSToast(_ message: String, symbol: String = "checkmark.circle.fill", failure: Bool = false) {
        let host: UIView = view.window ?? view
        host.subviews.filter { $0.accessibilityIdentifier == "ds.toast" }.forEach { $0.removeFromSuperview() }

        let pill = UIView()
        pill.accessibilityIdentifier = "ds.toast"
        pill.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.26, alpha: 0.96) : UIColor.black.withAlphaComponent(0.82) }
        pill.layer.cornerRadius = 22
        pill.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(systemName: symbol))
        icon.tintColor = failure ? DS.Color.danger : UIColor(hex: "4ADE80") ?? .systemGreen
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let label = UILabel()
        label.text = message
        label.font = DS.Font.rounded(.subheadline, weight: .semibold)
        label.textColor = .white
        label.numberOfLines = 2
        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.spacing = 8
        stack.alignment = .center
        pill.addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 18)) }
        host.addSubview(pill)
        pill.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview().inset(24)
            $0.trailing.lessThanOrEqualToSuperview().inset(24)
            $0.bottom.equalTo(host.safeAreaLayoutGuide).inset(DSTabBarView.contentHeight + 24)
        }
        pill.alpha = 0
        pill.transform = CGAffineTransform(translationX: 0, y: 12)
        UIView.animate(withDuration: 0.25) { pill.alpha = 1; pill.transform = .identity }
        UIView.animate(withDuration: 0.25, delay: 2.0, options: []) { pill.alpha = 0 } completion: { _ in pill.removeFromSuperview() }
        DS.Haptic.success()
    }

    /// 푸시된 화면에서 내비게이션 바를 다시 보이게 한다(탭 루트는 숨김 상태).
    func showDSNavigationBar(_ animated: Bool) {
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }
}

// MARK: - Custom docked tab bar

/// 하단에 붙는 탭 바. 윗모서리를 크게 둥글리고 부드러운 그림자를 주며,
/// 선택된 탭만 알약 안에 아이콘 + 라벨로 펼쳐진다.
final class DSTabBarView: UIView {
    struct Item {
        let title: String
        let symbol: String
        let selectedSymbol: String
    }

    static let contentHeight: CGFloat = 68
    var onSelect: ((Int) -> Void)?

    private let items: [Item]
    private var tabViews: [TabItemView] = []
    private let stack = UIStackView()

    init(items: [Item]) {
        self.items = items
        super.init(frame: .zero)
        backgroundColor = DS.Color.surface
        layer.cornerRadius = 28
        layer.cornerCurve = .continuous
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.08
        layer.shadowRadius = 16
        layer.shadowOffset = CGSize(width: 0, height: -4)

        stack.axis = .horizontal
        stack.alignment = .center
        stack.distribution = .fillEqually
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.top.equalToSuperview()
            $0.height.equalTo(Self.contentHeight)
            $0.leading.trailing.equalToSuperview().inset(12)
            $0.bottom.lessThanOrEqualTo(safeAreaLayoutGuide.snp.bottom)
        }

        for (index, item) in items.enumerated() {
            let tab = TabItemView(item: item)
            tab.tag = index
            tab.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(tab)
            tabViews.append(tab)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 28).cgPath
    }

    @objc private func tapped(_ sender: UIControl) {
        DS.Haptic.select()
        onSelect?(sender.tag)
    }

    func setSelected(_ index: Int) {
        let animate = window != nil
        let changes = {
            for (i, tab) in self.tabViews.enumerated() { tab.setSelected(i == index) }
            self.layoutIfNeeded()
        }
        if animate {
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0, options: [.allowUserInteraction], animations: changes)
        } else {
            changes()
        }
    }

    private final class TabItemView: UIControl {
        private let item: Item
        private let pill = UIView()
        private let icon = UIImageView()
        private let label = UILabel()

        init(item: Item) {
            self.item = item
            super.init(frame: .zero)

            pill.layer.cornerRadius = 16
            pill.layer.cornerCurve = .continuous
            pill.isUserInteractionEnabled = false
            icon.contentMode = .scaleAspectFit
            icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
            label.text = item.title
            label.font = DS.Font.rounded(.caption2, weight: .semibold)
            label.textAlignment = .center
            label.isUserInteractionEnabled = false

            addSubview(pill)
            pill.addSubview(icon)
            addSubview(label)
            pill.snp.makeConstraints {
                $0.top.equalToSuperview()
                $0.centerX.equalToSuperview()
                $0.width.equalTo(56)
                $0.height.equalTo(32)
            }
            icon.snp.makeConstraints { $0.center.equalToSuperview() }
            label.snp.makeConstraints {
                $0.top.equalTo(pill.snp.bottom).offset(3)
                $0.leading.trailing.bottom.equalToSuperview()
            }
            isAccessibilityElement = true
            accessibilityLabel = item.title
            setSelected(false)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        func setSelected(_ selected: Bool) {
            icon.image = UIImage(systemName: selected ? item.selectedSymbol : item.symbol)
            pill.backgroundColor = selected ? DS.Color.brandSoft : .clear
            icon.tintColor = selected ? DS.Color.brand : DS.Color.textSecondary
            label.textColor = selected ? DS.Color.brand : DS.Color.textSecondary
            accessibilityTraits = selected ? [.button, .selected] : .button
        }
    }
}

// MARK: - QR 타입별 대표 색 (타일 아이콘 배지)

extension CreateType {
    var dsTint: UIColor {
        switch self {
        case .url, .other: return UIColor(hex: "4F5BD5") ?? DS.Color.brand
        case .wifi: return UIColor(hex: "0EA5B7") ?? .systemTeal
        case .contact: return UIColor(hex: "2FB36B") ?? .systemGreen
        case .email: return UIColor(hex: "F59E0B") ?? .systemOrange
        case .phone: return UIColor(hex: "10B981") ?? .systemMint
        case .sms: return UIColor(hex: "8B5CF6") ?? .systemPurple
        case .geo: return UIColor(hex: "EF4444") ?? .systemRed
        case .calendar: return UIColor(hex: "EC4899") ?? .systemPink
        case .instagram: return UIColor(hex: "D946A8") ?? .systemPink
        case .youtube: return UIColor(hex: "E11D2E") ?? .systemRed
        case .tiktok:
            return UIColor { $0.userInterfaceStyle == .dark ? (UIColor(hex: "6B7280") ?? .gray) : (UIColor(hex: "1F2937") ?? .darkGray) }
        case .card, .menu: return UIColor(hex: "64748B") ?? .systemGray
        }
    }
}
