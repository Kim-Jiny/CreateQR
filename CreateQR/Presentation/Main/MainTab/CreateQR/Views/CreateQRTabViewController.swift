//
//  CreateQRTabViewController.swift
//  CreateQR
//
//  Created by 김미진 on 10/8/24.
//

import UIKit
import GoogleMobileAds

class CreateQRTabViewController: UIViewController, StoryboardInstantiable {
    var viewModel: MainViewModel?
    
    @IBOutlet weak var mainStackView: UIStackView!
    @IBOutlet weak var adView: UIView!
    @IBOutlet weak var qrTypeCollectionView: UICollectionView!
    @IBOutlet weak var qrTypeView: UIView!
    
    /// 생성 탭 홈에서 선택해 들어온 QR 타입. nil이면 기존 칩 UI로 동작한다.
    var initialType: CreateType?
    var formTitle: String?
    private var isFormMode: Bool { initialType != nil }

    var typeView: CreateQRTypeView? = nil
    private var isFirstSelectionDone = false
    private var colorPickerManager = ColorPickerManager()
    private var selectedCreateType: CreateType = .url
    private let typeViewFactory = CreateQRTypeViewFactory()

    // QR 스타일 상태(생성 시 적용)
    private var selectedCorrectionLevel: QRCorrectionLevel = .quartile
    private var gradient: QRGradient? = nil

    /// 로고가 있으면 오류정정을 High로 올려 스캔 안정성 확보.
    private func effectiveCorrectionLevel(hasLogo: Bool) -> QRCorrectionLevel {
        hasLogo ? .high : selectedCorrectionLevel
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        view.backgroundColor = DS.Color.background
        if isFormMode {
            // 작성 화면: 타입 선택은 홈에서 끝났으므로 칩/광고 영역을 숨기고 내비게이션 타이틀 사용
            title = formTitle
            navigationItem.largeTitleDisplayMode = .never
            qrTypeCollectionView.isHidden = true
            adView.isHidden = true
        } else {
            setupHeader()
            setupAdView()
        }
        setupCV()
        if let viewModel = viewModel {
            bind(to: viewModel)
        }
        if isFormMode { setupPasteBar() }
        setupDurabilityCard()
        setupKeyboardDismiss()
    }

    // MARK: - QR 튼튼함 (오류정정 수준)

    private let durabilityLevels: [QRCorrectionLevel] = [.medium, .quartile, .high]
    private let durabilityControl = UISegmentedControl(items: [
        NSLocalizedString("Simple", comment: "QR simplicity: simple"),
        NSLocalizedString("Normal", comment: "QR simplicity: normal"),
        NSLocalizedString("Dense", comment: "QR simplicity: dense")
    ])

