//
//  MypageTabViewController.swift
//  CreateQR
//
//  Created by 김미진 on 10/8/24.
//
import UIKit

// MypageTabViewController는 마이 페이지에서 QR 목록을 보여주는 역할을 함
class MypageTabViewController: UIViewController, StoryboardInstantiable {
    // MainViewModel과 연동하기 위한 뷰모델 속성
    var viewModel: MainViewModel?

    /// Which folder's contents this screen shows. Set before pushing.
    var folderFilter: FolderFilter = .uncategorized

    /// Navigation title for the current filter.
    private var filterTitle: String {
        switch folderFilter {
        case .pinned: return NSLocalizedString("Pinned", comment: "Pinned")
        case .uncategorized: return NSLocalizedString("Uncategorized", comment: "Uncategorized")
        case .folder(let name): return name
        }
    }

    /// Items belonging to the current filter, in display order.
    private var filteredItems: [QRItem] {
        (viewModel?.myQRItems.value ?? []).filter { folderFilter.matches($0) }
    }
    
    // QR 목록을 보여줄 테이블 뷰 아웃렛
    @IBOutlet weak var myQRTableView: UITableView!
    @IBOutlet weak var adView: UIView!
    @IBOutlet weak var emptyView: UIView!
    @IBOutlet weak var emptyLB: UILabel!
    private var isKeyboardVisible = false
    @IBOutlet weak var adViewHeightConstraints: NSLayoutConstraint!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupView()
        setupTableView()
        setupAdView()
        // 뷰모델이 설정되어 있으면 바인딩 설정
        if let viewModel = viewModel {
            bind(to: viewModel)
        }
        // 키보드 알림 설정
        setupKeyboardObservers()
        title = filterTitle
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        showDSNavigationBar(animated)
        viewModel?.fetchMyQRList()
        title = filterTitle
    }
    
    private func setupView() {
        // 배경 색상 설정
        view.backgroundColor = DS.Color.background
        myQRTableView.backgroundColor = .clear
        myQRTableView.separatorStyle = .none
        emptyLB.font = DS.Font.rounded(.callout, weight: .medium)
        emptyLB.textColor = DS.Color.textSecondary
        emptyLB.text = NSLocalizedString("There are no saved QR's.\nPlease generate or scan a QR.", comment: "")
    }
    
    private func setupAdView() {
        AdmobManager.shared.setMainBanner(adView, self, .list)
    }
    
    // 테이블 뷰 초기 설정 및 등록 메서드
    private func setupTableView() {
        myQRTableView.dragInteractionEnabled = true
        myQRTableView.dragDelegate = self
        myQRTableView.dropDelegate = self
        myQRTableView.delegate = self
        myQRTableView.dataSource = self
        myQRTableView.register(UINib(nibName: MyQRTableViewCell.id, bundle: nil), forCellReuseIdentifier: MyQRTableViewCell.id)
        
    }
    
    // 뷰모델의 데이터와 뷰를 바인딩
    private func bind(to viewModel: MainViewModel) {
        viewModel.myQRItems.observe(on: self) { [weak self] _ in self?.updateItems() }
        
        // 사진 저장 권한을 확인한 후에만 이미지 다운로드 수행
        viewModel.photoLibraryOnlyAddPermission.observe(on: self) { [weak self] hasPermission in
            guard let hasPermission = hasPermission, let img = self?.getQRImageFromQRDetailView() else { return }
            guard hasPermission else {
                DispatchQueue.main.async {
                    self?.showPermissionAlert()
                }
                return
            }
            
            // 권한이 있을 경우 이미지 다운로드 후 완료 알림 표시
            self?.viewModel?.downloadImage(image: img) { [weak self] result in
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
            }
        }
    }
    
    // 테이블 뷰의 데이터를 업데이트
    private func updateItems() {
        emptyView.isHidden = !filteredItems.isEmpty
        myQRTableView.reloadData()
    }

    private func item(at indexPath: IndexPath) -> QRItem? {
        let items = filteredItems
        guard items.indices.contains(indexPath.row) else { return nil }
        return items[indexPath.row]
    }

    /// Index of the item in the full myQRItems array.
    private func globalIndex(of item: QRItem) -> Int? {
        viewModel?.myQRItems.value.firstIndex(where: { $0.id == item.id })
    }
    
    // QR 상세 뷰를 추가하고 이미 있는 경우 추가하지 않음
    private func showQRDetailView(_ data: QRItem) {
        if view.subviews.contains(where: { $0 is QRDetailView }) {
            print("QRDetailView already exists.")
            return
        }
        
        // QRDetailView 생성 후 데이터 설정 및 추가
        let qrDetailView = QRDetailView()
        qrDetailView.fill(with: data)
        qrDetailView.delegate = self
        view.addSubview(qrDetailView)
        
        // QRDetailView 전체화면에 추가
        qrDetailView.snp.makeConstraints {
            $0.top.bottom.leading.trailing.equalToSuperview()
        }
    }
    
    // QRDetailView의 QR 이미지를 가져오는 메서드
    func getQRImageFromQRDetailView() -> UIImage? {
        for subview in view.subviews {
            if let qrDetailView = subview as? QRDetailView {
                return qrDetailView.qrImg.image
            }
        }
        return nil
    }
    
    // 저장 완료 알림 표시 메서드
    private func showSaveAlert() {
        showDSToast(NSLocalizedString("The QR image has been saved to the gallery.", comment: ""))
    }

    private func showSaveFailureAlert() {
        showDSToast(NSLocalizedString("The QR image could not be saved. Please try again.", comment: ""), symbol: "exclamationmark.triangle.fill", failure: true)
    }
    
    // 사진 접근 권한 요청 알림 표시 메서드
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
    

    // 키보드 등장 및 사라짐에 대한 알림 처리
    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // 키보드가 나타날 때 호출
    @objc private func keyboardWillShow(_ notification: Notification) {
        // 키보드 높이 가져오기
        if let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
            let keyboardHeight = keyboardFrame.height
            let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0.25
            
            isKeyboardVisible = true // 키보드 상태 업데이트
            // 필요한 UI 업데이트 수행
            
            for subview in view.subviews {
                if let qrDetailView = subview as? QRDetailView {
                    qrDetailView.snp.updateConstraints {
                        $0.bottom.equalToSuperview().inset(keyboardHeight)
                    }
                    UIView.animate(withDuration: duration) { [weak self] in
                        self?.view.layoutIfNeeded()
                    }
                    
                    return
                }
            }
        }
    }

    // 키보드가 사라질 때 호출
    @objc private func keyboardWillHide(_ notification: Notification) {
        isKeyboardVisible = false // 키보드 상태 업데이트
        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0.25
        for subview in view.subviews {
            if let qrDetailView = subview as? QRDetailView {
                qrDetailView.snp.updateConstraints {
                    $0.bottom.equalToSuperview()
                }
                UIView.animate(withDuration: duration) { [weak self] in
                    self?.view.layoutIfNeeded()
                }
                
                return
            }
        }
    }
}

