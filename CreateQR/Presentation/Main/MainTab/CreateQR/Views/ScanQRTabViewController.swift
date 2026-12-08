//
//  ScanQRTabViewController.swift
//  CreateQR
//
//  Created by 김미진 on 11/11/24.
//

import Foundation
import UIKit
import AVFoundation
import Contacts
import ContactsUI
import Vision

class ScanQRTabViewController: UIViewController, StoryboardInstantiable, UIImagePickerControllerDelegate & UINavigationControllerDelegate {
    var viewModel: MainViewModel?
    @IBOutlet weak var cameraView: UIView!
    @IBOutlet weak var bottomView: UIView!
    @IBOutlet weak var photoBtn: UIButton!
    
    private var previewLayer: AVCaptureVideoPreviewLayer?
//    let qrView: QRScanView = QRScanView()
    lazy var dismissBtn: UIButton = {
        let btn = UIButton()
        btn.setImage(UIImage(systemName: "xmark"), for: .normal)
        return btn
    }()
    
    // 카메라 미리보기 뷰
    private let cameraPreviewView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    private var isCameraViewConfigured = false
    private var isScanningActive = false
    
    private lazy var historyBtn: UIButton = {
        let btn = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: "clock.arrow.circlepath")
        config.baseBackgroundColor = UIColor.black.withAlphaComponent(0.5)
        config.baseForegroundColor = .white
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10)
        btn.configuration = config
        btn.addTarget(self, action: #selector(openScanHistory), for: .touchUpInside)
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }()
    private var isHistoryButtonAdded = false

    override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = DS.Color.background
        cameraView.backgroundColor = .black
        setupBindings()
        setupScanOverlay()
        setupHistoryButton()
        // Do any additional setup after loading the view.
    }

    private func setupHistoryButton() {
        guard !isHistoryButtonAdded else { return }
        isHistoryButtonAdded = true
        view.addSubview(historyBtn)
        historyBtn.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide.snp.top).offset(12)
            $0.trailing.equalTo(view.safeAreaLayoutGuide.snp.trailing).inset(16)
            $0.width.height.equalTo(44)
        }
    }

    /// 뷰파인더 프레임 + 안내 문구
    private func setupScanOverlay() {
        let frame = ScanFrameView()
        let hint = UILabel()
        hint.text = NSLocalizedString("Align the QR code within the frame", comment: "")
        hint.font = DS.Font.rounded(.callout, weight: .semibold)
        hint.textColor = .white
        hint.textAlignment = .center
        hint.numberOfLines = 2
        hint.layer.shadowColor = UIColor.black.cgColor
        hint.layer.shadowOpacity = 0.5
        hint.layer.shadowRadius = 4
        hint.layer.shadowOffset = .zero
        cameraView.addSubview(frame)
        cameraView.addSubview(hint)
        frame.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.width.height.equalTo(240)
        }
        hint.snp.makeConstraints {
            $0.top.equalTo(frame.snp.bottom).offset(DS.Spacing.xl)
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl)
        }
    }

    @objc private func openScanHistory() {
        let vc = ScanHistoryViewController()
        vc.viewModel = viewModel
        navigationController?.pushViewController(vc, animated: true)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        print("ScanQRTabViewController viewDidAppear")
        setupView()
        setupCameraView()
        viewModel?.checkCameraPermission()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = cameraPreviewView.bounds
    }
    
    private func setupView() {
        // 카메라 화면이 탭바까지 이어지도록 하단 패널은 투명하게, 버튼은 반투명 캡슐로
        bottomView.backgroundColor = .clear

        photoBtn.setTitle(NSLocalizedString("Scan from Gallery", comment: ""), for: .normal)
        photoBtn.setImage(UIImage(systemName: "photo.on.rectangle"), for: .normal)
        photoBtn.applyDSStyle(.filled)
        var cfg = photoBtn.configuration ?? UIButton.Configuration.filled()
        cfg.baseBackgroundColor = UIColor.white.withAlphaComponent(0.18)
        cfg.baseForegroundColor = .white
        cfg.cornerStyle = .capsule
        cfg.imagePadding = 8
        photoBtn.configuration = cfg
    }
    
    private func setupCameraView() {
        guard !isCameraViewConfigured else {
            previewLayer?.frame = cameraPreviewView.bounds
            return
        }
        isCameraViewConfigured = true
        cameraView.addSubview(cameraPreviewView)
        cameraPreviewView.snp.makeConstraints {
            $0.top.bottom.leading.trailing.equalToSuperview()
        }
        
        
        previewLayer = AVCaptureVideoPreviewLayer(session: AVCaptureSession())
        previewLayer?.frame = cameraPreviewView.bounds
        previewLayer?.videoGravity = .resizeAspectFill
        if let previewLayer {
            cameraPreviewView.layer.addSublayer(previewLayer)
        }
        
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        print("ScanQRTabViewController viewDidDisappear")
        previewLayer?.removeFromSuperlayer()
        self.previewLayer = nil
        isCameraViewConfigured = false
        isScanningActive = false
        viewModel?.stopScanning()  // 뷰가 사라질 때 스캔 중단
    }
    
    private func setupBindings() {
        // 카메라 권한 상태 확인 후 시작
        viewModel?.cameraPermission.observe(on: self) { [weak self] hasPermission in
            guard let hasPermission = hasPermission else { return }
            guard hasPermission else {
                DispatchQueue.main.async {
                    self?.setPermissionOverlay(visible: true)
                }
                return
            }
            DispatchQueue.main.async { self?.setPermissionOverlay(visible: false) }
            self?.startScanningIfNeeded()
        }
        
        // QR 스캔 결과에 따라 처리
        viewModel?.scannedResult.observe(on: self) { [weak self] result in
            print("값 도착: \(result)")
            if result != "" {
                self?.isScanningActive = false
                self?.viewModel?.stopScanning()
                self?.qrDataAlert(result)
            }else {
                self?.startScanningIfNeeded()
            }
        }
    }

    private func startScanningIfNeeded() {
        guard !isScanningActive, let previewLayer = previewLayer else { return }
        isScanningActive = true
        viewModel?.startScanning(previewLayer: previewLayer)
    }
    
    // 카메라 권한이 없을 때 검은 화면 대신 안내 + 설정 이동 버튼 표시
    private lazy var permissionOverlay: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor(white: 0.08, alpha: 1)
        let icon = UIImageView(image: UIImage(systemName: "camera.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .semibold)))
        icon.tintColor = UIColor.white.withAlphaComponent(0.5)
        icon.contentMode = .scaleAspectFit
        let title = UILabel()
        title.text = NSLocalizedString("Camera Permission Required", comment: "")
        title.font = DS.Font.rounded(.title3, weight: .bold)
        title.textColor = .white
        title.textAlignment = .center
        title.numberOfLines = 0
        let msg = UILabel()
        msg.text = NSLocalizedString("Please allow camera access to scan the QR code.", comment: "")
        msg.font = DS.Font.rounded(.subheadline, weight: .regular)
        msg.textColor = UIColor.white.withAlphaComponent(0.7)
        msg.textAlignment = .center
        msg.numberOfLines = 0
        let btn = UIButton(type: .system)
        btn.setTitle(NSLocalizedString("Go to Settings", comment: ""), for: .normal)
        btn.applyDSStyle(.filled)
        btn.addTarget(self, action: #selector(openSettingsTapped), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [icon, title, msg, btn])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = DS.Spacing.m
        stack.setCustomSpacing(DS.Spacing.l, after: msg)
        v.addSubview(stack)
        stack.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl)
        }
        btn.snp.makeConstraints { $0.height.greaterThanOrEqualTo(48); $0.width.greaterThanOrEqualTo(180) }
        return v
    }()

    private func setPermissionOverlay(visible: Bool) {
        if visible {
            guard permissionOverlay.superview == nil else { return }
            cameraView.addSubview(permissionOverlay)
            permissionOverlay.snp.makeConstraints { $0.edges.equalToSuperview() }
        } else {
            permissionOverlay.removeFromSuperview()
        }
    }

    @objc private func openSettingsTapped() {
        viewModel?.openAppSettings()
    }

    @IBAction func selectImageFromAlbum(_ sender: UIButton) {
        let imagePicker = UIImagePickerController()
        imagePicker.delegate = self
        imagePicker.sourceType = .photoLibrary
        present(imagePicker, animated: true, completion: nil)
    }
    
    // 이미지가 선택되었을 때 호출되는 델리게이트 메서드
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true, completion: nil)
        
        if let selectedImage = info[.originalImage] as? UIImage {
            scanQRCode(from: selectedImage)
        }
    }

    // QR 코드 스캔 함수 (갤러리 이미지) — Vision 프레임워크 사용
    func scanQRCode(from image: UIImage) {
        guard let cgImage = image.cgImage else {
            showNoQRCodeAlert()
            return
        }

        let request = VNDetectBarcodesRequest { [weak self] request, _ in
            let payload = (request.results as? [VNBarcodeObservation])?
                .first(where: { $0.symbology == .qr })?
                .payloadStringValue

            DispatchQueue.main.async {
                guard let self else { return }
                if let payload, !payload.isEmpty {
                    print("QR 코드 내용: \(payload)")
                    self.qrDataAlert(payload)
                } else {
                    print("QR 코드가 없습니다.")
                    self.showNoQRCodeAlert()
                }
            }
        }
        request.symbologies = [.qr]

        // Vision 작업은 백그라운드에서 수행
        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: image.cgImageOrientation, options: [:])
            do {
                try handler.perform([request])
            } catch {
                DispatchQueue.main.async { [weak self] in
                    self?.showNoQRCodeAlert()
                }
            }
        }
    }

    private func showNoQRCodeAlert() {
        let alert = UIAlertController(title: NSLocalizedString("No QR code found", comment:"No QR code found"), message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment:"OK"), style: .default, handler: nil))
        present(alert, animated: true, completion: nil)
    }
    
    func qrDataAlert(_ qrCode: String) {
        // 스캔한 내용을 기록에 자동 저장(중복 연속 스캔은 스토어에서 무시)
        viewModel?.addScanRecord(qrCode)

        // vCard 감지
        if qrCode.hasPrefix("BEGIN:VCARD") {
            showVCardAlert(qrCode)
            return
        }

        // Instagram URL 감지
        if let instagramUsername = extractInstagramUsername(from: qrCode) {
            showInstagramAlert(username: instagramUsername, originalURL: qrCode)
            return
        }

        // YouTube URL 감지
        if let youtubeChannel = extractYouTubeChannel(from: qrCode) {
            showYouTubeAlert(channel: youtubeChannel, originalURL: qrCode)
            return
        }

        // TikTok URL 감지
        if let tiktokUsername = extractTikTokUsername(from: qrCode) {
            showTikTokAlert(username: tiktokUsername, originalURL: qrCode)
            return
        }

        // 일반 결과는 바텀 시트로 보여준다(복사/열기/저장/공유).
        let sheet = ScanResultViewController(content: qrCode)
        sheet.onSave = { [weak self] in
            let qrImg = self?.viewModel?.generateQR(from: qrCode, color: .black, backgroundColor: .white, logo: nil, logoStyle: .square)
            let item = QRItem(title: qrCode, qrImageData: qrImg?.pngData(), qrType: .other, qrData: qrCode, qrColor: UIColor.black.toHex() ?? "000000FF", backColor: UIColor.white.toHex() ?? "FFFFFFFF", logo: nil, logoStyle: .square)
            self?.viewModel?.addMyQR(item)
        }
        sheet.onClose = { [weak self] in self?.viewModel?.scannedResult.value = "" }
        present(sheet, animated: true)
    }

    // MARK: - Instagram 처리
    private func extractInstagramUsername(from urlString: String) -> String? {
        // instagram.com/username 또는 www.instagram.com/username 패턴 감지
        guard let url = URL(string: urlString),
              let host = url.host?.lowercased(),
              (host == "instagram.com" || host == "www.instagram.com") else {
            return nil
        }

        let pathComponents = url.pathComponents.filter { $0 != "/" }
        guard let username = pathComponents.first, !username.isEmpty else {
            return nil
        }

        // 특수 경로 제외 (p, reel, stories 등)
        let excludedPaths = ["p", "reel", "reels", "stories", "explore", "accounts", "direct"]
        if excludedPaths.contains(username.lowercased()) {
            return nil
        }

        return username
    }

    private func showInstagramAlert(username: String, originalURL: String) {
        let alert = UIAlertController(
            title: NSLocalizedString("Instagram", comment: "Instagram"),
            message: "@\(username)",
            preferredStyle: .alert
        )

        // Instagram 앱으로 열기
        let instagramAppURL = URL(string: "instagram://user?username=\(username)")
        if let appURL = instagramAppURL, UIApplication.shared.canOpenURL(appURL) {
            alert.addAction(UIAlertAction(
                title: NSLocalizedString("Open in Instagram", comment: ""),
                style: .default
            ) { _ in
                self.viewModel?.scannedResult.value = ""
                UIApplication.shared.open(appURL)
            })
        }

        // 웹으로 열기
        if let webURL = URL(string: originalURL) {
            alert.addAction(UIAlertAction(
                title: NSLocalizedString("Open in Safari", comment: ""),
                style: .default
            ) { _ in
                self.viewModel?.scannedResult.value = ""
                UIApplication.shared.open(webURL)
            })
        }

        // QR로 저장
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Save to app as QR code", comment: ""),
            style: .default
        ) { _ in
            let qrImg = self.viewModel?.generateQR(from: originalURL, color: .black, backgroundColor: .white, logo: nil, logoStyle: .square)
            let item = QRItem(title: "@\(username)", qrImageData: qrImg?.pngData(), qrType: .instagram, qrData: originalURL, qrColor: UIColor.black.toHex() ?? "000000FF", backColor: UIColor.white.toHex() ?? "FFFFFFFF", logo: nil, logoStyle: .square)
            self.viewModel?.addMyQR(item)
            self.viewModel?.scannedResult.value = ""
        })

        // 취소
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Cancel", comment: ""),
            style: .cancel
        ) { _ in
            self.viewModel?.scannedResult.value = ""
        })

        present(alert, animated: true)
    }

    // MARK: - YouTube 처리
    private func extractYouTubeChannel(from urlString: String) -> String? {
        // youtube.com/@channel 또는 youtube.com/channel/xxx 패턴 감지
        guard let url = URL(string: urlString),
              let host = url.host?.lowercased(),
              (host == "youtube.com" || host == "www.youtube.com" || host == "m.youtube.com" || host == "youtu.be") else {
            return nil
        }

        let pathComponents = url.pathComponents.filter { $0 != "/" }

        // @핸들 형식
        if let first = pathComponents.first, first.hasPrefix("@") {
            return first
        }

        // /channel/XXXXX 형식
        if pathComponents.count >= 2 && pathComponents[0] == "channel" {
            return pathComponents[1]
        }

        // /c/채널명 형식
        if pathComponents.count >= 2 && pathComponents[0] == "c" {
            return "@\(pathComponents[1])"
        }

        // youtu.be/비디오ID (비디오 링크는 채널이 아님)
        if host == "youtu.be" {
            return nil
        }

        return nil
    }

    private func showYouTubeAlert(channel: String, originalURL: String) {
        let displayChannel = channel.hasPrefix("@") ? channel : "@\(channel)"

        let alert = UIAlertController(
            title: NSLocalizedString("YouTube", comment: "YouTube"),
            message: displayChannel,
            preferredStyle: .alert
        )

        // YouTube 앱으로 열기
        let youtubeAppURL = URL(string: "youtube://\(originalURL.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: ""))")
        if let appURL = youtubeAppURL, UIApplication.shared.canOpenURL(appURL) {
            alert.addAction(UIAlertAction(
                title: NSLocalizedString("Open in YouTube", comment: ""),
                style: .default
            ) { _ in
                self.viewModel?.scannedResult.value = ""
                UIApplication.shared.open(appURL)
            })
        }

        // 웹으로 열기
        if let webURL = URL(string: originalURL) {
            alert.addAction(UIAlertAction(
                title: NSLocalizedString("Open in Safari", comment: ""),
                style: .default
            ) { _ in
                self.viewModel?.scannedResult.value = ""
                UIApplication.shared.open(webURL)
            })
        }

        // QR로 저장
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Save to app as QR code", comment: ""),
            style: .default
        ) { _ in
            let qrImg = self.viewModel?.generateQR(from: originalURL, color: .black, backgroundColor: .white, logo: nil, logoStyle: .square)
            let item = QRItem(title: displayChannel, qrImageData: qrImg?.pngData(), qrType: .youtube, qrData: originalURL, qrColor: UIColor.black.toHex() ?? "000000FF", backColor: UIColor.white.toHex() ?? "FFFFFFFF", logo: nil, logoStyle: .square)
            self.viewModel?.addMyQR(item)
            self.viewModel?.scannedResult.value = ""
        })

        // 취소
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Cancel", comment: ""),
            style: .cancel
        ) { _ in
            self.viewModel?.scannedResult.value = ""
        })

        present(alert, animated: true)
    }

    // MARK: - TikTok 처리
    private func extractTikTokUsername(from urlString: String) -> String? {
        // tiktok.com/@username 패턴 감지
        guard let url = URL(string: urlString),
              let host = url.host?.lowercased(),
              (host == "tiktok.com" || host == "www.tiktok.com" || host == "m.tiktok.com" || host == "vm.tiktok.com") else {
            return nil
        }

        let pathComponents = url.pathComponents.filter { $0 != "/" }

        // @유저네임 형식
        if let first = pathComponents.first, first.hasPrefix("@") {
            return String(first.dropFirst())
        }

        return nil
    }

    private func showTikTokAlert(username: String, originalURL: String) {
        let alert = UIAlertController(
            title: NSLocalizedString("TikTok", comment: "TikTok"),
            message: "@\(username)",
            preferredStyle: .alert
        )

        // TikTok 앱으로 열기
        let tiktokAppURL = URL(string: "snssdk1233://user/profile/\(username)")
        if let appURL = tiktokAppURL, UIApplication.shared.canOpenURL(appURL) {
            alert.addAction(UIAlertAction(
                title: NSLocalizedString("Open in TikTok", comment: ""),
                style: .default
            ) { _ in
                self.viewModel?.scannedResult.value = ""
                UIApplication.shared.open(appURL)
            })
        }

        // 웹으로 열기
        if let webURL = URL(string: originalURL) {
            alert.addAction(UIAlertAction(
                title: NSLocalizedString("Open in Safari", comment: ""),
                style: .default
            ) { _ in
                self.viewModel?.scannedResult.value = ""
                UIApplication.shared.open(webURL)
            })
        }

        // QR로 저장
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Save to app as QR code", comment: ""),
            style: .default
        ) { _ in
            let qrImg = self.viewModel?.generateQR(from: originalURL, color: .black, backgroundColor: .white, logo: nil, logoStyle: .square)
            let item = QRItem(title: "@\(username)", qrImageData: qrImg?.pngData(), qrType: .tiktok, qrData: originalURL, qrColor: UIColor.black.toHex() ?? "000000FF", backColor: UIColor.white.toHex() ?? "FFFFFFFF", logo: nil, logoStyle: .square)
            self.viewModel?.addMyQR(item)
            self.viewModel?.scannedResult.value = ""
        })

        // 취소
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Cancel", comment: ""),
            style: .cancel
        ) { _ in
            self.viewModel?.scannedResult.value = ""
        })

        present(alert, animated: true)
    }

    // MARK: - vCard 처리
    private func showVCardAlert(_ vCardString: String) {
        guard let contact = parseVCard(vCardString) else {
            // 파싱 실패 시 일반 알림 표시
            let alert = UIAlertController(
                title: NSLocalizedString("Contact QR", comment: ""),
                message: vCardString,
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default) { _ in
                self.viewModel?.scannedResult.value = ""
            })
            present(alert, animated: true)
            return
        }

        // 연락처 정보 표시
        var message = ""
        if !contact.givenName.isEmpty || !contact.familyName.isEmpty {
            message += "\(contact.familyName)\(contact.givenName)"
        }
        if let phone = contact.phoneNumbers.first?.value.stringValue {
            message += "\n📞 \(phone)"
        }
        if let email = contact.emailAddresses.first?.value as String? {
            message += "\n✉️ \(email)"
        }
        if !contact.organizationName.isEmpty {
            message += "\n🏢 \(contact.organizationName)"
        }

        let alert = UIAlertController(
            title: NSLocalizedString("Contact Found", comment: ""),
            message: message,
            preferredStyle: .alert
        )

        // 연락처에 추가 버튼
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Add to Contacts", comment: ""),
            style: .default
        ) { [weak self] _ in
            self?.viewModel?.scannedResult.value = ""
            self?.showContactViewController(contact: contact)
        })

        // QR로 저장 버튼
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Save to app as QR code", comment: ""),
            style: .default
        ) { [weak self] _ in
            let qrImg = self?.viewModel?.generateQR(from: vCardString, color: .black, backgroundColor: .white, logo: nil, logoStyle: .square)
            let title = "\(contact.familyName)\(contact.givenName)"
            let item = QRItem(title: title, qrImageData: qrImg?.pngData(), qrType: .contact, qrData: vCardString, qrColor: UIColor.black.toHex() ?? "000000FF", backColor: UIColor.white.toHex() ?? "FFFFFFFF", logo: nil, logoStyle: .square)
            self?.viewModel?.addMyQR(item)
            self?.viewModel?.scannedResult.value = ""
        })

        // 취소 버튼
        alert.addAction(UIAlertAction(
            title: NSLocalizedString("Cancel", comment: ""),
            style: .cancel
        ) { _ in
            self.viewModel?.scannedResult.value = ""
        })

        present(alert, animated: true)
    }

    private func parseVCard(_ vCardString: String) -> CNMutableContact? {
        let contact = CNMutableContact()

        let lines = vCardString.components(separatedBy: "\n")
        for line in lines {
            let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)

            if trimmedLine.hasPrefix("FN:") {
                // Full Name
                let name = String(trimmedLine.dropFirst(3))
                contact.givenName = name
            } else if trimmedLine.hasPrefix("N:") {
                // Structured Name: N:성;이름;;;
                let nameComponents = String(trimmedLine.dropFirst(2)).components(separatedBy: ";")
                if nameComponents.count >= 2 {
                    contact.familyName = nameComponents[0]
                    contact.givenName = nameComponents[1]
                }
            } else if trimmedLine.hasPrefix("TEL:") || trimmedLine.hasPrefix("TEL;") {
                // Phone
                var phone = trimmedLine
                if let colonIndex = trimmedLine.firstIndex(of: ":") {
                    phone = String(trimmedLine[trimmedLine.index(after: colonIndex)...])
                }
                let phoneNumber = CNLabeledValue(
                    label: CNLabelPhoneNumberMobile,
                    value: CNPhoneNumber(stringValue: phone)
                )
                contact.phoneNumbers.append(phoneNumber)
            } else if trimmedLine.hasPrefix("EMAIL:") || trimmedLine.hasPrefix("EMAIL;") {
                // Email
                var email = trimmedLine
                if let colonIndex = trimmedLine.firstIndex(of: ":") {
                    email = String(trimmedLine[trimmedLine.index(after: colonIndex)...])
                }
                let emailAddress = CNLabeledValue(
                    label: CNLabelHome,
                    value: email as NSString
                )
                contact.emailAddresses.append(emailAddress)
            } else if trimmedLine.hasPrefix("ORG:") {
                // Organization
                let org = String(trimmedLine.dropFirst(4))
                contact.organizationName = org
            } else if trimmedLine.hasPrefix("URL:") {
                // URL
                let urlString = String(trimmedLine.dropFirst(4))
                let url = CNLabeledValue(
                    label: CNLabelURLAddressHomePage,
                    value: urlString as NSString
                )
                contact.urlAddresses.append(url)
            }
        }

        // 최소한 이름이나 전화번호가 있어야 유효한 연락처
        if contact.givenName.isEmpty && contact.familyName.isEmpty && contact.phoneNumbers.isEmpty {
            return nil
        }

        return contact
    }

    private func showContactViewController(contact: CNMutableContact) {
        let contactVC = CNContactViewController(forUnknownContact: contact)
        contactVC.contactStore = CNContactStore()
        contactVC.delegate = self
        contactVC.allowsEditing = true
        contactVC.allowsActions = true

        let navController = UINavigationController(rootViewController: contactVC)
        present(navController, animated: true)
    }
}

