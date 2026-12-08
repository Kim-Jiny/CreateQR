//
//  QRShareCardRenderer.swift
//  CreateQR
//
//  공유용 카드 이미지: 그라데이션 배경 + 흰 카드 + QR + 종류/내용 + 앱 이름.
//

import UIKit

enum QRShareCardRenderer {

    static let canvasSize = CGSize(width: 1080, height: 1350)

    /// - Parameters:
    ///   - qrImage: 생성된 QR 이미지
    ///   - typeName: QR 종류 이름 (예: "Wifi")
    ///   - typeIcon: 종류 아이콘
    ///   - tint: 종류 대표 색
    ///   - content: QR에 담긴 원본 문자열 (민감한 값은 표시용으로 가공된다)
    static func render(qrImage: UIImage, typeName: String, typeIcon: UIImage?, tint: UIColor, content: String) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let bounds = CGRect(origin: .zero, size: canvasSize)

            // 배경 그라데이션
            let colors = [UIColor(hex: "4F5BD5")?.cgColor ?? UIColor.systemIndigo.cgColor,
                          UIColor(hex: "8B5CF6")?.cgColor ?? UIColor.systemPurple.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: bounds.maxX, y: bounds.maxY), options: [])
            }

            // 은은한 장식 원
            UIColor.white.withAlphaComponent(0.08).setFill()
            UIBezierPath(ovalIn: CGRect(x: -180, y: -160, width: 560, height: 560)).fill()
            UIBezierPath(ovalIn: CGRect(x: 760, y: 1000, width: 520, height: 520)).fill()

            // 흰 카드 (그림자)
            let card = CGRect(x: 90, y: 150, width: 900, height: 1000)
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 24), blur: 60, color: UIColor.black.withAlphaComponent(0.25).cgColor)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: card, cornerRadius: 72).fill()
            cg.restoreGState()

            // 종류 알약
            let pillFont = UIFont.systemFont(ofSize: 38, weight: .bold)
            let pillText = NSAttributedString(string: typeName, attributes: [.font: pillFont, .foregroundColor: UIColor.white])
            let textSize = pillText.size()
            let iconSize: CGFloat = typeIcon == nil ? 0 : 40
            let gap: CGFloat = typeIcon == nil ? 0 : 14
            let pillWidth = 36 + iconSize + gap + textSize.width + 36
            let pill = CGRect(x: card.midX - pillWidth / 2, y: card.minY + 56, width: pillWidth, height: 80)
            tint.setFill()
            UIBezierPath(roundedRect: pill, cornerRadius: 40).fill()
            var x = pill.minX + 36
            if let icon = typeIcon?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                icon.draw(in: CGRect(x: x, y: pill.midY - iconSize / 2, width: iconSize, height: iconSize))
                x += iconSize + gap
            }
            pillText.draw(at: CGPoint(x: x, y: pill.midY - textSize.height / 2))

            // QR (흰 배경 위 크게)
            let qrSide: CGFloat = 640
            let qrRect = CGRect(x: card.midX - qrSide / 2, y: pill.maxY + 56, width: qrSide, height: qrSide)
            UIColor(white: 0.96, alpha: 1).setFill()
            UIBezierPath(roundedRect: qrRect.insetBy(dx: -28, dy: -28), cornerRadius: 40).fill()
            cg.interpolationQuality = .none
            qrImage.draw(in: qrRect)
            cg.interpolationQuality = .default

            // 내용 텍스트
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            paragraph.lineBreakMode = .byTruncatingMiddle
            let contentAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 40, weight: .semibold),
                .foregroundColor: UIColor(white: 0.15, alpha: 1),
                .paragraphStyle: paragraph
            ]
            let contentRect = CGRect(x: card.minX + 60, y: qrRect.maxY + 70, width: card.width - 120, height: 100)
            (displayText(for: content) as NSString).draw(with: contentRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: contentAttrs, context: nil)

            // 하단 앱 이름
            let appName = (Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String) ?? (Bundle.main.infoDictionary?["CFBundleName"] as? String) ?? "CreateQR"
            let footerPara = NSMutableParagraphStyle()
            footerPara.alignment = .center
            let footer = "\(appName)  ·  " + NSLocalizedString("Scan me", comment: "Share card footer")
            (footer as NSString).draw(in: CGRect(x: 0, y: 1210, width: canvasSize.width, height: 60), withAttributes: [
                .font: UIFont.systemFont(ofSize: 34, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                .paragraphStyle: footerPara
            ])
        }
    }

    /// 카드에 표시할 문구. Wi-Fi 비밀번호 같은 민감 값은 노출하지 않는다.
    static func displayText(for raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.uppercased().hasPrefix("WIFI:") {
            let body = text.dropFirst(5)
            for part in body.split(separator: ";") where part.uppercased().hasPrefix("S:") {
                return "Wi-Fi · " + part.dropFirst(2)
            }
            return "Wi-Fi"
        }
        if text.uppercased().hasPrefix("BEGIN:VCARD") {
            for line in text.components(separatedBy: .newlines) where line.uppercased().hasPrefix("FN:") {
                return String(line.dropFirst(3))
            }
        }
        if text.uppercased().hasPrefix("BEGIN:VEVENT") || text.uppercased().hasPrefix("BEGIN:VCALENDAR") {
            for line in text.components(separatedBy: .newlines) where line.uppercased().hasPrefix("SUMMARY:") {
                return String(line.dropFirst(8))
            }
        }
        return text
    }
}
