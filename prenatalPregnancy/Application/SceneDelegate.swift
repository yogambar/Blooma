//
//  SceneDelegate.swift
//  prenatalPregnancy
//
//  Created by GEU on 30/01/26.
//

import UIKit
import FirebaseAuth

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?
    var dataModel: DataController!
    private var pregnancyProgressTimer: Timer?

    // MARK: - Scene Connection

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        let window = UIWindow(windowScene: windowScene)
        self.window = window

        // Always create DataController first — everything depends on it
        dataModel = DataController(
            userProfile: UserProfile(
                userId: UUID(),
                profileImageData: nil,
                name: "",
                email: nil,
                userName: "",
                password: "",
                age: 0,
                lmpDate: nil,
                eddDate: nil,
                gestationalWeek: 1,
                gestationalDay: 0,
                trimester: .first,
                medicalConditions: [],
                activityLevel: .low,
                hasAppleWatch: false,
                authProvider: .email,
                onboardingCompleted: false,
                onboardingStep: -1
            )
        )

        // Show a neutral launch screen immediately while Firebase resolves the
        // session from Keychain (typically < 200 ms on a real device).
        showLaunchPlaceholder()
        window.makeKeyAndVisible()

        // ── Single source of truth for session state ──────────────────────────
        // addStateDidChangeListener fires ONCE after Firebase reads the Keychain,
        // then on every subsequent sign-in/sign-out event.
        // We remove it after the first call so it only handles cold-launch routing.
        var authHandle: AuthStateDidChangeListenerHandle?
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, firebaseUser in
            guard let self else { return }

            // One-shot: detach immediately so future sign-in/out events
            // don't re-trigger cold-launch routing logic.
            if let handle = authHandle {
                Auth.auth().removeStateDidChangeListener(handle)
                authHandle = nil
            }

            DispatchQueue.main.async {
                if let firebaseUser = firebaseUser {
                    // ✅ Active Firebase session — persist the canonical UID and route in.
                    let userId = firebaseUser.uid
                    self.dataModel.currentUserId = userId
                    UserDefaults.standard.set(userId, forKey: "userId")
                    UserDefaults.standard.set(true,   forKey: "isLoggedIn")
                    UserDefaults.standard.set("email", forKey: "loginType")
                    print("✅ [SceneDelegate] Firebase session found — userId: \(userId)")
                    self.bootstrapLoggedInUser(userId: userId)
                } else {
                    // ❌ No active Firebase session — clear stale state and go to auth.
                    UserDefaults.standard.set(false, forKey: "isLoggedIn")
                    UserDefaults.standard.removeObject(forKey: "userId")
                    print("✅ [SceneDelegate] No Firebase session — routing to auth")
                    self.routeToAuth()
                }
            }
        }
    }

    // MARK: - Launch Placeholder

    /// Shown for the ~100–300 ms while Firebase reads the Keychain session.
    /// Matches the app's background so there is no flash.
    private func showLaunchPlaceholder() {
        let placeholder = UIViewController()
        placeholder.view.backgroundColor = UIColor(named: "LaunchBackground") ?? .systemBackground
        window?.rootViewController = placeholder
    }

    // MARK: - Auth Routing (not logged in)

    /// Single decision point for all non-logged-in routing:
    ///   hasSeenIntro = false → SplashViewController (logo + Lottie + Login)
    ///   hasSeenIntro = true  → LoginViewController directly (no animation)
    private func routeToAuth() {
        let hasSeenIntro = UserDefaults.standard.bool(forKey: "hasSeenIntro")

        if hasSeenIntro {
            print("✅ [SceneDelegate] Seen intro — showing Login directly")
            showLoginDirect()
        } else {
            print("✅ [SceneDelegate] First launch — showing Splash intro")
            showSplashIntro()
        }
    }

    // MARK: - Show Splash (first ever launch)

    private func showSplashIntro() {
        let storyboard = UIStoryboard(name: "SplashOnboarding", bundle: nil)

        guard let splashVC = storyboard.instantiateInitialViewController()
                as? SplashViewController else {
            print("❌ [SceneDelegate] Could not instantiate SplashViewController — falling back to login")
            showLoginDirect()
            return
        }

        splashVC.dataController = dataModel
        window?.rootViewController = splashVC
        print("✅ [SceneDelegate] Root set to SplashViewController")
    }

    // MARK: - Show Login Directly (seen intro, not logged in)

    func showLoginDirect() {
        let storyboard = UIStoryboard(name: "SplashOnboarding", bundle: nil)

        guard let loginVC = storyboard.instantiateViewController(
            withIdentifier: "OnboardingLoginVC"
        ) as? LoginViewController else {
            print("❌ [SceneDelegate] Could not find LoginViewController — check Storyboard ID")
            return
        }

        loginVC.dataController = dataModel

        window?.rootViewController = loginVC
        window?.installGlobalParticleOverlay(theme: dataModel.theme)
        window?.makeKeyAndVisible()
        print("✅ [SceneDelegate] Root set to LoginViewController")
    }

    // MARK: - Bootstrap (returning logged-in user)

    /// Full load: profile → progress → routine snapshot → listener → main app.
    /// Guarantees today's routine is cached BEFORE any viewWillAppear fires.
    private func bootstrapLoggedInUser(userId: String) {
        print("✅ [SceneDelegate] Bootstrapping logged-in user: \(userId)")

        // Step 1 — load onboarding status and step from Firestore in one go.
        // We need the REAL step from the server, not the empty-profile default.
        dataModel.profileFirestoreService.loadOnboardingStep(userId: userId) { [weak self] savedStep in
            guard let self else { return }

            dataModel.profileFirestoreService.onboardingCompleted(userId: userId) { [weak self] completed in
                guard let self else { return }

                // completed == nil → network unavailable, fall back to UserDefaults cache
                let isOnboardingDone = completed ?? UserDefaults.standard.bool(forKey: "onboardingCompleted")

                guard isOnboardingDone else {
                    print("✅ [SceneDelegate] Onboarding incomplete (step \(savedStep)) — resuming")
                    DispatchQueue.main.async { self.routeToOnboarding(at: savedStep) }
                    return
                }

                self.loadCompletedUser(userId: userId)
            }
        }
    }

    // MARK: - Route to Onboarding Step

    /// Presents the correct Personalisation VC for the given step index.
    /// step -1 or 0 → AgeVC, 1 → PregnancyDatesVC, 2 → MedicalCondVC, 3 → ActivityVC.
    func routeToOnboarding(at step: Int) {
        let storyboard = UIStoryboard(name: "Personalisation", bundle: nil)
        let identifier: String
        switch step {
        case 1:  identifier = "PregnancyDatesVC"
        case 2:  identifier = "MedicalCondVC"
        case 3:  identifier = "ActivityVC"
        default: identifier = "AgeVC"
        }
        let vc = storyboard.instantiateViewController(withIdentifier: identifier)
        // Inject dataController into each Personalisation VC type
        switch vc {
        case let v as AgeViewController:            v.dataController = dataModel
        case let v as PregnancyDatesViewController: v.dataController = dataModel
        case let v as MedicalCondViewController:    v.dataController = dataModel
        case let v as ActivityViewController:       v.dataController = dataModel
        default: break
        }
        window?.rootViewController = vc
        print("✅ [SceneDelegate] Root set to \(identifier)")
    }


    private func loadCompletedUser(userId: String) {
        dataModel.loadProfileFromFirestore { [weak self] profile in
            guard let self else { return }

            guard let profile else {
                print("❌ [SceneDelegate] Profile load failed — routing to auth")
                DispatchQueue.main.async { self.routeToAuth() }
                return
            }

            self.dataModel.userProfile = profile
            self.dataModel.refreshPregnancyProgressIfNeeded()

            Task { @MainActor [weak self] in
                guard let self else { return }

                // ⚡ Load progress + routine snapshot concurrently
                async let progressLoad: Void = self.dataModel.loadProgressFromFirestoreAsync()
                async let routineLoad: Void  = self.dataModel.loadTodayRoutineSnapshotAsync()
                _ = await (progressLoad, routineLoad)

                // ⚡ Prefetch all media in background while home screen renders
                let allItems = RoutineType.allCases.flatMap {
                    self.dataModel.getRoutineItems(for: $0, date: Date())
                }
                self.dataModel.prefetchAllMedia(for: allItems)
                self.dataModel.startProgressListener()
                self.schedulePregnancyProgressRefresh()

                print("✅ [SceneDelegate] Bootstrap complete — showing main app")
                self.showMainApp()
            }
        }
    }

    // MARK: - Show Main App

    func showMainApp() {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)

        guard let tabBarVC = storyboard.instantiateViewController(
            withIdentifier: "MainTabBarController"
        ) as? MainTabBarController else {
            print("❌ [SceneDelegate] Could not find MainTabBarController — check Storyboard ID")
            return
        }

        tabBarVC.dataController = dataModel
        dataModel.requestStartupTrackingPermissions()

        window?.rootViewController = tabBarVC
        window?.installGlobalParticleOverlay(theme: dataModel.theme)
        window?.makeKeyAndVisible()
        print("✅ [SceneDelegate] Root set to MainTabBarController")
    }

    // MARK: - Scene Lifecycle

    func sceneDidBecomeActive(_ scene: UIScene) {
        // No-op: pregnancy progress refresh handled in sceneWillEnterForeground (BUG-015)
    }

    func sceneWillResignActive(_ scene: UIScene) {}

    func sceneWillEnterForeground(_ scene: UIScene) {
        dataModel?.refreshPregnancyProgressIfNeeded()
        schedulePregnancyProgressRefresh()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        pregnancyProgressTimer?.invalidate()
        pregnancyProgressTimer = nil
    }

    func sceneDidDisconnect(_ scene: UIScene) {}

    // Keep for backward compatibility — called from some existing VCs
    func showOnboardingForExistingUser() {
        routeToAuth()
    }
}

// MARK: - Pregnancy Progress Timer

private extension SceneDelegate {
    func schedulePregnancyProgressRefresh() {
        pregnancyProgressTimer?.invalidate()
        guard let dataModel else { return }

        pregnancyProgressTimer = Timer.scheduledTimer(
            withTimeInterval: dataModel.secondsUntilNextISTMidnight(),
            repeats: false
        ) { [weak self] _ in
            self?.dataModel?.refreshPregnancyProgressIfNeeded()
            self?.schedulePregnancyProgressRefresh()
        }

        if let pregnancyProgressTimer {
            RunLoop.main.add(pregnancyProgressTimer, forMode: .common)
        }
    }
}
