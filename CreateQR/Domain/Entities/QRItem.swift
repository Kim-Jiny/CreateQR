//
//  QRItem.swift
//  CreateQR
//
//  Created by 김미진 on 11/13/24.
//

import Foundation
import UIKit

enum LogoStyle: Codable {
    case circle, square
}

struct QRItem: Equatable, Codable {
    typealias Identifier = String
    let id: Identifier
    var title: String
    let qrImageData: Data?
    let createdAt: TimeInterval
    let qrType: CreateType
    let qrData: String
    
    let qrColor: String
    let backColor: String
    let logo: Data?
    var logoStyle: LogoStyle
    var isPinned: Bool
    /// Name of the folder this item belongs to. `nil` = uncategorized.
    var folderName: String?
    /// 모양 수정을 위해 생성 당시의 스타일 설정도 함께 보관한다 (없으면 단색/보통).
    var gradientEndColor: String?
    var gradientDirectionRaw: Int?
    var correctionLevelRaw: String?

    // 직접 디코딩 구현
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = (try? container.decode(String.self, forKey: .id)) ?? UUID().uuidString
        title = (try? container.decode(String.self, forKey: .title)) ?? ""
        qrImageData = try? container.decode(Data.self, forKey: .qrImageData)
        createdAt = (try? container.decode(TimeInterval.self, forKey: .createdAt)) ?? 0.0
        qrType = (try? container.decode(CreateType.self, forKey: .qrType)) ?? .url
        qrData = (try? container.decode(String.self, forKey: .qrData)) ?? ""
        qrColor = (try? container.decode(String.self, forKey: .qrColor)) ?? ""
        backColor = (try? container.decode(String.self, forKey: .backColor)) ?? ""
        logo = try? container.decode(Data.self, forKey: .logo)
        logoStyle = (try? container.decode(LogoStyle.self, forKey: .logoStyle)) ?? .square
        isPinned = (try? container.decode(Bool.self, forKey: .isPinned)) ?? false
        folderName = try? container.decode(String.self, forKey: .folderName)
        gradientEndColor = try? container.decode(String.self, forKey: .gradientEndColor)
        gradientDirectionRaw = try? container.decode(Int.self, forKey: .gradientDirectionRaw)
        correctionLevelRaw = try? container.decode(String.self, forKey: .correctionLevelRaw)
    }
}

extension QRItem {
    init(
        id: Identifier,
        title: String,
        qrImageData: Data?,
        createdAt: TimeInterval,
        qrType: CreateType,
        qrData: String,
        qrColor: String,
        backColor: String,
        logo: Data?,
        logoStyle: LogoStyle,
        isPinned: Bool = false,
        folderName: String? = nil,
        gradientEndColor: String? = nil,
        gradientDirectionRaw: Int? = nil,
        correctionLevelRaw: String? = nil
    ) {
        self.id = id
        self.title = title
        self.qrImageData = qrImageData
        self.createdAt = createdAt
        self.qrType = qrType
        self.qrData = qrData
        self.qrColor = qrColor
        self.backColor = backColor
        self.logo = logo
        self.logoStyle = logoStyle
        self.isPinned = isPinned
        self.folderName = folderName
        self.gradientEndColor = gradientEndColor
        self.gradientDirectionRaw = gradientDirectionRaw
        self.correctionLevelRaw = correctionLevelRaw
    }

    /// 저장된 그라데이션 (시작 색은 qrColor)
    var gradient: QRGradient? {
        guard let end = gradientEndColor.flatMap({ UIColor(hex: $0) }) else { return nil }
        return QRGradient(start: UIColor(hex: qrColor) ?? .black,
                          end: end,
                          direction: QRGradientDirection(rawValue: gradientDirectionRaw ?? 0) ?? .diagonalDown)
    }

    var correctionLevel: QRCorrectionLevel {
        correctionLevelRaw.flatMap(QRCorrectionLevel.init(rawValue:)) ?? .quartile
    }

    init(title: String, qrImageData: Data?, qrType: CreateType, qrData: String, qrColor: String, backColor: String, logo: Data?, logoStyle: LogoStyle) {
        self.init(
            id: UUID().uuidString,
            title: title,
            qrImageData: qrImageData,
            createdAt: TimestampProvider().getCurrentTimestamp(),
            qrType: qrType,
            qrData: qrData,
            qrColor: qrColor,
            backColor: backColor,
            logo: logo,
            logoStyle: logoStyle,
            isPinned: false,
            folderName: nil
        )
    }
}

// MARK: - 제목 자동 생성

extension QRItem {
    /// 제목을 입력하지 않았을 때 QR 내용에서 유추할 수 있는 제목을 만든다.
    /// URL → 도메인, Wi-Fi → 네트워크 이름, 연락처/일정 → 이름/제목, 그 외 텍스트 → 앞부분.
    static func suggestedTitle(for raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return NSLocalizedString("Untitled", comment: "Untitled") }
        let upper = text.uppercased()

        func value(of prefix: String, in text: String) -> String? {
            for line in text.components(separatedBy: .newlines) where line.uppercased().hasPrefix(prefix) {
                let v = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
                if !v.isEmpty { return v }
            }
            return nil
        }

        if upper.hasPrefix("WIFI:") {
            // WIFI:T:WPA;S:name;P:pw;;  (S 값의 \; 이스케이프는 단순 처리)
            for part in text.dropFirst(5).split(separator: ";") where part.uppercased().hasPrefix("S:") {
                let name = String(part.dropFirst(2))
                if !name.isEmpty { return "Wi-Fi · " + name }
            }
            return "Wi-Fi"
        }
        if upper.hasPrefix("BEGIN:VCARD"), let name = value(of: "FN:", in: text) { return shorten(name) }
        if upper.hasPrefix("BEGIN:"), let summary = value(of: "SUMMARY:", in: text) { return shorten(summary) }
        for scheme in ["MAILTO:", "TEL:", "SMSTO:", "SMS:"] where upper.hasPrefix(scheme) {
            let body = String(text.dropFirst(scheme.count))
            let head = body.split(whereSeparator: { "?;:".contains($0) }).first.map(String.init) ?? body
            if !head.isEmpty { return shorten(head) }
        }
        if upper.hasPrefix("MATMSG:"), let to = value(of: "TO:", in: text.replacingOccurrences(of: ";", with: "\n")) {
            return shorten(to)
        }
        if upper.hasPrefix("GEO:") { return NSLocalizedString("Map", comment: "") }

        // URL: http(s) 이거나 공백 없는 "domain.tld/..." 형태
        let candidate = upper.hasPrefix("HTTP://") || upper.hasPrefix("HTTPS://") ? text : "https://" + text
        if !text.contains(" "), !text.contains("\n"),
           let host = URLComponents(string: candidate)?.host, host.contains(".") {
            let h = host.lowercased()
            return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
        }

        return shorten(text.components(separatedBy: .newlines).first ?? text)
    }

    private static func shorten(_ s: String, limit: Int = 24) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count > limit ? String(t.prefix(limit)).trimmingCharacters(in: .whitespaces) + "…" : t
    }
}