    /// 오류정정 단계를 쉬운 말(단순/보통/촘촘)로 보여주는 카드
    private func setupDurabilityCard() {
        let card = UIView()
        card.backgroundColor = DS.Color.surface
        card.layer.cornerRadius = DS.Radius.l
        card.layer.cornerCurve = .continuous

        let title = UILabel()
        title.text = NSLocalizedString("QR Simplicity", comment: "")
        title.font = DS.Font.rounded(.subheadline, weight: .semibold)
        title.textColor = DS.Color.textPrimary
        let hint = UILabel()
        hint.text = NSLocalizedString("Simpler codes are easier to scan. Denser codes survive scratches or printing better. QR codes with a logo automatically use Dense.", comment: "")
        hint.font = DS.Font.rounded(.caption1)
        hint.textColor = DS.Color.textSecondary
        hint.numberOfLines = 0

        durabilityControl.selectedSegmentIndex = durabilityLevels.firstIndex(of: selectedCorrectionLevel) ?? 1
        durabilityControl.selectedSegmentTintColor = DS.Color.brand
        durabilityControl.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: DS.Font.rounded(.footnote, weight: .semibold)], for: .selected)
        durabilityControl.setTitleTextAttributes([.foregroundColor: DS.Color.textPrimary, .font: DS.Font.rounded(.footnote, weight: .medium)], for: .normal)
        durabilityControl.addTarget(self, action: #selector(durabilityChanged), for: .valueChanged)

        let stack = UIStackView(arrangedSubviews: [title, durabilityControl, hint])
        stack.axis = .vertical
        stack.spacing = DS.Spacing.s
        stack.setCustomSpacing(DS.Spacing.m, after: title)
        card.addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(DS.Spacing.l) }

        let holder = UIView()
        holder.addSubview(card)
        card.snp.makeConstraints {
            $0.top.equalToSuperview().offset(DS.Spacing.s)
            $0.bottom.equalToSuperview().inset(DS.Spacing.s)
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl - 4)
        }
        if let index = mainStackView.arrangedSubviews.firstIndex(of: qrTypeView) {
            mainStackView.insertArrangedSubview(holder, at: index + 1)
        } else {
            mainStackView.addArrangedSubview(holder)
        }
    }

    @objc private func durabilityChanged() {
        selectedCorrectionLevel = durabilityLevels[durabilityControl.selectedSegmentIndex]
        DS.Haptic.select()
        regenerateCurrentQR()
    }

    // MARK: - 키보드 내리기

    /// 빈 곳을 탭하거나 스크롤(드래그)하면 키보드가 내려간다.
    private func setupKeyboardDismiss() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboardTapped))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
    }

    @objc private func dismissKeyboardTapped() {
        view.endEditing(true)
    }

    /// 타입 뷰 안의 모든 스크롤뷰가 드래그로 키보드를 내리도록 설정
    private func enableInteractiveKeyboardDismiss(in root: UIView) {
        if let scroll = root as? UIScrollView { scroll.keyboardDismissMode = .interactive }
        root.subviews.forEach(enableInteractiveKeyboardDismiss(in:))
    }

    // MARK: - 클립보드 붙여넣기

    private let pasteBar = UIView()
    private let pasteTarget = PasteTargetView()

    /// 클립보드에 텍스트가 있을 때만 나타나는 붙여넣기 바.
    /// UIPasteControl을 사용하므로 iOS의 "붙여넣기 허용" 팝업 없이 바로 붙여넣을 수 있다.
    private func setupPasteBar() {
        let config = UIPasteControl.Configuration()
        config.baseBackgroundColor = DS.Color.brandSoft
        config.baseForegroundColor = DS.Color.brand
        config.cornerStyle = .capsule
        config.displayMode = .iconAndLabel
        let control = UIPasteControl(configuration: config)
        control.target = pasteTarget
        pasteTarget.onPaste = { [weak self] text in self?.applyPasted(text) }

        let hint = UILabel()
        hint.text = NSLocalizedString("Clipboard has text", comment: "")
        hint.font = DS.Font.rounded(.footnote)
        hint.textColor = DS.Color.textSecondary

        let row = UIStackView(arrangedSubviews: [control, hint, UIView()])
        row.spacing = DS.Spacing.m
        row.alignment = .center
        pasteBar.addSubview(row)
        pasteBar.addSubview(pasteTarget)
        row.snp.makeConstraints {
            $0.top.equalToSuperview().offset(DS.Spacing.s)
            $0.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.xl - 4)
            $0.height.equalTo(40)
        }
        mainStackView.insertArrangedSubview(pasteBar, at: 0)
        updatePasteBar()

        NotificationCenter.default.addObserver(self, selector: #selector(updatePasteBar), name: UIPasteboard.changedNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(updatePasteBar), name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func updatePasteBar() {
        pasteBar.isHidden = !UIPasteboard.general.hasStrings
    }

    /// 열려 있는 입력칸(없으면 비어 있는 첫 칸)에 붙여넣는다.
    private func applyPasted(_ text: String) {
        guard let root = typeView else { return }
        var fields: [UIView] = []
        func collect(_ v: UIView) {
            if (v is UITextField || v is UITextView) && !v.isHidden { fields.append(v) }
            v.subviews.forEach(collect)
        }
        collect(root)
        let target = fields.first { $0.isFirstResponder }
            ?? fields.first { ($0 as? UITextField)?.text?.isEmpty ?? ($0 as? UITextView)?.text.isEmpty ?? false }
            ?? fields.first
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let tf = target as? UITextField {
            tf.text = trimmed
            tf.sendActions(for: .editingChanged)
        } else if let tv = target as? UITextView {
            tv.text = trimmed
        }
        DS.Haptic.tap()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if isFormMode { showDSNavigationBar(animated) }
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard !isFirstSelectionDone && qrTypeCollectionView.numberOfItems(inSection: 0) > 0 else { return }
        let startIndex = initialType.flatMap { type in viewModel?.typeItems.value.firstIndex { $0.qrType == type } } ?? 0
        let firstIndexPath = IndexPath(item: startIndex, section: 0)
        qrTypeCollectionView.selectItem(at: firstIndexPath, animated: false, scrollPosition: .top)
        qrTypeCollectionView.delegate?.collectionView?(qrTypeCollectionView, didSelectItemAt: firstIndexPath)
        isFirstSelectionDone = true
    }
    
    /// 큰 타이틀 헤더 (이 탭은 내비게이션 바를 숨기므로 직접 구성)
    private func setupHeader() {
        let header = DSTitleHeaderView(title: NSLocalizedString("Create QR", comment: "Create QR"))
        // adView(0) 다음, 타입 칩 목록 앞에 삽입
        mainStackView.insertArrangedSubview(header, at: 1)
    }

    private func setupCV() {
        self.qrTypeCollectionView.delegate = self
        self.qrTypeCollectionView.dataSource = self
        
        qrTypeCollectionView.showsHorizontalScrollIndicator = false
        qrTypeCollectionView.backgroundColor = .clear
        qrTypeCollectionView.register(UINib(nibName: QRTypeCollectionViewCell.id, bundle: .main), forCellWithReuseIdentifier: QRTypeCollectionViewCell.id)
    }
    
    private func setupAdView() {
        AdmobManager.shared.setMainBanner(adView, self, .main)
    }
     
    private func selectTypeView(_ qrType: QRTypeItemViewModel) {
        selectedCreateType = qrType.qrType
        // 새 타입으로 전환하면 스타일을 기본값으로 초기화(이전 타입 설정 누수 방지).
        selectedCorrectionLevel = .quartile
        gradient = nil
        qrTypeView.subviews.forEach {
            $0.removeFromSuperview()
        }
        
        typeView = typeViewFactory.makeView(for: qrType.qrType)
        guard let typeView = self.typeView else { return }
        typeView.delegate = self
        qrTypeView.addSubview(typeView)
        typeView.snp.makeConstraints {
            $0.top.bottom.leading.trailing.equalToSuperview()
        }
        
        typeView.backgroundColor = .clear
        enableInteractiveKeyboardDismiss(in: typeView)
        qrTypeView.backgroundColor = .clear
    }
    
    private func bind(to viewModel: MainViewModel) {
        viewModel.typeItems.observe(on: self) { [weak self] _ in self?.updateItems() }

        viewModel.photoLibraryOnlyAddPermission.observe(on: self) { [weak self] hasPermission in
            guard let hasPermission = hasPermission, let imgData = self?.viewModel?.createQRItem.value?.qrImageData, let img = UIImage(data: imgData) else { return }
            guard hasPermission else {
                DispatchQueue.main.async {
                    self?.showPermissionAlert()
                }
                return
            }
            
            viewModel.downloadImage(image: img, completion: { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(true):
                        self?.showSaveAlert()
                    case .success(false):
                        self?.showSaveFailureAlert()
                    case .failure:
                        self?.showSaveFailureAlert()
                    }
                }
            })
        }
        viewModel.createQRItem.observe(on: self) { [weak self] qritem in
            guard let self else { return }
            guard let imgData = qritem?.qrImageData, let img = UIImage(data: imgData) else {
                print("QR 이미지 데이터가 없습니다.")
                return
            }

            if let previewView = self.typeView as? QRPreviewDisplayable {
                previewView.displayGeneratedQR(img)
            } else {
                print("typeView가 qrTypeView의 서브뷰에 없습니다.")
            }
        }
    }
    
    private func updateItems() {
        self.qrTypeCollectionView.reloadData()
    }
    
    private func showSaveAlert() {
        showDSToast(NSLocalizedString("The QR image has been saved to the gallery.", comment: ""))
        typeView?.imageSaveCompleted()
    }

    private func showSaveFailureAlert() {
        showDSToast(NSLocalizedString("The QR image could not be saved. Please try again.", comment: ""), symbol: "exclamationmark.triangle.fill", failure: true)
        typeView?.imageSaveCompleted()
    }
    
    private func showPermissionAlert() {
        let alert = UIAlertController(title: NSLocalizedString("Photo Access Permission Required", comment:"Photo Access Permission Required"),
                                      message: NSLocalizedString("Photo access permission is required to save the photo. Please change the permission in Settings.", comment:"Photo access permission is required to save the photo. Please change the permission in Settings."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment:"Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Go to Settings", comment:"Go to Settings"), style: .default, handler: { [weak self] _ in
            self?.viewModel?.openAppSettings()
        }))
        present(alert, animated: true)
    }
    
}


