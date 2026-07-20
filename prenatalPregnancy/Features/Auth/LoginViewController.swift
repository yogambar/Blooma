//
//  LoginViewController.swift
//  Blooma
//
//  Created by ANOOP on 31/05/26.
//

import UIKit

class LoginViewController: UIViewController {

    // MARK: - Storyboard Outlets
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var emailField: UITextField!
    @IBOutlet weak var passwordField: UITextField!
    @IBOutlet weak var forgotButton: UIButton!
    @IBOutlet weak var loginButton: UIButton!
    @IBOutlet weak var googleButton: UIButton!
    @IBOutlet weak var appleButton: UIButton!
    @IBOutlet weak var dividerStack: UIStackView!
    @IBOutlet weak var createAccountButton: UIButton!
    @IBOutlet weak var containerViewBottomConstraint: NSLayoutConstraint!
    @IBOutlet weak var WelcomeBack: UILabel!
    @IBOutlet weak var subLabel: UILabel!
    @IBOutlet weak var welcomeBackBottomConstraint: NSLayoutConstraint!
    
    // MARK: - Forgot Password Outlets
    @IBOutlet weak var dimView: UIView!
    @IBOutlet weak var forgotSheetView: UIView!
    @IBOutlet weak var forgotSheetBottomConstraint: NSLayoutConstraint!
    @IBOutlet weak var forgotEmailField: UITextField!
    @IBOutlet weak var forgotSendButton: UIButton!
    @IBOutlet weak var forgotCancelButton: UIButton!
    @IBOutlet weak var forgotTitleLabel: UILabel!
    @IBOutlet weak var forgotSubLabel: UILabel!
    @IBOutlet weak var forgotHandleView: UIView!

    // MARK: - Properties
    var dataController: DataController!
    var onSignupDismissed: (() -> Void)?

