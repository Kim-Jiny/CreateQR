//
//  QRTypeCollectionViewCell.swift
//  CreateQR
//
//  Created by 김미진 on 11/8/24.
//

import UIKit

class QRTypeCollectionViewCell: UICollectionViewCell {

    @IBOutlet weak var typeImg: UIImageView!
    @IBOutlet weak var typeLB: UILabel!

    static var id: String {
        return NSStringFromClass(Self.self).components(separatedBy: ".").last!
    }
    private var viewModel: QRTypeItemViewModel!

    func fill(
        with viewModel: QRTypeItemViewModel
    ) {
        self.viewModel = viewModel
        self.typeImg.image = viewModel.titleImage
        self.typeLB.text = viewModel.title
        typeLB.font = DS.Font.rounded(.footnote, weight: .semibold)
        typeLB.adjustsFontSizeToFitWidth = true
        typeLB.minimumScaleFactor = 0.8
        layer.cornerRadius = DS.Radius.l
        layer.cornerCurve = .continuous
        setSelectedAppearance(isSelected)
    }

    override var isSelected: Bool {
        didSet { setSelectedAppearance(isSelected) }
    }

    /// 선택: 브랜드색 채움 + 흰 아이콘/글자, 미선택: 카드색 + 브랜드 아이콘
    func setSelectedAppearance(_ selected: Bool) {
        UIView.animate(withDuration: 0.18) {
            self.backgroundColor = selected ? DS.Color.brand : DS.Color.surface
            self.typeImg.tintColor = selected ? DS.Color.onBrand : DS.Color.brand
            self.typeLB.textColor = selected ? DS.Color.onBrand : DS.Color.textSecondary
        }
        if selected { DS.Haptic.select() }
    }

    override func preferredLayoutAttributesFitting(_ layoutAttributes: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
        let attributes = super.preferredLayoutAttributesFitting(layoutAttributes)

        // 텍스트 너비 계산
        let labelWidth = typeLB.intrinsicContentSize.width + 24 // 좌우 패딩 12 * 2
        let imageWidth: CGFloat = 40 + 6 // 이미지 40 + 좌우 패딩 3 * 2

        // 최소 너비는 이미지 기준, 텍스트가 길면 텍스트 기준
        let minWidth = max(labelWidth, imageWidth)

        attributes.size = CGSize(width: minWidth, height: 71)
        return attributes
    }
}