// MARK: - CNContactViewControllerDelegate
extension ScanQRTabViewController: CNContactViewControllerDelegate {
    func contactViewController(_ viewController: CNContactViewController, didCompleteWith contact: CNContact?) {
        viewController.dismiss(animated: true)
    }
}

private extension UIImage {
    /// Maps the UIImage orientation to the CGImagePropertyOrientation that Vision expects,
    /// so QR codes in rotated photos are still detected.
    var cgImageOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}


/// 모서리 브래킷 형태의 QR 뷰파인더 프레임
private final class ScanFrameView: UIView {
    private let shape = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        shape.strokeColor = UIColor.white.cgColor
        shape.fillColor = UIColor.clear.cgColor
        shape.lineWidth = 5
        shape.lineCap = .round
        shape.lineJoin = .round
        layer.addSublayer(shape)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let r = bounds.insetBy(dx: 2.5, dy: 2.5)
        let len: CGFloat = 36, rad: CGFloat = 22
        let path = UIBezierPath()
        // 좌상
        path.move(to: CGPoint(x: r.minX, y: r.minY + len))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + rad))
        path.addQuadCurve(to: CGPoint(x: r.minX + rad, y: r.minY), controlPoint: CGPoint(x: r.minX, y: r.minY))
        path.addLine(to: CGPoint(x: r.minX + len, y: r.minY))
        // 우상
        path.move(to: CGPoint(x: r.maxX - len, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - rad, y: r.minY))
        path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + rad), controlPoint: CGPoint(x: r.maxX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + len))
        // 우하
        path.move(to: CGPoint(x: r.maxX, y: r.maxY - len))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - rad))
        path.addQuadCurve(to: CGPoint(x: r.maxX - rad, y: r.maxY), controlPoint: CGPoint(x: r.maxX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.maxX - len, y: r.maxY))
        // 좌하
        path.move(to: CGPoint(x: r.minX + len, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + rad, y: r.maxY))
        path.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - rad), controlPoint: CGPoint(x: r.minX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - len))
        shape.path = path.cgPath
    }
}
