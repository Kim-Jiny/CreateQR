//
//  QRFolderListViewController.swift
//  CreateQR
//
//  Drill-down folder list — the root screen of the My QR tab.
//  Shows Pinned, each user folder, and Uncategorized; tapping drills into
//  a filtered MypageTabViewController.
//

import UIKit

final class QRFolderListViewController: UIViewController {

    var viewModel: MainViewModel?

    private enum Row {
        case pinned
        case folder(String)
        case uncategorized
    }

    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = DS.Spacing.m
        layout.minimumLineSpacing = DS.Spacing.m
        layout.sectionInset = UIEdgeInsets(top: DS.Spacing.s, left: DS.Spacing.xl - 4, bottom: DS.Spacing.xxl, right: DS.Spacing.xl - 4)
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.alwaysBounceVertical = true
        return cv
    }()
    private let cellID = "FolderCardCell"

    private var rows: [Row] {
        let folders = viewModel?.folders.value ?? []
        return [.pinned] + folders.map { Row.folder($0) } + [.uncategorized]
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("My QR", comment: "My QR")
        view.backgroundColor = DS.Color.background
        setupHeaderAndTable()

        if let viewModel {
            viewModel.myQRItems.observe(on: self) { [weak self] _ in self?.collectionView.reloadData() }
            viewModel.folders.observe(on: self) { [weak self] _ in self?.collectionView.reloadData() }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel?.loadFolders()
        viewModel?.fetchMyQRList()
        collectionView.reloadData()
    }

    private func setupHeaderAndTable() {
        let header = DSTitleHeaderView(title: NSLocalizedString("My QR", comment: "My QR"), actionSymbol: "folder.badge.plus")
        header.actionButton.addTarget(self, action: #selector(addFolderTapped), for: .touchUpInside)
        view.addSubview(header)
        header.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide)
            $0.leading.trailing.equalToSuperview()
        }

        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(FolderCardCell.self, forCellWithReuseIdentifier: cellID)
        view.addSubview(collectionView)
        collectionView.snp.makeConstraints {
            $0.top.equalTo(header.snp.bottom)
            $0.leading.trailing.bottom.equalToSuperview()
        }
    }

    @objc private func addFolderTapped() {
        promptFolderName(title: NSLocalizedString("New Folder", comment: "New Folder")) { [weak self] name in
            self?.viewModel?.addFolder(name)
        }
    }

    private func promptFolderName(title: String, initial: String? = nil, completion: @escaping (String) -> Void) {
        let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        alert.addTextField {
            $0.placeholder = NSLocalizedString("Folder name", comment: "Folder name")
            $0.text = initial
            $0.autocapitalizationType = .words
        }
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Save", comment: "Save"), style: .default) { _ in
            let name = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !name.isEmpty else { return }
            completion(name)
        })
        present(alert, animated: true)
    }

    private func pushContents(filter: FolderFilter, title: String) {
        let vc = MypageTabViewController.instantiateViewController(from: UIStoryboard(name: "MainViewController", bundle: nil))
        vc.viewModel = viewModel
        vc.folderFilter = filter
        vc.title = title
        navigationController?.pushViewController(vc, animated: true)
    }

    private func count(for row: Row) -> Int {
        guard let viewModel else { return 0 }
        switch row {
        case .pinned: return viewModel.myQRItems.value.filter(\.isPinned).count
        case .folder(let name): return viewModel.itemCount(forFolder: name)
        case .uncategorized: return viewModel.itemCount(forFolder: nil)
        }
    }
}