// 테이블 뷰 데이터 소스 및 델리게이트 구현
extension MypageTabViewController: UITableViewDelegate, UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredItems.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: MyQRTableViewCell.id, for: indexPath) as? MyQRTableViewCell,
              let item = item(at: indexPath) else {
            return UITableViewCell()
        }
        cell.fill(with: item)
        return cell
    }

    // 테이블 셀 클릭 시 QR 상세 뷰를 표시
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if let data = item(at: indexPath) {
            showQRDetailView(data)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard let item = item(at: indexPath) else { return nil }

        let pinTitle = item.isPinned
            ? NSLocalizedString("Unpin", comment: "Unpin")
            : NSLocalizedString("Pin", comment: "Pin")

        let pinAction = UIContextualAction(style: .normal, title: pinTitle) { [weak self] _, _, completion in
            self?.viewModel?.togglePinned(item)
            completion(true)
        }
        pinAction.backgroundColor = item.isPinned ? .systemGray : DS.Color.warning

        let moveAction = UIContextualAction(style: .normal, title: NSLocalizedString("Move", comment: "Move to folder")) { [weak self] _, _, completion in
            self?.presentMoveToFolder(for: item)
            completion(true)
        }
        moveAction.backgroundColor = DS.Color.brand

        let configuration = UISwipeActionsConfiguration(actions: [pinAction, moveAction])
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    /// Presents an action sheet to move the item into a folder (or create one / uncategorize).
    private func presentMoveToFolder(for item: QRItem) {
        guard let viewModel else { return }
        let sheet = UIAlertController(title: NSLocalizedString("Move to Folder", comment: "Move to Folder"), message: nil, preferredStyle: .actionSheet)

        for folder in viewModel.folders.value where folder != item.folderName {
            sheet.addAction(UIAlertAction(title: folder, style: .default) { _ in
                viewModel.moveItem(item, toFolder: folder)
            })
        }

        if item.folderName != nil {
            sheet.addAction(UIAlertAction(title: NSLocalizedString("Remove from Folder", comment: ""), style: .default) { _ in
                viewModel.moveItem(item, toFolder: nil)
            })
        }

        sheet.addAction(UIAlertAction(title: NSLocalizedString("New Folder…", comment: ""), style: .default) { [weak self] _ in
            self?.promptNewFolder { name in
                viewModel.addFolder(name)
                viewModel.moveItem(item, toFolder: name)
            }
        })

        sheet.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Cancel"), style: .cancel))

        if let popover = sheet.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        }
        present(sheet, animated: true)
    }

    /// Prompts for a new folder name.
    private func promptNewFolder(completion: @escaping (String) -> Void) {
        let alert = UIAlertController(title: NSLocalizedString("New Folder", comment: "New Folder"), message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = NSLocalizedString("Folder name", comment: "Folder name") }
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Create", comment: "Create"), style: .default) { _ in
            let name = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !name.isEmpty else { return }
            completion(name)
        })
        present(alert, animated: true)
    }
}

// 테이블 뷰 드래그 및 드롭 기능 구현
extension MypageTabViewController: UITableViewDragDelegate, UITableViewDropDelegate {

