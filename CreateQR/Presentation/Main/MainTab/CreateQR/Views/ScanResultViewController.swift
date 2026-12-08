//
//  ScanResultViewController.swift
//  CreateQR
//
//  스캔한 QR 내용을 보여주는 바텀 시트. 종류 배지, 내용, 복사/열기/저장/공유 버튼.
//

import UIKit
import SnapKit

final class ScanResultViewController: UIViewController {

    private let content: String
    var onSave: (() -> Void)?
    var onClose: (() -> Void)?
    /// 이미 저장된 QR을 읽을 때는 저장 버튼을 숨긴다.
    var showsSave = true

    private enum Kind {
        case link(URL), phone(URL), mail(URL), sms(URL), map(URL), wifi, text

        var title: String {
            switch self {
            case .link: return NSLocalizedString("Link", comment: "")
            case .phone: return NSLocalizedString("Phone", comment: "")
            case .mail: return "Email"
            case .sms: return "SMS"
            case .map: return NSLocalizedString("Map", comment: "")
            case .wifi: return "Wi-Fi"
            case .text: return NSLocalizedString("Text", comment: "")
            }
        }
        var symbol: String {
            switch self {
            case .link: return "link"
            case .phone: return "phone.fill"
            case .mail: return "envelope.fill"
            case .sms: return "message.fill"
            case .map: return "mappin.and.ellipse"
            case .wifi: return "wifi"
            case .text: return "text.alignleft"
            }
        }
        var tint: UIColor {
            switch self {
            case .link, .text: return CreateType.url.dsTint
            case .phone: return CreateType.phone.dsTint
            case .mail: return CreateType.email.dsTint
            case .sms: return CreateType.sms.dsTint
            case .map: return CreateType.geo.dsTint
            case .wifi: return CreateType.wifi.dsTint
            }
        }
        var openURL: URL? {
            switch self {
            case .link(let u), .phone(let u), .mail(let u), .sms(let u), .map(let u): return u
            default: return nil
            }
        }
    }

    private lazy var kind: Kind = {
        let t = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = t.lowercased()
        if lower.hasPrefix("wifi:") { return .wifi }
        guard let url = URL(string: t) else { return .text }
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") { return .link(url) }
        if lower.hasPrefix("tel:") { return .phone(url) }
        if lower.hasPrefix("mailto:") { return .mail(url) }
        if lower.hasPrefix("sms:") || lower.hasPrefix("smsto:") { return .sms(url) }
        if lower.hasPrefix("geo:") { return .map(url) }
        return .text
    }()

    /// Wi-Fi QR은 "WIFI:T:WPA;S:이름;P:비번;;" 형태라 읽기 쉽게 풀어서 보여준다.
    private var wifiFields: (name: String, security: String, password: String)? {
        guard case .wifi = kind else { return nil }
        var name = "", security = "", password = ""
        let body = String(content.dropFirst(5))
        var current = "", parts: [String] = [], escaped = false
        for ch in body {
            if escaped { current.append(ch); escaped = false }
            else if ch == "\\" { escaped = true }
            else if ch == ";" { parts.append(current); current = "" }
            else { current.append(ch) }
        }
        for part in parts {
            if part.hasPrefix("S:") { name = String(part.dropFirst(2)) }
            else if part.hasPrefix("T:") { security = String(part.dropFirst(2)) }
            else if part.hasPrefix("P:") { password = String(part.dropFirst(2)) }
        }
        return (name, security, password)
    }

    private var displayText: String {
        guard let w = wifiFields else { return content }
        var lines = [NSLocalizedString("Network", comment: "") + ": " + w.name]
        if !w.security.isEmpty { lines.append(NSLocalizedString("Security", comment: "") + ": " + w.security) }
        if !w.password.isEmpty { lines.append(NSLocalizedString("Password", comment: "") + ": " + w.password) }
        return lines.joined(separator: "\n")
    }

    /// 복사 버튼이 복사할 값. Wi-Fi는 비밀번호, 나머지는 원문.
    private var copyText: String {
        if let w = wifiFields, !w.password.isEmpty { return w.password }
        return content
    }