extension CreateQRTabViewController: UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets {
        return UIEdgeInsets(top: 0, left: DS.Spacing.xl - 4, bottom: 0, right: DS.Spacing.xl - 4)
    }
    
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return viewModel?.typeItems.value.count ?? 0
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: QRTypeCollectionViewCell.id, for: indexPath) as? QRTypeCollectionViewCell, let viewModel = viewModel else { return UICollectionViewCell() }
        cell.fill(with: viewModel.typeItems.value[indexPath.row])
        return cell
    }
    
    
    // 셀이 선택되었을 때 호출
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let cell = collectionView.cellForItem(at: indexPath) as? QRTypeCollectionViewCell
        cell?.setSelectedAppearance(true) // 선택된 상태 테두리 설정
        if let viewModel = viewModel {
            selectTypeView(viewModel.typeItems.value[indexPath.row])
        }
    }

    // 셀이 선택 해제되었을 때 호출
    func collectionView(_ collectionView: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        let cell = collectionView.cellForItem(at: indexPath) as? QRTypeCollectionViewCell
        cell?.setSelectedAppearance(false) // 선택 해제된 상태 테두리 제거
    }
}


extension CreateQRTabViewController: QRTypeDelegate {
    func shareImage() {
        
        guard let imageData = self.viewModel?.createQRItem.value?.qrImageData, let qrImage = UIImage(data: imageData) else {
            print("공유할 이미지가 없습니다.")
            return
        }
        
        // 공유용으로는 QR만이 아니라 종류/내용/앱 이름이 들어간 카드 이미지를 만든다.
        let item = viewModel?.createQRItem.value
        let typeItem = viewModel?.typeItems.value.first { $0.qrType == item?.qrType }
        let cardImage = QRShareCardRenderer.render(
            qrImage: qrImage,
            typeName: typeItem?.title ?? "QR",
            typeIcon: typeItem?.titleImage,
            tint: (item?.qrType ?? .url).dsTint,
            content: item?.qrData ?? ""
        )
        let activityViewController = UIActivityViewController(activityItems: [cardImage], applicationActivities: nil)
        
        // iPad에서의 팝오버 설정 (iPad에서는 이 설정이 없으면 앱이 충돌할 수 있음)
        if let popoverController = activityViewController.popoverPresentationController {
            popoverController.sourceView = self.view // 공유 버튼이 있는 뷰를 기준으로 팝오버 표시
        }
        
        present(activityViewController, animated: true, completion: nil)
    }
    
