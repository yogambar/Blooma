//
//  SplashViewController.swift
//  Blooma
//
//  Created by ANOOP on 31/05/26.
//

import UIKit

class SplashViewController: UIViewController {

    @IBOutlet weak var logoImageView: UIImageView!

    // Injected from SceneDelegate
    var dataController: DataController!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("[Splash] viewDidLoad")
        print("[Splash] dataController: \(dataController == nil ? "NIL" : "injected")")
        print("[Splash] logoImageView: \(logoImageView == nil ? "NIL" : "connected")")
        if let dataController {
            applyAnimatedBackground(theme: dataController.theme)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        let hasSeenIntro = UserDefaults.standard.bool(forKey: "hasSeenIntro")
        let isLoggedIn   = UserDefaults.standard.bool(forKey: "isLoggedIn")

        print("[Splash] hasSeenIntro: \(hasSeenIntro) | isLoggedIn: \(isLoggedIn)")

        if isLoggedIn {
            // Should rarely reach here — SceneDelegate handles logged-in users
            // But just in case, go to main app
            print("[Splash] Already logged in — going to main app")
            goToMainApp()
        } else if hasSeenIntro {
            // Seen the animation before, not logged in — go straight to login
            print("[Splash] Seen intro before — going straight to login")
            goToLogin()
        } else {
            // First ever launch — play full animation sequence
            print("[Splash] First launch — playing logo animation")
            animateLogo()
        }
    }

    // MARK: - Logo Animation (first launch only)

    private func animateLogo() {
        // Short pause so user sees the logo before it animates
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            UIView.animate(
                withDuration: 0.5,
                delay: 0,
                usingSpringWithDamping: 0.8,
                initialSpringVelocity: 0.3,
                options: .curveEaseIn
            ) {
                self.logoImageView.transform = CGAffineTransform(scaleX: 0.001, y: 0.001)
                self.logoImageView.alpha = 0
            } completion: { _ in
                print("[Splash] Logo animation done — showing Lottie screen")
                self.showLottieScreen()
            }
        }
    }

    // MARK: - Navigation

    private func showLottieScreen() {
        let storyboard = UIStoryboard(name: "SplashOnboarding", bundle: nil)

        guard let lottieVC = storyboard.instantiateViewController(
            withIdentifier: "LottieAnimationVC"
        ) as? LottieAnimationViewController else {
            print("[Splash] Could not find LottieAnimationVC — check Storyboard ID")
            // Fallback: skip to login if Lottie VC can't be found
            goToLogin()
            return
        }

        lottieVC.dataController = dataController
        lottieVC.modalTransitionStyle  = .crossDissolve
        lottieVC.modalPresentationStyle = .fullScreen
        present(lottieVC, animated: true) {
            print("[Splash] LottieAnimationVC presented")
        }
    }

    private func goToLogin() {
        guard let scene  = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else {
            print("[Splash] Could not get window")
            return
        }

        let storyboard = UIStoryboard(name: "SplashOnboarding", bundle: nil)

        guard let loginVC = storyboard.instantiateViewController(
            withIdentifier: "OnboardingLoginVC"
        ) as? LoginViewController else {
            print("[Splash] Could not find LoginViewController — check Storyboard ID")
            return
        }

        loginVC.dataController = dataController

        UIView.transition(
            with: window,
            duration: 0.35,
            options: .transitionCrossDissolve,
            animations: nil
        ) { _ in
            window.rootViewController = loginVC
            print("[Splash] Root switched to LoginViewController")
        }
    }

    private func goToMainApp() {
        guard let scene  = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else {
            print("[Splash] Could not get window")
            return
        }

        let storyboard = UIStoryboard(name: "Main", bundle: nil)

        guard let tabBarVC = storyboard.instantiateViewController(
            withIdentifier: "MainTabBarController"
        ) as? MainTabBarController else {
            print("[Splash] Could not find MainTabBarController — check Storyboard ID in Main.storyboard")
            return
        }

        tabBarVC.dataController = dataController

        UIView.transition(
            with: window,
            duration: 0.35,
            options: .transitionCrossDissolve,
            animations: nil
        ) { _ in
            window.rootViewController = tabBarVC
            print("[Splash] Root switched to MainTabBarController")
        }
    }
}