    func tableView(_ tableView: UITableView, itemsForBeginning session: UIDragSession, at indexPath: IndexPath) -> [UIDragItem] {
        guard let item = item(at: indexPath) else { return [] }
        let itemProvider = NSItemProvider(object: item.id as NSString)
        let dragItem = UIDragItem(itemProvider: itemProvider)
        dragItem.localObject = item
        return [dragItem]
    }
    
    func tableView(_ tableView: UITableView, performDropWith coordinator: UITableViewDropCoordinator) {
        guard let viewModel = viewModel,
              let destinationIndexPath = coordinator.destinationIndexPath,
              let dropItem = coordinator.items.first,
              let sourceIndexPath = dropItem.sourceIndexPath else { return }

        // Reorder only WITHIN the current filter's subset, preserving the global positions
        // of items in other folders. Rows are filtered-list indices.
        var all = viewModel.myQRItems.value
        let filteredPositions = all.indices.filter { folderFilter.matches(all[$0]) }
        var filtered = filteredPositions.map { all[$0] }

        guard filtered.indices.contains(sourceIndexPath.row) else { return }
        let moved = filtered.remove(at: sourceIndexPath.row)
        let insertAt = min(destinationIndexPath.row, filtered.count)
        filtered.insert(moved, at: insertAt)

        // Write the reordered subset back into the same global slots.
        for (offset, position) in filteredPositions.enumerated() {
            all[position] = filtered[offset]
        }

        viewModel.myQRItems.value = all
        updateItems()
        viewModel.saveMyQRList() // 변경된 순서를 저장
    }

    func tableView(_ tableView: UITableView, canHandle session: UIDropSession) -> Bool {
        return session.canLoadObjects(ofClass: NSString.self)
    }

    func tableView(_ tableView: UITableView, dropSessionDidUpdate session: UIDropSession, withDestinationIndexPath destinationIndexPath: IndexPath?) -> UITableViewDropProposal {
        return tableView.hasActiveDrag ? UITableViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath) : UITableViewDropProposal(operation: .forbidden)
    }
}

// QRDetailView에서 이미지를 저장하기 위한 델리게이트 구현
extension MypageTabViewController: QRDetailDelegate {
    func saveImage() {
        viewModel?.checkPhotoLibraryOnlyAddPermission()
    }
    
    func shareImage() {
        guard let qrImage = self.getQRImageFromQRDetailView() else {
            print("공유할 이미지가 없습니다.")
            return
        }
        
        // 카드 이미지로 공유(종류/내용/앱 이름 포함)
        var shareItem: Any = qrImage
        if let item = (view.subviews.first { $0 is QRDetailView } as? QRDetailView)?.data {
            let typeItem = viewModel?.typeItems.value.first { $0.qrType == item.qrType }
            shareItem = QRShareCardRenderer.render(
                qrImage: qrImage,
                typeName: item.qrType == .other ? NSLocalizedString("Text", comment: "") : (typeItem?.title ?? "QR"),
                typeIcon: typeItem?.titleImage,
                tint: item.qrType.dsTint,
                content: item.qrData
            )
        }
        let activityViewController = UIActivityViewController(activityItems: [shareItem], applicationActivities: nil)
        
        // iPad에서의 팝오버 설정 (iPad에서는 이 설정이 없으면 앱이 충돌할 수 있음)
        if let popoverController = activityViewController.popoverPresentationController {
            popoverController.sourceView = self.view // 공유 버튼이 있는 뷰를 기준으로 팝오버 표시
        }
        
        present(activityViewController, animated: true, completion: nil)
    }
    
    func backTab() {
        if isKeyboardVisible {
            view.endEditing(true) // 키보드가 올라와 있으면 내리기
        } else {
            // QRDetailView가 있는지 확인하고, 있다면 제거
            if let qrDetailView = view.subviews.first(where: { $0 is QRDetailView }) {
                qrDetailView.removeFromSuperview()
            }
        }
    }
    
    func changeQRData(_ data: QRItem) {
        self.viewModel?.updateQRItem(data)
    }
    
    func removeData(_ data: QRItem) {
        self.viewModel?.removeMyQR(data)
        // QRDetailView가 있는지 확인하고, 있다면 제거
        if let qrDetailView = view.subviews.first(where: { $0 is QRDetailView }) {
            qrDetailView.removeFromSuperview()
        }
    }
    
    func editStyle(_ data: QRItem) {
        let editor = QRStyleEditorViewController(item: data)
        editor.onSave = { [weak self] updated in
            guard let self else { return }
            self.viewModel?.updateQRItem(updated)
            if let detail = self.view.subviews.first(where: { $0 is QRDetailView }) as? QRDetailView {
                detail.fill(with: updated)
            }
            self.showDSToast(NSLocalizedString("Style updated", comment: ""))
        }
        present(editor, animated: true)
    }

    func readData(_ data: QRItem) {
        qrDataAlert(data.qrData)
    }
    
    func qrDataAlert(_ qrCode: String) {
        let sheet = ScanResultViewController(content: qrCode)
        sheet.showsSave = false
        sheet.onClose = { [weak self] in self?.viewModel?.scannedResult.value = "" }
        present(sheet, animated: true)
    }
}