    func saveImage() {
        let actionSheet = UIAlertController(title: nil, message: NSLocalizedString("Choose how to save the QR.", comment:"Choose how to save the QR."), preferredStyle: .actionSheet)
        
        let option1 = UIAlertAction(title: NSLocalizedString("Save QR Image to Gallery", comment:"Save QR Image to Gallery"), style: .default) { action in
            self.viewModel?.checkPhotoLibraryOnlyAddPermission()
        }
        let option2 = UIAlertAction(title: NSLocalizedString("Save to My QR", comment:"Save to My QR"), style: .default) { action in
            self.viewModel?.addMyQR(nil)
            self.showDSToast(NSLocalizedString("Saved to My QR", comment: ""), symbol: "heart.circle.fill")
            self.typeView?.imageSaveCompleted()
        }
        let cancel = UIAlertAction(title: NSLocalizedString("Cancel", comment:"Cancel"), style: .cancel) { action in
            self.typeView?.imageSaveCompleted()
        }
        
        actionSheet.addAction(option1)
        actionSheet.addAction(option2)
        actionSheet.addAction(cancel)
        
        // iPad에서 Action Sheet가 팝오버로 나타나도록 설정 (iPad에서는 필수)
        if let popoverController = actionSheet.popoverPresentationController {
            popoverController.sourceView = self.view // 액션시트가 나타날 뷰 설정
            popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1) // 팝오버의 위치를 화면 중앙으로 설정
            popoverController.permittedArrowDirections = [] // 화살표 방향을 없애는 설정 (선택 사항)
        }
        
