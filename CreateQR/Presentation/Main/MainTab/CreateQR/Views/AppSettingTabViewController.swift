//
//  MyHistoryTabViewController.swift
//  CreateQR
//
//  Created by 김미진 on 10/11/24.
//

import Foundation
import UIKit
import MessageUI
import SnapKit

class AppSettingTabViewController: UIViewController, StoryboardInstantiable, MFMailComposeViewControllerDelegate {

    var viewModel: MainViewModel?

    // 스토리보드 연결 유지용(KVC 크래시 방지). 화면은 코드로 구성하므로 사용하지 않는다.
    @IBOutlet weak var appUpdateView: UIView!
    @IBOutlet weak var appUpdateBtn: UIButton!
    @IBOutlet weak var nowAppVersion: UILabel!
    @IBOutlet weak var newAppVersion: UILabel!
    @IBOutlet weak var safeAreaTopConstraints: NSLayoutConstraint!
    @IBOutlet weak var contactUsLB: UILabel!

    private enum StoreStatus { case unknown, latest, updateAvailable(String) }

    private var storeStatus: StoreStatus = .unknown
    private let statusIcon = UIImageView()
    private let statusLabel = UILabel()
    private let updateButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        loadStoreVersion()
    }

    private func buildUI() {
        // 스토리보드에 있던 기존 뷰를 걷어내고 코드로 새로 구성
        view.subviews.forEach { $0.removeFromSuperview() }
        view.backgroundColor = DS.Color.background

        let header = DSTitleHeaderView(title: NSLocalizedString("Settings", comment: "Settings"))
        view.addSubview(header)
        header.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide)
            $0.leading.trailing.equalToSuperview()
        }

        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = true
        view.addSubview(scroll)
        scroll.snp.makeConstraints {
            $0.top.equalTo(header.snp.bottom)
            $0.leading.trailing.bottom.equalToSuperview()
        }
        let stack = UIStackView(arrangedSubviews: [makeHeroCard(), makeContactRow()])
        stack.axis = .vertical
        stack.spacing = DS.Spacing.l
        scroll.addSubview(stack)
        stack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(DS.Spacing.s)
            $0.bottom.equalToSuperview().inset(DS.Spacing.xxl)
            $0.leading.trailing.equalTo(view).inset(DS.Spacing.xl - 4)
        }
        refreshStatus()
    }

    private func makeHeroCard() -> UIView {
        let card = GradientView(colors: [DS.Color.brand, UIColor(hex: "7C5CE6") ?? DS.Color.brand])
        card.layer.cornerRadius = DS.Radius.xl
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true

        let iconBox = UIView()
        iconBox.backgroundColor = UIColor.white.withAlphaComponent(0.2)
        iconBox.layer.cornerRadius = 18
        iconBox.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(systemName: "qrcode"))
        icon.tintColor = .white
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)
        iconBox.addSubview(icon)
        icon.snp.makeConstraints { $0.center.equalToSuperview() }
        iconBox.snp.makeConstraints { $0.width.height.equalTo(60) }

        let name = UILabel()
        name.text = (Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String) ?? (Bundle.main.infoDictionary?["CFBundleName"] as? String) ?? ""
        name.font = DS.Font.rounded(.title2, weight: .bold)
        name.textColor = .white
        let version = UILabel()
        version.text = String(format: NSLocalizedString("Current Version: %@", comment: ""), getNowVer() ?? "")
        version.font = DS.Font.rounded(.subheadline)
        version.textColor = UIColor.white.withAlphaComponent(0.85)
        let texts = UIStackView(arrangedSubviews: [name, version])
        texts.axis = .vertical
        texts.spacing = 2
        let top = UIStackView(arrangedSubviews: [iconBox, texts])
        top.spacing = DS.Spacing.l
        top.alignment = .center

        let chip = UIView()
        chip.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        chip.layer.cornerRadius = 16
        chip.layer.cornerCurve = .continuous
        statusIcon.tintColor = .white
        statusIcon.setContentHuggingPriority(.required, for: .horizontal)
        statusLabel.font = DS.Font.rounded(.footnote, weight: .semibold)
        statusLabel.textColor = .white
        let chipStack = UIStackView(arrangedSubviews: [statusIcon, statusLabel])
        chipStack.spacing = 6
        chipStack.alignment = .center
        chip.addSubview(chipStack)
        chipStack.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)) }

        var cfg = UIButton.Configuration.filled()
        cfg.title = NSLocalizedString("Update to the Latest Version", comment: "")
        cfg.baseBackgroundColor = .white
        cfg.baseForegroundColor = DS.Color.brand
        cfg.cornerStyle = .capsule
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        updateButton.configuration = cfg
        updateButton.addTarget(self, action: #selector(updateTapped), for: .touchUpInside)

        let chipRow = UIStackView(arrangedSubviews: [chip, UIView()])
        let content = UIStackView(arrangedSubviews: [top, chipRow, updateButton])
        content.axis = .vertical
        content.spacing = DS.Spacing.l
        content.alignment = .fill
        card.addSubview(content)
        content.snp.makeConstraints { $0.edges.equalToSuperview().inset(DS.Spacing.xl) }
        return card
    }

    private func makeContactRow() -> UIView {
        let row = UIControl()
        row.backgroundColor = DS.Color.surface
        row.layer.cornerRadius = DS.Radius.l
        row.layer.cornerCurve = .continuous
        row.addTarget(self, action: #selector(contactTapped), for: .touchUpInside)

        let badge = UIView()
        badge.backgroundColor = DS.Color.brandSoft
        badge.layer.cornerRadius = 12
        badge.layer.cornerCurve = .continuous
        badge.isUserInteractionEnabled = false
        let icon = UIImageView(image: UIImage(systemName: "envelope.fill"))
        icon.tintColor = DS.Color.brand
        badge.addSubview(icon)
        icon.snp.makeConstraints { $0.center.equalToSuperview() }
        badge.snp.makeConstraints { $0.width.height.equalTo(40) }

        let label = UILabel()
        label.text = NSLocalizedString("Contact Us", comment: "Contact Us")
        label.font = DS.Font.rounded(.body, weight: .semibold)
        label.textColor = DS.Color.textPrimary
        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.tintColor = DS.Color.textSecondary
        chevron.setContentHuggingPriority(.required, for: .horizontal)

        let h = UIStackView(arrangedSubviews: [badge, label, chevron])
        h.spacing = DS.Spacing.m
        h.alignment = .center
        h.isUserInteractionEnabled = false
        row.addSubview(h)
        h.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)) }
        return row
    }

    private func refreshStatus() {
        switch storeStatus {
        case .updateAvailable(let version):
            statusIcon.image = UIImage(systemName: "arrow.down.circle.fill")
            statusLabel.text = String(format: NSLocalizedString("Latest version on store: %@", comment: ""), version)
            updateButton.isHidden = false
        case .latest:
            statusIcon.image = UIImage(systemName: "checkmark.seal.fill")
            statusLabel.text = NSLocalizedString("This is the latest version.", comment: "")
            updateButton.isHidden = true
        case .unknown:
            statusIcon.image = nil
            statusLabel.text = " "
            updateButton.isHidden = true
        }
    }

    @objc private func updateTapped() { appUpdateBtn(self) }
    @objc private func contactTapped() { sendDeveloper(self) }

    private func loadStoreVersion() {
        guard let nowVersion = getNowVer() else { return }
        viewModel?.loadLatestVersion(completion: { [weak self] version in
            DispatchQueue.main.async {
                if let version = version, nowVersion.compare(version, options: .numeric) == .orderedAscending {
                    self?.storeStatus = .updateAvailable(version)
                } else {
                    self?.storeStatus = .latest
                }
                self?.refreshStatus()
            }
        })
    }

    private func getNowVer() -> String? {
        if let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            return appVersion
        }
        return nil
    }
    
    @IBAction func appUpdateBtn(_ sender: Any) {
        if let url = URL(string: "https://apps.apple.com/app/id\(NSLocalizedString("appid", comment: "Appid"))") {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
    @IBAction func sendDeveloper(_ sender: Any) {
        
        // 이메일 지원 확인
        guard MFMailComposeViewController.canSendMail() else {
            self.showAlert(title: NSLocalizedString("Error", comment: ""), message: NSLocalizedString("Unable to send email.", comment: ""))
            return
        }
        
        // 메일 작성 창 설정
        let mailComposeVC = MFMailComposeViewController()
        mailComposeVC.mailComposeDelegate = self
        mailComposeVC.setToRecipients(["kjinyz@naver.com"]) // 수신인 설정
        mailComposeVC.setSubject(NSLocalizedString("[QR Controller] App Inquiry", comment: "")) // 메일 제목
        mailComposeVC.setMessageBody(NSLocalizedString("Please write your inquiry regarding the app.", comment: ""), isHTML: false) // 메일 본문
        
        // 메일 작성 창 표시
        present(mailComposeVC, animated: true, completion: nil)
    }
    
    // 메일 전송 후 결과 처리
    func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
        controller.dismiss(animated: true) {switch result {
            case .sent:
                self.showAlert(title: NSLocalizedString("Mail Sent", comment: ""), message: NSLocalizedString("The email was successfully sent.", comment: "메일이 성공적으로 전송되었습니다."))
            case .saved:
                self.showAlert(title: NSLocalizedString("Mail Saved", comment: ""), message: NSLocalizedString("The email has been saved as a draft.", comment: "메일이 임시 저장되었습니다."))
            case .cancelled:
                self.showAlert(title: NSLocalizedString("Mail Canceled", comment: ""), message: NSLocalizedString("The email sending was canceled.", comment: "메일 전송이 취소되었습니다."))
            case .failed:
                self.showAlert(title: NSLocalizedString("Mail Failed", comment: ""), message: NSLocalizedString("Failed to send the email.", comment: "메일 전송에 실패하였습니다."))
            @unknown default:
                self.showAlert(title: NSLocalizedString("Error", comment: ""), message: NSLocalizedString("An unknown error occurred.", comment: "알 수 없는 오류가 발생했습니다."))
            }
        }
    }
    // 알림을 띄우는 메서드
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment:"OK"), style: .default, handler: nil))
        present(alert, animated: true, completion: nil)
    }
}



/// 대각선 그라디언트 배경 뷰
final class GradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    init(colors: [UIColor]) {
        super.init(frame: .zero)
        let g = layer as! CAGradientLayer
        g.colors = colors.map(\.cgColor)
        g.startPoint = CGPoint(x: 0, y: 0)
        g.endPoint = CGPoint(x: 1, y: 1)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
