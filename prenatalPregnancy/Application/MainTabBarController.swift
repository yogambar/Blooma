//
//  MainTabBarController.swift
//  prenatalPregnancy
//
//  Created by GEU on 13/02/26.
//

import UIKit

class MainTabBarController: UITabBarController {

    var dataController: DataController!

    override func viewDidLoad() {
        super.viewDidLoad()
        injectDataController()
        applyTheme()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (tabBarController: MainTabBarController, _) in
            tabBarController.applyTheme()
        }
    }

    private func injectDataController() {
        guard let dataController = dataController else {
            assertionFailure("DataController not set on MainTabBarController")
            return
        }

        viewControllers?.forEach { vc in
            if let nav = vc as? UINavigationController {
                nav.viewControllers.forEach { child in
                    
                    if let homeVC = child as? HomeViewController{
                        homeVC.dataController = dataController
                    }

                    if let progressInsightVC = child as? ProgressViewController{
                        progressInsightVC.dataController = dataController
                    }

                    if let routineVC = child as? RoutineViewController {
                        routineVC.dataController = dataController
                    }
                    
                    if let profileVC = child as? ProfileViewController {
                        profileVC.dataController = dataController
                    }
                    
                }
            }
        }
    }

    private func applyTheme() {
        guard let dataController else { return }
        let theme = dataController.theme
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = theme.glassStrong
        appearance.shadowColor = theme.glassBorderLight

        let normal = appearance.stackedLayoutAppearance.normal
        normal.iconColor = theme.primaryText
        normal.titleTextAttributes = [.foregroundColor: theme.primaryText]

        let selected = appearance.stackedLayoutAppearance.selected
        selected.iconColor = theme.accentPrimary
        selected.titleTextAttributes = [.foregroundColor: theme.accentPrimary]

        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.tintColor = theme.accentPrimary
        tabBar.unselectedItemTintColor = theme.primaryText
    }
}