        present(actionSheet, animated: true, completion: nil)
    }
    
    func generateQR(url: String) {
        let qrImg = self.viewModel?.generateStyledQR(from: url, color: .black, backgroundColor: .white, logo: nil, logoStyle: .square, correctionLevel: effectiveCorrectionLevel(hasLogo: false), gradient: gradient)
        var item = QRItem(
            title: QRItem.suggestedTitle(for: url),
            qrImageData: qrImg?.pngData(),
            qrType: selectedCreateType,
            qrData: url,
            qrColor: UIColor.black.toHex() ?? "000000FF",
            backColor: UIColor.white.toHex() ?? "FFFFFFFF",
            logo: nil,
            logoStyle: .square
        )
        item.gradientEndColor = gradient?.end.toHex()
        item.gradientDirectionRaw = gradient?.direction.rawValue
        item.correctionLevelRaw = effectiveCorrectionLevel(hasLogo: false).rawValue
        
        viewModel?.createQRItem.value = item
    }
    
    func colorPicker() {
        
        let actionSheet = UIAlertController(title: nil, message: NSLocalizedString("Select the part where you want to change the color.", comment:"컬러를 변경할 부분을 선택하세요."), preferredStyle: .actionSheet)
        
        let option1 = UIAlertAction(title: NSLocalizedString("QR code", comment:"QR code"), style: .default) { [weak self] _ in
            self?.pickColor(forBackground: false)
        }
        let option2 = UIAlertAction(title: NSLocalizedString("Background", comment:"Background"), style: .default) { [weak self] _ in
            self?.pickColor(forBackground: true)
        }
        let gradientOption = UIAlertAction(title: NSLocalizedString("Gradient", comment: "Gradient"), style: .default) { [weak self] _ in
            self?.showGradientSettings()
        }
        let cancel = UIAlertAction(title: NSLocalizedString("Cancel", comment:"Cancel"), style: .cancel) { action in
            print("컬러 선택 안함")
        }

        actionSheet.addAction(option1)
        actionSheet.addAction(option2)
        actionSheet.addAction(gradientOption)
        actionSheet.addAction(cancel)
        
        // iPad에서 Action Sheet가 팝오버로 나타나도록 설정 (iPad에서는 필수)
        if let popoverController = actionSheet.popoverPresentationController {
            popoverController.sourceView = self.view // 액션시트가 나타날 뷰 설정
            popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1) // 팝오버의 위치를 화면 중앙으로 설정
            popoverController.permittedArrowDirections = [] // 화살표 방향을 없애는 설정 (선택 사항)
        }
        
        present(actionSheet, animated: true, completion: nil)
    }

    /// QR/배경 색 선택. 고르는 동안 미리보기에 즉시 반영하고, 취소하면 원래 색으로 되돌린다.
    private func pickColor(forBackground isBackground: Bool) {
        guard let original = viewModel?.createQRItem.value else { return }
        let originalQR = UIColor(hex: original.qrColor) ?? .black
        let originalBack = UIColor(hex: original.backColor) ?? .white

        func apply(_ color: UIColor, base: QRItem) {
            if !isBackground { gradient?.start = color }
            updateCurrentQRItem(
                qrData: base.qrData,
                qrColor: isBackground ? originalQR : color,
                backgroundColor: isBackground ? color : originalBack,
                logo: base.logo.flatMap(UIImage.init(data:)),
                logoData: base.logo,
                logoStyle: base.logoStyle
            )
        }

        colorPickerManager.showColorPicker(self, initialColor: isBackground ? originalBack : originalQR, live: { color in
            apply(color, base: original)
        }, completion: { [weak self] selected in
            guard let self else { return }
            if let selected {
                apply(selected, base: original)
            } else {
                // 취소: 원래 색 복원
                if !isBackground { self.gradient?.start = originalQR }
                apply(isBackground ? originalBack : originalQR, base: original)
            }
        })
    }

    /// 그라데이션 세부 설정 시트 (시작/끝 색, 방향). 값이 바뀔 때마다 QR에 바로 반영한다.
    private func showGradientSettings() {
        let baseColor = viewModel?.createQRItem.value.flatMap { UIColor(hex: $0.qrColor) } ?? .black
        let initial = gradient ?? QRGradient(start: baseColor, end: UIColor(hex: "7C5CE6") ?? .systemPurple)
        let sheetVC = GradientSettingsViewController(initial: initial)
        sheetVC.onChange = { [weak self] newGradient in
            self?.gradient = newGradient
            self?.regenerateCurrentQR()
        }
        present(sheetVC, animated: true)
    }

    private func regenerateCurrentQR() {
        guard let item = viewModel?.createQRItem.value else { return }
        updateCurrentQRItem(
            qrData: item.qrData,
            qrColor: UIColor(hex: item.qrColor) ?? .black,
            backgroundColor: UIColor(hex: item.backColor) ?? .white,
            logo: item.logo.flatMap(UIImage.init(data:)),
            logoData: item.logo,
            logoStyle: item.logoStyle
        )
    }

    func addLogo() {
        
        
        let actionSheet = UIAlertController(title: nil, message: NSLocalizedString("Please choose the shape of the logo to add.", comment:"추가할 로고의 모양을 선택해주세요."), preferredStyle: .actionSheet)
        
        let option1 = UIAlertAction(title: NSLocalizedString("Circle", comment:"Circle"), style: .default) { action in
            
            self.viewModel?.createQRItem.value?.logoStyle = .circle
            self.openImagePicker()
        }
        let option2 = UIAlertAction(title: NSLocalizedString("Square", comment:"Square"), style: .default) { action in
            
            self.viewModel?.createQRItem.value?.logoStyle = .square
            self.openImagePicker()
        }
        let cancel = UIAlertAction(title: NSLocalizedString("Cancel", comment:"Cancel"), style: .cancel) { action in
            print("로고 추가 취소")
        }
        
        actionSheet.addAction(option1)
        actionSheet.addAction(option2)
        actionSheet.addAction(cancel)
        
        // iPad에서 Action Sheet가 팝오버로 나타나도록 설정 (iPad에서는 필수)
        if let popoverController = actionSheet.popoverPresentationController {
            popoverController.sourceView = self.view // 액션시트가 나타날 뷰 설정
            popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1) // 팝오버의 위치를 화면 중앙으로 설정
            popoverController.permittedArrowDirections = [] // 화살표 방향을 없애는 설정 (선택 사항)
        }
        
        present(actionSheet, animated: true, completion: nil)
        
    }
    
    func wifiTitlePopup() {
        let alert = UIAlertController(title: nil, message: NSLocalizedString("Enter Wi-Fi name.", comment:"Enter Wi-Fi name"), preferredStyle: .alert)
        
        let cancel = UIAlertAction(title: NSLocalizedString("OK", comment:"OK"), style: .cancel) { _ in
        }
        
        alert.addAction(cancel)
        
        // iPad에서 Action Sheet가 팝오버로 나타나도록 설정 (iPad에서는 필수)
        if let popoverController = alert.popoverPresentationController {
            popoverController.sourceView = self.view // 액션시트가 나타날 뷰 설정
            popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1) // 팝오버의 위치를 화면 중앙으로 설정
            popoverController.permittedArrowDirections = [] // 화살표 방향을 없애는 설정 (선택 사항)
        }
        
        present(alert, animated: true, completion: nil)
    }
    
    private func openImagePicker() {
        let imagePicker = UIImagePickerController()
        imagePicker.delegate = self
        imagePicker.sourceType = .photoLibrary
        present(imagePicker, animated: true, completion: nil)
    }
}