    init(content: String) {
        self.content = content
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DS.Color.background

        let badge = UIView()
        badge.backgroundColor = kind.tint.withAlphaComponent(0.14)
        badge.layer.cornerRadius = 22
        badge.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(systemName: kind.symbol))
        icon.tintColor = kind.tint
        badge.addSubview(icon)
        icon.snp.makeConstraints { $0.center.equalToSuperview() }
        badge.snp.makeConstraints { $0.width.height.equalTo(44) }

        let caption = UILabel()
        caption.text = NSLocalizedString("Scan Result", comment: "")
        caption.font = DS.Font.rounded(.footnote)
        caption.textColor = DS.Color.textSecondary
        let name = UILabel()
        name.text = kind.title
        name.font = DS.Font.rounded(.title3, weight: .bold)
        name.textColor = DS.Color.textPrimary
        let titles = UIStackView(arrangedSubviews: [caption, name])
        titles.axis = .vertical
        let header = UIStackView(arrangedSubviews: [badge, titles])
        header.spacing = DS.Spacing.m
        header.alignment = .center

        let card = UIView()
        card.backgroundColor = DS.Color.surface
        card.layer.cornerRadius = DS.Radius.l
        card.layer.cornerCurve = .continuous
        let text = UITextView()
        text.text = displayText
        text.isEditable = false
        text.backgroundColor = .clear
        text.font = DS.Font.rounded(.body)
        text.textColor = DS.Color.textPrimary
        text.textContainerInset = UIEdgeInsets(top: 14, left: 10, bottom: 14, right: 10)
        card.addSubview(text)
        text.snp.makeConstraints { $0.edges.equalToSuperview() }
        let fitWidth = UIScreen.main.bounds.width - DS.Spacing.xl * 2 - 20
        let fitHeight = text.sizeThatFits(CGSize(width: fitWidth, height: .greatestFiniteMagnitude)).height
        card.snp.makeConstraints { $0.height.equalTo(min(240, max(70, fitHeight))) }

        var primary: UIButton?
        if let url = kind.openURL {
            let b = makeButton(NSLocalizedString("Open", comment: ""), symbol: "arrow.up.forward.app", style: .filled)
            b.addAction(UIAction { [weak self] _ in
                self?.dismiss(animated: true) { self?.onClose?(); UIApplication.shared.open(url) }
            }, for: .touchUpInside)
            primary = b
        }
        let copy = makeButton(NSLocalizedString("Copy", comment: ""), symbol: "doc.on.doc", style: .tinted)
        copy.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            UIPasteboard.general.string = self.copyText
            self.showDSToast(NSLocalizedString("Copied", comment: ""), symbol: "doc.on.doc.fill")
        }, for: .touchUpInside)
        let save = makeButton(NSLocalizedString("Save", comment: ""), symbol: "heart", style: .tinted)
        save.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.onSave?()
            self.dismiss(animated: true) { self.onClose?() }
            DS.Haptic.success()
        }, for: .touchUpInside)
        let share = makeButton(NSLocalizedString("Share", comment: ""), symbol: "square.and.arrow.up", style: .tinted)
        share.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let vc = UIActivityViewController(activityItems: [self.content], applicationActivities: nil)
            vc.popoverPresentationController?.sourceView = share
            self.present(vc, animated: true)
        }, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: showsSave ? [copy, save, share] : [copy, share])
        row.distribution = .fillEqually
        if traitCollection.preferredContentSizeCategory.isAccessibilityCategory { row.axis = .vertical }
        row.spacing = DS.Spacing.s

        let stack = UIStackView(arrangedSubviews: [header, card] + (primary.map { [$0] } ?? []) + [row])
        stack.axis = .vertical
        stack.spacing = DS.Spacing.l
        view.addSubview(stack)
        stack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(DS.Spacing.xl)
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl)
            $0.bottom.lessThanOrEqualTo(view.safeAreaLayoutGuide).inset(DS.Spacing.l)
        }

        if let sheet = sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed { onClose?() }
    }

    private func makeButton(_ title: String, symbol: String, style: DS.ButtonKind) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setImage(UIImage(systemName: symbol), for: .normal)
        b.applyDSStyle(style)
        b.configuration?.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        b.snp.makeConstraints { $0.height.greaterThanOrEqualTo(48) }
        return b
    }
}
