//
//  MyQRTableViewCell.swift
//  CreateQR
//
//  Created by 김미진 on 11/13/24.
//

import UIKit
import SnapKit

class MyQRTableViewCell: UITableViewCell {
    
    @IBOutlet weak var backView: UIView!
    @IBOutlet weak var timeLB: UILabel!
    @IBOutlet weak var titleLB: UILabel!
    @IBOutlet weak var subtitleLB: UILabel!
    @IBOutlet weak var qrImg: UIImageView!
    static var id: String {
        return NSStringFromClass(Self.self).components(separatedBy: ".").last!
    }
    
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
        self.selectionStyle = .none
        // Configure the view for the selected state
    }
    
    func fill(
        with item: QRItem
    ) {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        backView.layer.cornerRadius = DS.Radius.l
        backView.layer.cornerCurve = .continuous
        backView.backgroundColor = DS.Color.surface
        titleLB.font = DS.Font.rounded(.headline, weight: .semibold)
        titleLB.textColor = DS.Color.textPrimary
        subtitleLB.font = DS.Font.rounded(.footnote)
        subtitleLB.textColor = DS.Color.textSecondary
        timeLB.font = DS.Font.rounded(.caption2)
        timeLB.textColor = DS.Color.textSecondary
        qrImg.backgroundColor = .white
        qrImg.layer.cornerRadius = DS.Radius.s
        qrImg.layer.cornerCurve = .continuous
        qrImg.clipsToBounds = true
        self.titleLB.text = item.isPinned ? "★ \(item.title)" : item.title
        applyTypeBadge(item.qrType)
        self.timeLB.text = TimestampProvider().getFormattedDate(item.createdAt)
        let originText = item.qrType == .other ? NSLocalizedString("Saved by Scan", comment: "Saved by Scan") : NSLocalizedString("App Created", comment: "App Created")
        self.subtitleLB.text = item.isPinned ? "\(NSLocalizedString("Pinned", comment: "Pinned")) • \(originText)" : originText
        if let imgdata = item.qrImageData, let img = UIImage(data: imgdata) {
            self.qrImg.image = img
        }else {
            self.qrImg.image = UIImage(systemName: "exclamationmark.octagon.fill")
        }
        
    }

    private let typeBadge = UILabel()

    /// 제목 위에 종류(URL, Wifi …)를 색 알약으로 보여준다.
    private func applyTypeBadge(_ type: CreateType) {
        if typeBadge.superview == nil {
            typeBadge.font = DS.Font.rounded(.caption2, weight: .bold)
            typeBadge.textAlignment = .center
            typeBadge.layer.cornerRadius = 9
            typeBadge.layer.cornerCurve = .continuous
            typeBadge.clipsToBounds = true
            backView.addSubview(typeBadge)
            typeBadge.snp.makeConstraints {
                $0.trailing.equalToSuperview().inset(12)
                $0.top.equalToSuperview().inset(10)
                $0.height.equalTo(18)
            }
        }
        let tint = type.dsTint
        typeBadge.textColor = tint
        typeBadge.backgroundColor = tint.withAlphaComponent(0.14)
        typeBadge.text = "  " + type.badgeName + "  "
        typeBadge.isHidden = type == .other
    }
}

extension CreateType {
    var badgeName: String {
        switch self {
        case .url, .other: return "URL"
        case .wifi: return "Wi-Fi"
        case .contact: return NSLocalizedString("Contact", comment: "")
        case .email: return "Email"
        case .phone: return "Phone"
        case .sms: return "SMS"
        case .geo: return "Map"
        case .calendar: return NSLocalizedString("Calendar", comment: "")
        case .instagram: return "Instagram"
        case .youtube: return "YouTube"
        case .tiktok: return "TikTok"
        case .card: return "Card"
        case .menu: return "Menu"
        }
    }
}