extension CreateQRTabViewController: UIImagePickerControllerDelegate & UINavigationControllerDelegate {
    // 이미지가 선택되었을 때 호출되는 델리게이트 메서드
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true, completion: nil)
        
        if let selectedImage = info[.originalImage] as? UIImage {
            if let createdItem = self.viewModel?.createQRItem.value {
                self.updateCurrentQRItem(
                    qrData: createdItem.qrData,
                    qrColor: UIColor(hex: createdItem.qrColor) ?? .black,
                    backgroundColor: UIColor(hex: createdItem.backColor) ?? .white,
                    logo: selectedImage,
                    logoData: selectedImage.pngData(),
                    logoStyle: createdItem.logoStyle
                )
            }
        }else {
            print("유저가 이미지 선택을 취소함")
        }
    }
}

private extension CreateQRTabViewController {
    func updateCurrentQRItem(
        qrData: String,
        qrColor: UIColor,
        backgroundColor: UIColor,
        logo: UIImage?,
        logoData: Data?,
        logoStyle: LogoStyle
    ) {
        guard let currentItem = viewModel?.createQRItem.value else { return }

        let qrImage = viewModel?.generateStyledQR(
            from: qrData,
            color: qrColor,
            backgroundColor: backgroundColor,
            logo: logo,
            logoStyle: logoStyle,
            correctionLevel: effectiveCorrectionLevel(hasLogo: logo != nil),
            gradient: gradient
        )

        let updatedItem = QRItem(
            id: currentItem.id,
            title: currentItem.title,
            qrImageData: qrImage?.pngData(),
            createdAt: currentItem.createdAt,
            qrType: currentItem.qrType,
            qrData: qrData,
            qrColor: qrColor.toHex() ?? currentItem.qrColor,
            backColor: backgroundColor.toHex() ?? currentItem.backColor,
            logo: logoData,
            logoStyle: logoStyle,
            isPinned: currentItem.isPinned,
            gradientEndColor: gradient?.end.toHex(),
            gradientDirectionRaw: gradient?.direction.rawValue,
            correctionLevelRaw: effectiveCorrectionLevel(hasLogo: logo != nil).rawValue
        )

        viewModel?.createQRItem.value = updatedItem
    }
}