    // MARK: - Private state
    private var isAnimatingIn = false

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("[LoginVC] viewDidLoad")
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll(theme: theme)
        setupTextFields()
        setupKeyboardObservers()
        setupDismissKeyboardGesture()
        setupForgotSheet()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (loginViewController: LoginViewController, _) in
            loginViewController.refreshTheme()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        print("[LoginVC] viewWillAppear — animated: \(animated)")
        refreshTheme()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        print("[LoginVC] viewDidAppear — animated: \(animated) | isAnimatingIn: \(isAnimatingIn)")
        guard !isAnimatingIn else {
            print("[LoginVC] Animation already in flight — skipping duplicate")
            return
        }
        triggerEntranceAnimation()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        print("[LoginVC] deinit")
    }

    // MARK: - Entrance Animation (public so LottieVC can call it directly)

    /// Resets the screen to its "off-screen" state then runs the full entrance animation.
    /// Safe to call from any context (viewDidAppear, onSignupDismissed callback, etc.).
    func triggerEntranceAnimation() {
        print("[LoginVC] triggerEntranceAnimation called")
        prepareForReappear()
        animateIn()
    }

    func prepareForReappear() {
        print("[LoginVC] prepareForReappear — resetting to off-screen state")
        containerViewBottomConstraint.constant = -(containerView.bounds.height + 60)
        welcomeBackBottomConstraint.constant   = 900
        containerView.alpha           = 0
        containerView.backgroundColor = .clear

        formElements().forEach {
            $0?.alpha     = 0
            $0?.transform = CGAffineTransform(translationX: 0, y: 28).scaledBy(x: 0.97, y: 0.97)
        }
        WelcomeBack.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        subLabel.alpha     = 0
        subLabel.transform = CGAffineTransform(translationX: 0, y: 10)
        view.layoutIfNeeded()
        print("[LoginVC] prepareForReappear — done")
    }

    private func animateIn() {
        guard !isAnimatingIn else {
            print("[LoginVC] animateIn guard hit — already animating, skipping")
            return
        }
        isAnimatingIn = true
        print("[LoginVC] animateIn — starting entrance sequence")

        let theme = dataController.theme

        // ── Step 1: Sheet rises with expo ease-out ──
        containerViewBottomConstraint.constant = 0
        containerView.alpha = 1

        CATransaction.begin()
        CATransaction.setAnimationTimingFunction(
            CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
        )
        UIView.animate(withDuration: 0.72, delay: 0.05, options: .beginFromCurrentState) {
            self.view.layoutIfNeeded()
            self.containerView.backgroundColor = theme.onboardingSurface
            self.containerView.layer.borderColor = theme.glassBorderLight.cgColor
        }
        CATransaction.commit()

        // ── Step 2: Micro-bounce after sheet settles ──
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
            UIView.animate(
                withDuration: 0.22, delay: 0,
                usingSpringWithDamping: 0.45, initialSpringVelocity: 0.6,
                options: .curveEaseOut
            ) {
                self.containerView.transform = CGAffineTransform(translationX: 0, y: -6)
            } completion: { _ in
                UIView.animate(
                    withDuration: 0.38, delay: 0,
                    usingSpringWithDamping: 0.55, initialSpringVelocity: 0,
                    options: .curveEaseOut
                ) {
                    self.containerView.transform = .identity
                }
            }
        }

        // ── Step 3: "Welcome Back" glides in ──
        welcomeBackBottomConstraint.constant = -40
        CATransaction.begin()
        CATransaction.setAnimationTimingFunction(
            CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
        )
        UIView.animate(withDuration: 0.68, delay: 0.28, options: .beginFromCurrentState) {
            self.view.layoutIfNeeded()
        }
        CATransaction.commit()

        UIView.animate(
            withDuration: 0.55, delay: 0.52,
            usingSpringWithDamping: 0.72, initialSpringVelocity: 0.2,
            options: .curveEaseOut
        ) {
            self.WelcomeBack.transform = .identity
        }

        UIView.animate(withDuration: 0.45, delay: 0.70, options: .curveEaseOut) {
            self.subLabel.alpha     = 1
            self.subLabel.transform = .identity
        }

        // ── Step 4: Form elements ribbon in ──
        let totalDelay = formElements().enumerated().reduce(0.0) { maxDelay, pair in
            let (index, el) = pair
            guard let el else { return maxDelay }
            let delay = 0.58 + Double(index) * 0.055
            UIView.animate(
                withDuration: 0.52, delay: delay,
                usingSpringWithDamping: 0.80, initialSpringVelocity: 0.15,
                options: .curveEaseOut
            ) {
                el.alpha     = 1
                el.transform = .identity
            }
            return delay + 0.52
        }

        // ── Clear in-flight flag after all animations complete ──
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDelay) {
            self.isAnimatingIn = false
            print("[LoginVC] animateIn — sequence complete, flag cleared")
        }
    }

    private func formElements() -> [UIView?] {
        [emailField, passwordField, forgotButton,
         loginButton, dividerStack, googleButton, appleButton, createAccountButton]
    }

    // MARK: - TextField Setup

    private func setupTextFields() {
        emailField.delegate    = self
        passwordField.delegate = self
        emailField.returnKeyType    = .next
        passwordField.returnKeyType = .done
    }

    // MARK: - Keyboard

    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardWillShow(_:)),
            name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    private func setupDismissKeyboardGesture() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    @objc private func dismissKeyboard() { view.endEditing(true) }

    @objc private func keyboardWillShow(_ notification: Notification) {
        guard let userInfo    = notification.userInfo,
              let kbFrame     = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
              let duration    = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval
        else { return }

        let keyboardTop = view.frame.height - kbFrame.height
        let activeField: UITextField? = emailField.isFirstResponder ? emailField :
                                        passwordField.isFirstResponder ? passwordField : nil
        guard let field = activeField else { return }

        let fieldBottom = containerView.frame.minY + field.frame.maxY + 24
        guard fieldBottom > keyboardTop else { return }

        let curve = keyboardAnimationOptions(from: userInfo)
        UIView.animate(withDuration: duration, delay: 0, options: curve) {
            self.view.transform = CGAffineTransform(translationX: 0, y: -(fieldBottom - keyboardTop))
        }
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval
        else { return }
        let curve = keyboardAnimationOptions(from: userInfo)
        UIView.animate(withDuration: duration, delay: 0, options: curve) {
            self.view.transform = .identity
        }
    }

    private func keyboardAnimationOptions(from userInfo: [AnyHashable: Any]) -> UIView.AnimationOptions {
        guard let curveValue = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt else {
            return [.curveEaseInOut, .beginFromCurrentState]
        }
        return [UIView.AnimationOptions(rawValue: curveValue << 16), .beginFromCurrentState]
    }

    // MARK: - Styling

    private func refreshTheme() {
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll(theme: theme)
        styleForgotSheet(theme: theme)
    }

    private func styleAll(theme: AppTheme) {
        styleLabels(theme: theme)
        styleContainer(theme: theme)
        styleTextField(emailField,    placeholder: "Email or phone number", icon: "envelope",         theme: theme)
        styleTextField(passwordField, placeholder: "Password", icon: "lock", isSecure: true, theme: theme)
        styleForgotButton(theme: theme)
        styleLoginButton(theme: theme)
        styleSocialButton(googleButton, theme: theme, isApple: false)
        styleSocialButton(appleButton,  theme: theme, isApple: true)
        styleCreateAccountButton(theme: theme)
    }
    
    private func styleLabels(theme: AppTheme) {
        WelcomeBack.font      = BloomaType.hero
        WelcomeBack.textColor = theme.primaryText
        WelcomeBack.text      = "Welcome Back"

        subLabel.font      = BloomaType.subtitle
        subLabel.textColor = theme.secondaryText
        subLabel.text      = "Let's continue your journey today"
    }

    private func styleContainer(theme: AppTheme) {
        containerView.applyBloomaSheet(theme: theme)
    }

    private func styleTextField(
        _ field: UITextField,
        placeholder: String,
        icon: String,
        isSecure: Bool = false,
        theme: AppTheme
    ) {
        field.applyBloomaInput(theme: theme, placeholder: placeholder, icon: icon, isSecure: isSecure)
    }

    private func styleForgotButton(theme: AppTheme) {
        forgotButton.setTitleColor(theme.accentSecondary, for: .normal)
        forgotButton.titleLabel?.font = BloomaType.caption
    }

    private func styleLoginButton(theme: AppTheme) {
        loginButton.applyBloomaPrimaryButton(theme: theme)
    }

    private func styleSocialButton(_ button: UIButton, theme: AppTheme, isApple: Bool) {
        if isApple {
            button.backgroundColor   = theme.primaryText
            button.setTitleColor(theme.backgroundGradientStart, for: .normal)
            button.layer.borderColor = theme.glassBorderStrong.cgColor
            button.layer.shadowColor = theme.shadowSoft.cgColor
            let config = UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            button.setImage(UIImage(systemName: "apple.logo", withConfiguration: config), for: .normal)
            button.tintColor = theme.backgroundGradientStart
        } else {
            button.backgroundColor   = theme.buttonGlassBackground
            button.layer.borderColor = theme.buttonGlassBorder.cgColor
            button.layer.shadowColor = theme.shadowSoft.cgColor
            let image = UIImage(named: "googleLogo")
            let resizedImage = image?.preparingThumbnail(of: CGSize(width: 20, height: 20))
            button.setImage(resizedImage, for: .normal)
            button.tintColor = nil
        }

        var config = UIButton.Configuration.plain()
        config.imagePadding = 6
        config.baseForegroundColor = isApple ? theme.backgroundGradientStart : theme.primaryText
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs; a.font = BloomaType.smallButton; return a
        }
        button.configuration = config

        button.layer.cornerRadius  = 13
        button.layer.borderWidth   = 1.5
        button.layer.masksToBounds = false
        button.layer.shadowOffset  = CGSize(width: 0, height: 4)
        button.layer.shadowOpacity = 1
        button.layer.shadowRadius  = 12
    }

    private func styleCreateAccountButton(theme: AppTheme) {
        createAccountButton.applyBloomaSecondaryButton(theme: theme)
        createAccountButton.setConfiguredTitleColor(theme.primaryText)
    }

    // MARK: - Button Press Animations

    @IBAction func loginTouchDown(_ sender: UIButton)  { animatePress(sender, down: true,  shadowHeight: 5) }
    @IBAction func loginTouchUp(_ sender: UIButton)    { animatePress(sender, down: false, shadowHeight: 5) }
    @IBAction func socialTouchDown(_ sender: UIButton) { animatePress(sender, down: true,  shadowHeight: 4) }
    @IBAction func socialTouchUp(_ sender: UIButton)   { animatePress(sender, down: false, shadowHeight: 4) }
    @IBAction func createTouchDown(_ sender: UIButton) { animatePress(sender, down: true,  shadowHeight: 4) }
    @IBAction func createTouchUp(_ sender: UIButton)   { animatePress(sender, down: false, shadowHeight: 4) }

    private func animatePress(_ button: UIButton, down: Bool, shadowHeight: CGFloat) {
        UIView.animate(withDuration: 0.12, delay: 0,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            button.transform           = down ? CGAffineTransform(translationX: 0, y: shadowHeight - 1) : .identity
            button.layer.shadowOffset  = CGSize(width: 0, height: down ? 1 : shadowHeight)
        }
    }

    // MARK: - Actions

    @IBAction func loginTapped(_ sender: UIButton) {
        view.endEditing(true)
        guard let email    = emailField.text?.trimmingCharacters(in: .whitespaces), !email.isEmpty,
              let password  = passwordField.text, !password.isEmpty
        else {
            shakeField(email: emailField.text?.isEmpty ?? true)
            return
        }

        setLoading(true)

        let isEmail     = email.contains("@")
        let credentials = LoginCredentials(
            username: isEmail ? nil  : email,
            email:    isEmail ? email : nil,
            password: password
        )

        dataController.loginWithUsername(credentials: credentials) { [weak self] result, state in
            guard let self else { return }
            DispatchQueue.main.async {
                self.setLoading(false)
                switch result {
                case .success:
                    UserDefaults.standard.set(true, forKey: "isLoggedIn")
                    UserDefaults.standard.set("email", forKey: "loginType")
                    print("[LoginVC] Login success — state: \(state)")
                    state == .newUser ? self.navigateToOnboarding() : self.goToHome()
                case .failure(let error):
                    self.shake(self.passwordField)
                    // Provider conflict takes priority — guide user to the right method
                    if let conflict = error as? AccountProviderConflict {
                        self.showAlert(title: "Use a Different Sign-In Method",
                                       message: conflict.errorDescription ?? "Please use the correct sign-in method.")
                        return
                    }
                    let message: String
                    if let loginError = error as? LoginError {
                        switch loginError {
                        case .userNotFound:  message = "No account found. Please create one."
                        case .wrongPassword: message = "Incorrect password. Try again."
                        default:             message = loginError.localizedDescription
                        }
                    } else {
                        message = error.localizedDescription
                    }
                    print("[LoginVC] Login failed: \(error)")
                    self.showAlert(title: "Login Failed", message: message)
                }
            }
        }
    }

    @IBAction func googleTapped(_ sender: UIButton) {
        dataController.signInWithGoogle(from: self) { [weak self] result, state in
            guard let self else { return }
            DispatchQueue.main.async {
                switch result {
                case .success:
                    UserDefaults.standard.set(true, forKey: "isLoggedIn")
                    UserDefaults.standard.set("google", forKey: "loginType")
                    print("[LoginVC] Google sign-in success — state: \(state)")
                    state == .newUser ? self.navigateToOnboarding() : self.goToHome()
                case .failure(let error):
                    print("[LoginVC] Google sign-in failed: \(error)")
                    if let conflict = error as? AccountProviderConflict {
                        self.showAlert(title: "Use a Different Sign-In Method", message: conflict.errorDescription ?? "Please use the correct sign-in method.")
                    } else {
                        self.showAlert(title: "Google Sign-In Failed", message: error.localizedDescription)
                    }
                }
            }
        }
    }

    @IBAction func appleTapped(_ sender: UIButton) {
        // Apple Sign-In requires the "Sign In with Apple" capability to be enabled
        // in the Xcode project's Signing & Capabilities tab before full wiring.
        // The conflict-detection and provider-persistence infrastructure is ready.
        showAlert(title: "Apple Sign-In", message: "Apple Sign-In will be available in the next build. Please use Google or email sign-in for now.")
    }

    @IBAction func createAccountTapped(_ sender: UIButton) {
        print("[LoginVC] createAccountTapped — presenting SignupVC")
        let storyboard = UIStoryboard(name: "SplashOnboarding", bundle: nil)
        guard let signupVC = storyboard.instantiateViewController(
            withIdentifier: "OnboardingSignupVC"
        ) as? SignupViewController else {
            print("[LoginVC] Could not find OnboardingSignupVC — check Storyboard ID")
            return
        }
        signupVC.dataController         = dataController
        signupVC.modalTransitionStyle   = .crossDissolve
        signupVC.modalPresentationStyle = .overFullScreen

        // ── KEY FIX (BUG-003) ──
        // `overFullScreen` does NOT call LoginVC's viewDidAppear on dismiss.
        // We hand SignupVC a callback; it calls it after its exit animation is done.
        // LoginVC then manually re-runs its entrance animation — guaranteed, clean.
        signupVC.onDismiss = { [weak self] in
            print("[LoginVC] onDismiss callback received from SignupVC — re-animating")
            self?.triggerEntranceAnimation()
        }

        present(signupVC, animated: true) {
            print("[LoginVC] SignupVC presented")
        }
    }

    // MARK: - Navigation

    private func navigateToOnboarding() {
        print("[LoginVC] navigateToOnboarding")
        guard let scene  = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let sceneDelegate = scene.delegate as? SceneDelegate else { return }
        sceneDelegate.routeToOnboarding(at: -1)
    }


    private func goToHome() {
        print("[LoginVC] goToHome — loading profile")
        setLoading(true)
        dataController.loadProfileFromFirestore { [weak self] profile in
            guard let self else { return }
            if let profile { self.dataController.userProfile = profile }

            self.dataController.loadTodayRoutineSnapshot {
                DispatchQueue.main.async {
                    self.dataController.startProgressListener()
                    self.setLoading(false)
                    print("[LoginVC] Profile loaded — transitioning to TabBar")

                    guard let scene  = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                          let window = scene.windows.first else { return }

                    let storyboard = UIStoryboard(name: "Main", bundle: nil)
                    guard let tabBarVC = storyboard.instantiateViewController(
                        withIdentifier: "MainTabBarController"
                    ) as? MainTabBarController else { return }

                    tabBarVC.dataController = self.dataController
                    UIView.transition(with: window, duration: 0.4, options: .transitionCrossDissolve) {
                        window.rootViewController = tabBarVC
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func setLoading(_ loading: Bool) {
        loginButton.isEnabled = !loading
        loginButton.setTitle(loading ? "Logging in..." : "Login", for: .normal)
        loginButton.alpha = loading ? 0.7 : 1.0
    }

    private func shakeField(email: Bool) { shake(email ? emailField : passwordField) }

    private func shake(_ view: UIView) {
        let animation     = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.values  = [-8, 8, -6, 6, -3, 3, 0]
        animation.duration = 0.4
        view.layer.add(animation, forKey: "shake")
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITextFieldDelegate

extension LoginViewController: UITextFieldDelegate {

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == forgotEmailField {
            forgotSendTapped(forgotSendButton)
            return true
        } else if textField == emailField {
            passwordField.becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
            loginTapped(loginButton)
        }
        return true
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        UIView.animate(withDuration: 0.2) {
            textField.layer.borderColor = self.dataController.theme.accentPrimary.cgColor
            textField.layer.borderWidth = 2
        }
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        UIView.animate(withDuration: 0.2) {
            textField.layer.borderColor = self.dataController.theme.inputGlassBorder.cgColor
            textField.layer.borderWidth = 1.5
        }
    }
}
