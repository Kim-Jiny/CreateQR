//
//  QRDetailView.swift
//  CreateQR
//
//  Created by 김미진 on 11/13/24.
//

import UIKit
protocol QRDetailDelegate: AnyObject {
    func saveImage()
    func shareImage()
    
    func backTab()
    func changeQRData(_ data: QRItem)
    func removeData(_ data: QRItem)
    func readData(_ data: QRItem)
    func editStyle(_ data: QRItem)
}

class QRDetailView: UIView {
    weak var delegate: QRDetailDelegate?
    var data: QRItem? = nil
    
    @IBOutlet weak var backView: UIView!
    @IBOutlet weak var qrImg: UIImageView!
    @IBOutlet weak var timeLB: UILabel!
    @IBOutlet weak var titleTextView: UITextField!
    @IBOutlet weak var saveBtn: UIButton!
    @IBOutlet weak var shareBtn: UIButton!
    @IBOutlet weak var removeBtn: UIButton!
    @IBOutlet weak var readBtn: UIButton!
    @IBOutlet weak var backDarkView: UIView!
    private let styleBtn = UIButton(type: .system)
    // MARK: - Initialization
    override init(frame: CGRect) {
        super.init(frame: frame)
        viewInit()
    }
    
    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        viewInit()
    }

    func viewInit() {
        // XIB 로드
        let nib = UINib(nibName: String(describing: Self.self), bundle: Bundle(for: type(of: self)))
        guard let loadedView = nib.instantiate(withOwner: self, options: nil).first as? UIView else {
            return
        }
        
        // XIB에서 로드된 뷰를 현재 뷰에 추가
        loadedView.frame = self.bounds
        loadedView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(loadedView)
        
        backView.layer.cornerRadius = DS.Radius.xl
        backView.layer.cornerCurve = .continuous
        backView.backgroundColor = DS.Color.surface

        saveBtn.setTitle(NSLocalizedString("Save", comment:"Save"), for: .normal)
        saveBtn.applyDSStyle(.tinted)
        shareBtn.setTitle(NSLocalizedString("Share", comment:"Share"), for: .normal)
        shareBtn.applyDSStyle(.tinted)
        readBtn.setTitle(NSLocalizedString("Read QR", comment:"Read QR"), for: .normal)
        readBtn.applyDSStyle(.filled)
        removeBtn.setTitle(NSLocalizedString("Remove", comment:"Remove"), for: .normal)
        removeBtn.applyDSStyle(.tinted)
        removeBtn.configuration?.baseForegroundColor = DS.Color.danger
        removeBtn.configuration?.baseBackgroundColor = DS.Color.danger.withAlphaComponent(0.12)

        // 모양 수정 버튼: 두 번째 버튼 줄 아래에 한 줄 추가
        styleBtn.setTitle(NSLocalizedString("Edit Style", comment: ""), for: .normal)
        styleBtn.setImage(UIImage(systemName: "paintpalette"), for: .normal)
        styleBtn.applyDSStyle(.tinted)
        styleBtn.addTarget(self, action: #selector(styleTapped), for: .touchUpInside)
        if let row = readBtn.superview {
            backView.addSubview(styleBtn)
            styleBtn.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                styleBtn.topAnchor.constraint(equalTo: row.bottomAnchor, constant: 10),
                styleBtn.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                styleBtn.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                styleBtn.heightAnchor.constraint(equalToConstant: 40)
            ])
        }

        qrImg.layer.borderWidth = 0
        qrImg.backgroundColor = .white
        qrImg.layer.cornerRadius = DS.Radius.m
        qrImg.layer.cornerCurve = .continuous
        qrImg.clipsToBounds = true

        titleTextView.borderStyle = .none
        titleTextView.backgroundColor = DS.Color.background
        titleTextView.layer.cornerRadius = DS.Radius.s
        titleTextView.layer.cornerCurve = .continuous
        titleTextView.textAlignment = .center
        titleTextView.clearButtonMode = .whileEditing
        titleTextView.font = DS.Font.headline
        titleTextView.textColor = DS.Color.textPrimary
        timeLB.font = DS.Font.rounded(.footnote)
        timeLB.textColor = DS.Color.textSecondary

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(backDarkViewTapped))
        backDarkView.isUserInteractionEnabled = true // 터치 이벤트를 받을 수 있게 설정
        backDarkView.addGestureRecognizer(tapGesture)
        
        titleTextView.delegate = self
    }
    
    func fill(
        with item: QRItem
    ) {
        self.data = item
        self.titleTextView.text = item.isPinned ? "★ \(item.title)" : item.title
        let qrCreateType = item.qrType == .other ? NSLocalizedString("Scanned", comment: "Scanned") :  NSLocalizedString("Created", comment: "Created")
        self.timeLB.text = "\(TimestampProvider().getFormattedDate(item.createdAt)) \(qrCreateType)"
        if let imgdata = item.qrImageData, let img = UIImage(data: imgdata) {
            self.qrImg.image = img
        }else {
            self.qrImg.image = UIImage(systemName: "exclamationmark.octagon.fill")
        }
    }
    
    @IBAction func saveBtn(_ sender: Any) {
        self.delegate?.saveImage()
    }
    
    @IBAction func shareBtn(_ sender: Any) {
        self.delegate?.shareImage()
    }
    
    @IBAction func readBtn(_ sender: Any) {
        if let data = self.data {
            self.delegate?.readData(data)
        }
    }
    
    @objc private func styleTapped() {
        if let data = self.data {
            self.delegate?.editStyle(data)
        }
    }

    @IBAction func removeBtn(_ sender: Any) {
        if let data = self.data {
            self.delegate?.removeData(data)
        }
    }
    
    @objc private func backDarkViewTapped() {
        self.delegate?.backTab()
    }
}


extension QRDetailView: UITextFieldDelegate {
    func textFieldDidEndEditing(_ textField: UITextField) {
        if var data = self.data {
            let trimmedTitle = (textField.text ?? "")
                .replacingOccurrences(of: "★ ", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let finalizedTitle = trimmedTitle.isEmpty
                ? QRItem.suggestedTitle(for: data.qrData)
                : trimmedTitle
            data.title = finalizedTitle
            self.data = data
            textField.text = data.isPinned ? "★ \(finalizedTitle)" : finalizedTitle
            self.delegate?.changeQRData(data)
        }
    }
    
    func textFieldDidBeginEditing(_ textField: UITextField) {
        textField.text = textField.text?.replacingOccurrences(of: "★ ", with: "")
        if textField.text?.trimmingCharacters(in: .whitespacesAndNewlines) == NSLocalizedString("Untitled", comment: "Untitled") {
            textField.text = ""
        }
    }
}
