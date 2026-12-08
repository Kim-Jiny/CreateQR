//
//  MainViewController.swift
//  CreateQR
//
//  Created by 김미진 on 10/8/24.
//

import Foundation
import UIKit
import SnapKit

class MainViewController: UITabBarController, StoryboardInstantiable {
    
    private var viewModel: MainViewModel!
    
    
    // MARK: - Lifecycle

    static func create(
        with viewModel: MainViewModel
    ) -> MainViewController {
        let view = MainViewController.instantiateViewController()
        view.viewModel = viewModel
        return view
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        self.setupViews()
        self.setupBehaviours()
        self.viewModel.viewDidLoad()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 탭 루트 화면은 각자 큰 타이틀 헤더를 가진다. 푸시된 화면에서 돌아오면 다시 숨김.
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    // MARK: - Private

    private let dsTabBar = DSTabBarView(items: [
        .init(title: NSLocalizedString("Create QR", comment: "Create QR"), symbol: "plus.square", selectedSymbol: "plus.square.fill"),
        .init(title: NSLocalizedString("QR Scan", comment: "QR Scan"), symbol: "qrcode.viewfinder", selectedSymbol: "qrcode.viewfinder"),
        .init(title: NSLocalizedString("My QR", comment: "My QR"), symbol: "star.square.on.square", selectedSymbol: "star.square.on.square.fill"),
        .init(title: NSLocalizedString("Settings", comment: "Settings"), symbol: "gearshape", selectedSymbol: "gearshape.fill")
    ])

    private func setupViews() {
        let storyboard = UIStoryboard(name: "MainViewController", bundle: nil)

        // 탭 순서: 생성 → 스캔 → 내 QR → 설정
        let createVC = CreateQRHomeViewController()
        createVC.viewModel = viewModel

        let scanVC = ScanQRTabViewController.instantiateViewController(from: storyboard)
        scanVC.viewModel = viewModel

        let myQRVC = QRFolderListViewController()
        myQRVC.viewModel = viewModel

        let settingsVC = AppSettingTabViewController.instantiateViewController(from: storyboard)
        settingsVC.viewModel = viewModel

        let controllers: [UIViewController] = [createVC, scanVC, myQRVC, settingsVC]
        self.viewControllers = controllers

        // 시스템 탭바 대신 하단에 붙는 커스텀 탭바 사용
        tabBar.isHidden = true
        controllers.forEach { $0.additionalSafeAreaInsets.bottom = DSTabBarView.contentHeight }
        view.addSubview(dsTabBar)
        dsTabBar.snp.makeConstraints { $0.leading.trailing.bottom.equalToSuperview() }
        dsTabBar.onSelect = { [weak self] index in
            guard let self else { return }
            self.selectedIndex = index
            self.dsTabBar.setSelected(index)
        }

        dsTabBar.setSelected(selectedIndex)

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
        
        
    }
    
    // 키보드 내리기
    @objc func dismissKeyboard() {
        view.endEditing(true)
    }

    private func setupBehaviours() {
        addBehaviors([BackButtonEmptyTitleNavigationBarBehavior()])
    }
}
