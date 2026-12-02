//
//  MainTabBarController.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import UIKit

class MainTabBarController: UITabBarController {
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        
        let downloaderVC = DownloaderViewController()
        downloaderVC.view.backgroundColor = .systemBackground
        downloaderVC.title = "Downloader"
        downloaderVC.tabBarItem = UITabBarItem(title: "Downloader", image: UIImage(systemName: "arrow.down.circle"), tag: 0)
        
        let libraryVC = LibraryViewController()
        libraryVC.view.backgroundColor = .systemBackground
        libraryVC.title = "Library"
        libraryVC.tabBarItem = UITabBarItem(title: "Library", image: UIImage(systemName: "play.rectangle"), tag: 1)
        
        let settingsVC = SettingsViewController()
        settingsVC.view.backgroundColor = .systemBackground
        settingsVC.title = "Settings"
        settingsVC.tabBarItem = UITabBarItem(title: "Settings", image: UIImage(systemName: "gear"), tag: 2)
        
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithDefaultBackground()
        
        let navControllers = [
            UINavigationController(rootViewController: downloaderVC),
            UINavigationController(rootViewController: libraryVC),
            UINavigationController(rootViewController: settingsVC),
        ]
        
        for nav in navControllers {
            nav.navigationBar.prefersLargeTitles = false
            nav.navigationBar.standardAppearance = navAppearance
            nav.navigationBar.scrollEdgeAppearance = navAppearance
            nav.navigationBar.compactAppearance = navAppearance
        }
        
        viewControllers = navControllers
        self.selectedIndex = ConfigManager.shared.defaultTabIndex
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        checkConfiguration()
    }
    
    private func checkConfiguration() {
        if !ConfigManager.shared.isConfigured {
            let onboarding = OnboardingViewController()
            onboarding.onComplete = { [weak self] in
                self?.dismiss(animated: true)
            }
            present(onboarding, animated: true)
        }
    }
}