extension QRFolderListViewController: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { rows.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: cellID, for: indexPath) as! FolderCardCell
        let row = rows[indexPath.item]
        switch row {
        case .pinned:
            cell.configure(symbol: "pin.fill", tint: UIColor(hex: "F59E0B") ?? .systemOrange, title: NSLocalizedString("Pinned", comment: "Pinned"), count: count(for: row))
        case .folder(let name):
            cell.configure(symbol: "folder.fill", tint: DS.Color.brand, title: name, count: count(for: row))
        case .uncategorized:
            cell.configure(symbol: "tray.fill", tint: UIColor(hex: "64748B") ?? .systemGray, title: NSLocalizedString("Uncategorized", comment: "Uncategorized"), count: count(for: row))
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let inset = (collectionViewLayout as? UICollectionViewFlowLayout)?.sectionInset ?? .zero
        let width = floor((collectionView.bounds.width - inset.left - inset.right - DS.Spacing.m) / 2)
        return CGSize(width: width, height: 124)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        DS.Haptic.tap()
        switch rows[indexPath.item] {
        case .pinned:
            pushContents(filter: .pinned, title: NSLocalizedString("Pinned", comment: "Pinned"))
        case .folder(let name):
            pushContents(filter: .folder(name), title: name)
        case .uncategorized:
            pushContents(filter: .uncategorized, title: NSLocalizedString("Uncategorized", comment: "Uncategorized"))
        }
    }

    // 길게 눌러 이름 변경 / 삭제 (사용자 폴더만)
    func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        guard case let .folder(name) = rows[indexPath.item] else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            let rename = UIAction(title: NSLocalizedString("Rename", comment: "Rename"), image: UIImage(systemName: "pencil")) { _ in
                self?.promptFolderName(title: NSLocalizedString("Rename Folder", comment: "Rename Folder"), initial: name) { newName in
                    self?.viewModel?.renameFolder(name, to: newName)
                }
            }
            let delete = UIAction(title: NSLocalizedString("Delete", comment: "Delete"), image: UIImage(systemName: "trash"), attributes: .destructive) { _ in
                self?.confirmDeleteFolder(name)
            }
            return UIMenu(children: [rename, delete])
        }
    }

    private func confirmDeleteFolder(_ name: String) {
        let alert = UIAlertController(
            title: NSLocalizedString("Delete Folder", comment: "Delete Folder"),
            message: NSLocalizedString("Items in this folder will move to Uncategorized.", comment: ""),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Delete", comment: "Delete"), style: .destructive) { [weak self] _ in
            self?.viewModel?.deleteFolder(name)
        })
        present(alert, animated: true)
    }
}

private final class FolderCardCell: UICollectionViewCell {
    private let badge = UIView()
    private let icon = UIImageView()
    private let titleLabel = UILabel()
    private let countLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = DS.Color.surface
        contentView.layer.cornerRadius = DS.Radius.l
        contentView.layer.cornerCurve = .continuous

        badge.layer.cornerRadius = 14
        badge.layer.cornerCurve = .continuous
        icon.tintColor = .white
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        titleLabel.font = DS.Font.rounded(.headline, weight: .semibold)
        titleLabel.textColor = DS.Color.textPrimary
        countLabel.font = DS.Font.rounded(.subheadline)
        countLabel.textColor = DS.Color.textSecondary

        contentView.addSubview(badge)
        badge.addSubview(icon)
        contentView.addSubview(titleLabel)
        contentView.addSubview(countLabel)
        badge.snp.makeConstraints {
            $0.top.leading.equalToSuperview().offset(DS.Spacing.l)
            $0.width.height.equalTo(40)
        }
        icon.snp.makeConstraints { $0.center.equalToSuperview() }
        countLabel.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.l)
            $0.bottom.equalToSuperview().inset(DS.Spacing.l)
        }
        titleLabel.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.l)
            $0.bottom.equalTo(countLabel.snp.top).offset(-2)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(symbol: String, tint: UIColor, title: String, count: Int) {
        badge.backgroundColor = tint
        icon.image = UIImage(systemName: symbol)
        titleLabel.text = title
        countLabel.text = "\(count)"
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.15) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.96, y: 0.96) : .identity
            }
        }
    }
}
