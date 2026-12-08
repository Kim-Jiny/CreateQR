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
        self.timeLB.text = TimestampProvider().getFormattedDate(item.createdAt)
        let originText = item.qrType == .other ? NSLocalizedString("Saved by Scan", comment: "Saved by Scan") : NSLocalizedString("App Created", comment: "App Created")
        let plain = item.isPinned ? "\(NSLocalizedString("Pinned", comment: "Pinned")) • \(originText)" : originText
        if item.qrType == .other {
            self.subtitleLB.text = plain
        } else {
            // 종류를 색 글자로 앞에 붙인다(예: "Wi-Fi · 앱에서 생성됨")
            let text = NSMutableAttributedString(string: item.qrType.badgeName, attributes: [.foregroundColor: item.qrType.dsTint, .font: DS.Font.rounded(.footnote, weight: .bold)])
            text.append(NSAttributedString(string: " · " + plain, attributes: [.foregroundColor: DS.Color.textSecondary, .font: DS.Font.rounded(.footnote)]))
            self.subtitleLB.attributedText = text
        }
        if let imgdata = item.qrImageData, let img = UIImage(data: imgdata) {
            self.qrImg.image = img
        }else {
            self.qrImg.image = UIImage(systemName: "exclamationmark.octagon.fill")
        }
        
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