extension CreateQRURLType: QRPreviewDisplayable {
    var qrPreviewImageView: UIImageView { qrImg }
    var qrPreviewStackView: UIStackView { qrStackView }
}

extension CreateQRWifiType: QRPreviewDisplayable {
    var qrPreviewImageView: UIImageView { qrImg }
    var qrPreviewStackView: UIStackView { qrStackView }
}

extension CreateQRContactType: QRPreviewDisplayable {
    var qrPreviewImageView: UIImageView { qrImg }
    var qrPreviewStackView: UIStackView { qrStackView }
}

extension CreateQRInstagramType: QRPreviewDisplayable {
    var qrPreviewImageView: UIImageView { qrImg }
    var qrPreviewStackView: UIStackView { qrStackView }
}

extension CreateQRYouTubeType: QRPreviewDisplayable {
    var qrPreviewImageView: UIImageView { qrImg }
    var qrPreviewStackView: UIStackView { qrStackView }
}

extension CreateQRTikTokType: QRPreviewDisplayable {
    var qrPreviewImageView: UIImageView { qrImg }
    var qrPreviewStackView: UIStackView { qrStackView }
}


/// UIPasteControl의 붙여넣기 대상. 시스템이 붙여넣기 권한을 이미 허용한 상태로 텍스트를 넘겨준다.
final class PasteTargetView: UIView {
    var onPaste: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        pasteConfiguration = UIPasteConfiguration(forAccepting: String.self)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func paste(itemProviders: [NSItemProvider]) {
        for provider in itemProviders where provider.canLoadObject(ofClass: String.self) {
            _ = provider.loadObject(ofClass: String.self) { [weak self] text, _ in
                guard let text else { return }
                DispatchQueue.main.async { self?.onPaste?(text) }
            }
            return
        }
    }
}


extension CreateQRTabViewController: UIGestureRecognizerDelegate {
    /// 입력칸/버튼을 탭한 경우에는 키보드를 내리지 않는다.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var v = touch.view
        while let current = v {
            if current is UIControl || current is UITextView { return false }
            v = current.superview
        }
        return true
    }
}
