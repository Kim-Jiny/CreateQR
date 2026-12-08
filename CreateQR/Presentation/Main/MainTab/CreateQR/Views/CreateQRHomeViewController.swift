//
//  CreateQRHomeViewController.swift
//  CreateQR
//
//  QR 생성 탭의 첫 화면. 만들 QR 종류를 타일 그리드에서 고르면 작성 화면으로 이동한다.
//

import UIKit
import SnapKit

final class CreateQRHomeViewController: UIViewController {

    var viewModel: MainViewModel?

    private let collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = DS.Spacing.m
        layout.minimumLineSpacing = DS.Spacing.m
        layout.sectionInset = UIEdgeInsets(top: DS.Spacing.s, left: DS.Spacing.xl - 4, bottom: DS.Spacing.l, right: DS.Spacing.xl - 4)
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.alwaysBounceVertical = true
        return cv
    }()
    private let adContainer = UIView()
    private var isAdLoaded = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DS.Color.background
        buildUI()
        viewModel?.typeItems.observe(on: self) { [weak self] _ in self?.collectionView.reloadData() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard !isAdLoaded, view.bounds.width > 0 else { return }
        isAdLoaded = true
        AdmobManager.shared.setMainBanner(adContainer, self, .main)
    }



    private func buildUI() {
        let header = DSTitleHeaderView(title: NSLocalizedString("Create QR", comment: "Create QR"))
        let subtitle = UILabel()
        subtitle.text = NSLocalizedString("Choose a QR type", comment: "")
        subtitle.font = DS.Font.rounded(.callout)
        subtitle.textColor = DS.Color.textSecondary

        view.addSubview(header)
        view.addSubview(subtitle)
        view.addSubview(collectionView)
        view.addSubview(adContainer)

        header.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide)
            $0.leading.trailing.equalToSuperview()
        }
        subtitle.snp.makeConstraints {
            $0.top.equalTo(header.snp.bottom).offset(-DS.Spacing.s)
            $0.leading.equalToSuperview().offset(DS.Spacing.xl - 4)
            $0.trailing.equalToSuperview().inset(DS.Spacing.xl)
        }
        adContainer.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(view.safeAreaLayoutGuide)
            $0.height.equalTo(0)
        }
        collectionView.snp.makeConstraints {
            $0.top.equalTo(subtitle.snp.bottom).offset(DS.Spacing.m)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(adContainer.snp.top)
        }

        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(TypeTileCell.self, forCellWithReuseIdentifier: TypeTileCell.id)
    }

    private func openForm(for item: QRTypeItemViewModel) {
        let form = CreateQRTabViewController.instantiateViewController(from: UIStoryboard(name: "MainViewController", bundle: nil))
        form.viewModel = viewModel
        form.initialType = item.qrType
        form.formTitle = item.title
        navigationController?.pushViewController(form, animated: true)
    }
}

extension CreateQRHomeViewController: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        viewModel?.typeItems.value.count ?? 0
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: TypeTileCell.id, for: indexPath) as! TypeTileCell
        if let item = viewModel?.typeItems.value[indexPath.item] { cell.configure(with: item) }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let columns: CGFloat = 3
        let inset = (collectionViewLayout as? UICollectionViewFlowLayout)?.sectionInset ?? .zero
        let spacing = DS.Spacing.m * (columns - 1)
        let width = floor((collectionView.bounds.width - inset.left - inset.right - spacing) / columns)
        return CGSize(width: width, height: width * 1.02)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard let item = viewModel?.typeItems.value[indexPath.item] else { return }
        DS.Haptic.tap()
        openForm(for: item)
    }
}

// MARK: - Tile

private final class TypeTileCell: UICollectionViewCell {
    static let id = "TypeTileCell"
    private let badge = UIView()
    private let icon = UIImageView()
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = DS.Color.surface
        contentView.layer.cornerRadius = DS.Radius.l
        contentView.layer.cornerCurve = .continuous

        badge.layer.cornerRadius = 22
        badge.layer.cornerCurve = .continuous
        icon.tintColor = .white
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        label.font = DS.Font.rounded(.footnote, weight: .semibold)
        label.textColor = DS.Color.textPrimary
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.75

        contentView.addSubview(badge)
        badge.addSubview(icon)
        contentView.addSubview(label)
        badge.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.centerY.equalToSuperview().offset(-12)
            $0.width.height.equalTo(44)
        }
        icon.snp.makeConstraints { $0.center.equalToSuperview() }
        label.snp.makeConstraints {
            $0.top.equalTo(badge.snp.bottom).offset(DS.Spacing.s)
            $0.leading.trailing.equalToSuperview().inset(DS.Spacing.s)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with item: QRTypeItemViewModel) {
        badge.backgroundColor = item.qrType.dsTint
        icon.image = item.titleImage?.withRenderingMode(.alwaysTemplate)
        label.text = item.title
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.15) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
            }
        }
    }
}
