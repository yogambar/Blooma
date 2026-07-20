//
//  SignupViewController.swift
//  Blooma
//

import UIKit
import FirebaseAuth

class SignupViewController: UIViewController {

    // MARK: - Outlets

    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var containerBottomConstraint: NSLayoutConstraint!

    @IBOutlet weak var welcomeLabel: UILabel!
    @IBOutlet weak var welcomeLabelTopConstraint: NSLayoutConstraint!
    @IBOutlet weak var subLabel: UILabel!

    @IBOutlet weak var nameField: UITextField!
    @IBOutlet weak var emailField: UITextField!
    @IBOutlet weak var passwordField: UITextField!
    @IBOutlet weak var confirmPasswordField: UITextField!

    @IBOutlet weak var strengthBar1: UIView!
    @IBOutlet weak var strengthBar2: UIView!
    @IBOutlet weak var strengthBar3: UIView!
    @IBOutlet weak var strengthBar4: UIView!

    @IBOutlet weak var signupButton: UIButton!
    @IBOutlet weak var googleButton: UIButton!
    @IBOutlet weak var appleButton: UIButton!
    @IBOutlet weak var dividerStack: UIStackView!

    @IBOutlet weak var termsTextView: UITextView!
    @IBOutlet weak var signInTextView: UITextView!

    // MARK: - Injected

    var dataController: DataController!
    var onDismiss: (() -> Void)?

    // MARK: - Private

    private var strengthBars: [UIView] = []
    private var isAnimatingIn = false
    private var pendingName: String?
    private var pendingEmail: String?
    private var pendingPassword: String?
    private var generatedOTP: String?
    private var otpCreatedAt: Date?
    private var otpFields: [UITextField] = []
    private weak var otpPopup: OTPVerificationViewController?
    private var isProcessingOTP = false
    private var resendTimer: Timer?
    private var resendSecondsRemaining = 0
    private weak var loadingAlert: UIAlertController?

    private let otpValidity: TimeInterval = 15 * 60
    private let resendCooldown = 60

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("🟣 [SignupVC] viewDidLoad")
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        strengthBars = [strengthBar1, strengthBar2, strengthBar3, strengthBar4]
        styleAll(theme: theme)
        setupTextFields()
        setupKeyboardObservers()
        setupDismissKeyboardGesture()
        setupLegalTextViews()
        view.layoutIfNeeded()
        prepareForAnimation()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (vc: SignupViewController, _) in
            vc.refreshTheme()
        }
        print("🟣 [SignupVC] viewDidLoad — complete")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        print("🟣 [SignupVC] viewWillAppear — animated: \(animated)")
        refreshTheme()
        prepareForAnimation()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        print("🟣 [SignupVC] viewDidAppear — animated: \(animated) | isAnimatingIn: \(isAnimatingIn)")
        guard !isAnimatingIn else {
            print("🟣 [SignupVC] Animation already in flight — skipping duplicate")
            return
        }
        animateIn()
    }

    deinit {
        resendTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        print("🟣 [SignupVC] deinit")
    }

    // MARK: - Prepare

    private func prepareForAnimation() {
        print("🟣 [SignupVC] prepareForAnimation — resetting to off-screen state")
        containerView.backgroundColor = .clear
        containerBottomConstraint.constant = -510

        welcomeLabel.alpha     = 0
        welcomeLabel.transform = CGAffineTransform(translationX: 0, y: 30)
        subLabel.alpha         = 0
        subLabel.transform     = CGAffineTransform(translationX: 0, y: 20)

        allFormElements().forEach {
            $0.alpha     = 0
            $0.transform = CGAffineTransform(translationX: 0, y: 20)
        }

        view.layoutIfNeeded()
        print("🟣 [SignupVC] prepareForAnimation — done")
    }

    // MARK: - Animate In

    private func animateIn() {
        isAnimatingIn = true
        print("🟣 [SignupVC] animateIn — starting entrance sequence")

        containerBottomConstraint.constant = 0
        UIView.animate(
            withDuration: 0.6, delay: 0,
            usingSpringWithDamping: 0.78, initialSpringVelocity: 0.3,
            options: .curveEaseOut
        ) {
            self.view.layoutIfNeeded()
        } completion: { _ in
            UIView.animate(withDuration: 0.22) {
                self.containerView.backgroundColor = self.dataController.theme.onboardingSurface
            } completion: { _ in
                self.welcomeLabelTopConstraint.constant = 40
                UIView.animate(
                    withDuration: 0.55, delay: 0,
                    usingSpringWithDamping: 0.65, initialSpringVelocity: 0.4,
                    options: .curveEaseOut
                ) {
                    self.welcomeLabel.alpha     = 1
                    self.welcomeLabel.transform = .identity
                    self.view.layoutIfNeeded()
                }

                UIView.animate(
                    withDuration: 0.45, delay: 0.08,
                    options: .curveEaseOut
                ) {
                    self.subLabel.alpha     = 1
                    self.subLabel.transform = .identity
                } completion: { _ in
                    self.bounceFormIn()
                }
            }
        }
    }

    private func bounceFormIn() {
        print("🟣 [SignupVC] bounceFormIn — staggering \(allFormElements().count) elements")
        let elements = allFormElements()
        elements.enumerated().forEach { index, view in
            let delay = Double(index) * 0.07
            UIView.animate(
                withDuration: 0.45, delay: delay,
                usingSpringWithDamping: 0.74, initialSpringVelocity: 0.3,
                options: .curveEaseOut
            ) {
                view.alpha     = 1
                view.transform = .identity
            }
        }

        let totalDuration = Double(elements.count) * 0.07 + 0.45
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDuration) {
            self.isAnimatingIn = false
            print("🟣 [SignupVC] animateIn — sequence complete, flag cleared")
        }
    }

    private func allFormElements() -> [UIView] {
        [nameField, emailField, passwordField,
         strengthBar1, strengthBar2, strengthBar3, strengthBar4,
         confirmPasswordField, signupButton,
         dividerStack,
         googleButton, appleButton,
         termsTextView, signInTextView].compactMap { $0 }
    }

    // MARK: - Animate Out

    func animateOut(completion: @escaping () -> Void) {
        print("🟣 [SignupVC] animateOut — starting exit sequence")
        UIView.animate(withDuration: 0.18) {
            self.welcomeLabel.alpha = 0
            self.subLabel.alpha     = 0
        }

        allFormElements().enumerated().forEach { index, view in
            UIView.animate(
                withDuration: 0.22, delay: Double(index) * 0.025,
                options: .curveEaseIn
            ) {
                view.alpha     = 0
                view.transform = CGAffineTransform(translationX: 0, y: -20)
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
            self.containerBottomConstraint.constant = -500
            UIView.animate(
                withDuration: 0.48, delay: 0,
                usingSpringWithDamping: 0.88, initialSpringVelocity: 0.2,
                options: .curveEaseIn
            ) {
                self.view.layoutIfNeeded()
            } completion: { _ in
                print("🟣 [SignupVC] animateOut — complete, calling completion handler")
                completion()
            }
        }
    }

    // MARK: - Styling

    private func refreshTheme() {
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll(theme: theme)
        setupLegalTextViews()
        updateStrengthBars(score: passwordScore(passwordField.text ?? ""))
    }

    private func styleAll(theme: AppTheme) {
        styleContainer(theme: theme)
        styleLabels(theme: theme)
        styleTextField(nameField,            placeholder: "Full name",        icon: "person",        theme: theme)
        styleTextField(emailField,           placeholder: "Email address",    icon: "envelope",      theme: theme)
        styleTextField(passwordField,        placeholder: "Password",         icon: "lock",          isSecure: true, theme: theme)
        styleTextField(confirmPasswordField, placeholder: "Confirm password", icon: "lock.rotation", isSecure: true, theme: theme)
        styleStrengthBars(theme: theme)
        styleSignupButton(theme: theme)
        styleSocialButton(googleButton, theme: theme, isApple: false)
        styleSocialButton(appleButton,  theme: theme, isApple: true)
    }

    private func styleContainer(theme: AppTheme) {
        containerView.applyBloomaSheet(theme: theme)
    }

    private func styleLabels(theme: AppTheme) {
        welcomeLabel.font      = BloomaType.hero
        welcomeLabel.textColor = theme.primaryText
        welcomeLabel.text      = "Let's begin your journey"

        subLabel.font      = BloomaType.subtitle
        subLabel.textColor = theme.secondaryText
        subLabel.text      = "Designed around what matters most"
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

    private func styleStrengthBars(theme: AppTheme) {
        strengthBars.forEach {
            $0.backgroundColor    = theme.accentPrimary.withAlphaComponent(0.12)
            $0.layer.cornerRadius = 2
        }
        passwordField.addTarget(self, action: #selector(passwordChanged(_:)), for: .editingChanged)
    }

    private func styleSignupButton(theme: AppTheme) {
        signupButton.applyBloomaPrimaryButton(theme: theme)
    }

    private func styleSocialButton(_ button: UIButton, theme: AppTheme, isApple: Bool) {
        if isApple {
            button.backgroundColor   = theme.primaryText
            button.layer.borderColor = theme.glassBorderStrong.cgColor
            button.layer.shadowColor = theme.shadowSoft.cgColor
            let cfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            button.setImage(UIImage(systemName: "apple.logo", withConfiguration: cfg), for: .normal)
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
        config.imagePadding        = 6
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

    // MARK: - TextField Setup

    private func setupTextFields() {
        [nameField, emailField, passwordField, confirmPasswordField].forEach { $0?.delegate = self }
        nameField.returnKeyType            = .next
        emailField.returnKeyType           = .next
        passwordField.returnKeyType        = .next
        confirmPasswordField.returnKeyType = .done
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
        guard let info     = notification.userInfo,
              let kbFrame  = info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval
        else { return }

        let activeField = [nameField, emailField, passwordField, confirmPasswordField]
            .first(where: { $0?.isFirstResponder == true }) ?? nil
        guard let field = activeField else { return }

        let keyboardTop = view.frame.height - kbFrame.height
        let fieldBottom = containerView.frame.minY + field.frame.maxY + 24
        guard fieldBottom > keyboardTop else { return }

        UIView.animate(withDuration: duration, delay: 0, options: keyboardCurve(from: info)) {
            self.view.transform = CGAffineTransform(translationX: 0, y: -(fieldBottom - keyboardTop))
        }
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        guard let info     = notification.userInfo,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval
        else { return }
        UIView.animate(withDuration: duration, delay: 0, options: keyboardCurve(from: info)) {
            self.view.transform = .identity
        }
    }

    private func keyboardCurve(from info: [AnyHashable: Any]) -> UIView.AnimationOptions {
        guard let v = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt else {
            return [.curveEaseInOut, .beginFromCurrentState]
        }
        return [UIView.AnimationOptions(rawValue: v << 16), .beginFromCurrentState]
    }

    // MARK: - Password Strength

    @objc private func passwordChanged(_ field: UITextField) {
        updateStrengthBars(score: passwordScore(field.text ?? ""))
    }

    private func passwordScore(_ pw: String) -> Int {
        var s = 0
        if pw.count >= 8  { s += 1 }
        if pw.count >= 12 { s += 1 }
        if pw.rangeOfCharacter(from: .decimalDigits) != nil { s += 1 }
        let special = CharacterSet.letters.union(.decimalDigits).inverted
        if pw.rangeOfCharacter(from: special) != nil { s += 1 }
        return min(s, 4)
    }

    private func updateStrengthBars(score: Int) {
        let theme  = dataController.theme
        let colors = [UIColor(hex: "#FF6B6B"),
                      UIColor(hex: "#FFB347"),
                      theme.accentPrimary,
                      UIColor(hex: "#51CF66")]
        strengthBars.enumerated().forEach { i, bar in
            UIView.animate(withDuration: 0.25) {
                bar.backgroundColor = i < score
                    ? colors[score - 1].withAlphaComponent(0.85)
                    : theme.accentPrimary.withAlphaComponent(0.12)
            }
        }
    }

    // MARK: - Button Press Animations

    @IBAction func signupTouchDown(_ sender: UIButton) { press(sender, down: true,  s: 5) }
    @IBAction func signupTouchUp(_ sender: UIButton)   { press(sender, down: false, s: 5) }
    @IBAction func socialTouchDown(_ sender: UIButton) { press(sender, down: true,  s: 4) }
    @IBAction func socialTouchUp(_ sender: UIButton)   { press(sender, down: false, s: 4) }

    private func press(_ btn: UIButton, down: Bool, s: CGFloat) {
        UIView.animate(withDuration: 0.12, delay: 0,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            btn.transform          = down ? CGAffineTransform(translationX: 0, y: s - 1) : .identity
            btn.layer.shadowOffset = CGSize(width: 0, height: down ? 1 : s)
        }
    }

    // MARK: - Actions

    @IBAction func signupTapped(_ sender: UIButton) {
        view.endEditing(true)

        let name    = nameField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let email   = emailField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let pw      = passwordField.text ?? ""
        let confirm = confirmPasswordField.text ?? ""

        guard !name.isEmpty,
              !email.isEmpty,
              isValidEmail(email),
              !pw.isEmpty,
              pw.count >= 8,
              pw == confirm else {
            showAlert(
                title: "Invalid Information",
                message: "Please complete all required fields correctly."
            )
            return
        }

        pendingName     = name
        pendingEmail    = email.lowercased()
        pendingPassword = pw
        generateNewOTP()
        sendCurrentOTP(isResend: false)
    }

    private func isValidEmail(_ email: String) -> Bool {
        let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return NSPredicate(format: "SELF MATCHES[c] %@", pattern).evaluate(with: email)
    }

    private func generateNewOTP() {
        generatedOTP = String(format: "%06d", Int.random(in: 0...999_999))
        otpCreatedAt = Date()
    }

    private func sendCurrentOTP(isResend: Bool) {
        guard let email = pendingEmail, let otp = generatedOTP else { return }

        showLoading(message: "Sending verification code...")
        EmailJSClient.sendOTP(email: email, passcode: otp, time: "15 minutes") { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.dismissLoading { [weak self] in
                    guard let self else { return }
                    switch result {
                    case .success:
                        self.showOTPVerificationAlert(email: email)
                        self.startResendCountdown()
                    case .failure(let error):
                        print("🟣 [SignupVC] EmailJS failed: \(error)")
                        if isResend {
                            self.otpCreatedAt = nil
                        } else {
                            self.clearPendingSignup()
                        }
                        self.showAlert(
                            title: "Oops!",
                            message: "We couldn't send your verification code right now. Please try again in a few moments."
                        )
                    }
                }
            }
        }
    }

    private func showOTPVerificationAlert(email: String) {
        isProcessingOTP = false

        let popup = OTPVerificationViewController(email: email, accentColor: dataController.theme.accentSecondary)
        popup.onCancel = { [weak self] in
            self?.clearPendingSignup()
        }
        popup.onResend = { [weak self] in
            self?.resendCode()
        }
        popup.onCodeCompleted = { [weak self] _ in
            self?.validateEnteredOTP()
        }
        popup.modalPresentationStyle = .overFullScreen
        popup.modalTransitionStyle = .crossDissolve

        popup.loadViewIfNeeded()
        otpPopup = popup
        otpFields = popup.otpFields
        present(popup, animated: true)
    }

    private func resendCode() {
        guard resendSecondsRemaining == 0 else { return }

        let sendNewCode = { [weak self] in
            guard let self else { return }
            self.otpPopup = nil
            self.generateNewOTP()
            self.sendCurrentOTP(isResend: true)
        }

        if let otpPopup {
            otpPopup.dismiss(animated: true, completion: sendNewCode)
        } else {
            sendNewCode()
        }
    }

    private func startResendCountdown() {
        resendTimer?.invalidate()
        resendSecondsRemaining = resendCooldown
        updateResendAction()
        resendTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            self.resendSecondsRemaining -= 1
            self.updateResendAction()
            if self.resendSecondsRemaining <= 0 { timer.invalidate() }
        }
    }

    private func updateResendAction() {
        otpPopup?.updateResend(secondsRemaining: resendSecondsRemaining)
    }

    private func validateEnteredOTP() {
        guard !isProcessingOTP, otpFields.allSatisfy({ $0.text?.count == 1 }) else { return }
        isProcessingOTP = true
        let enteredOTP  = otpFields.compactMap(\.text).joined()

        guard let createdAt = otpCreatedAt,
              Date().timeIntervalSince(createdAt) <= otpValidity else {
            isProcessingOTP = false
            showExpiredCodeAlert()
            return
        }

        guard enteredOTP == generatedOTP else {
            isProcessingOTP = false
            let alert = UIAlertController(
                title: "Invalid Code",
                message: "The verification code you entered is incorrect. Please try again.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
                self?.clearOTPFields()
            })
            otpPopup?.present(alert, animated: true)
            return
        }

        otpPopup?.dismiss(animated: true) { [weak self] in
            guard let self else { return }
            self.otpPopup = nil
            self.showLoading(message: "Verifying...")
            self.createFirebaseAccount()
        }
    }

    private func showExpiredCodeAlert() {
        let alert = UIAlertController(
            title: "Code Expired",
            message: "This verification code has expired. Please request a new code.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { [weak self] _ in
            self?.otpPopup?.dismiss(animated: true) { [weak self] in
                self?.clearPendingSignup()
            }
        })
        alert.addAction(UIAlertAction(title: "Resend Code", style: .default) { [weak self] _ in
            guard let self else { return }
            self.otpPopup?.dismiss(animated: true) { [weak self] in
                guard let self else { return }
                self.resendSecondsRemaining = 0
                self.otpPopup = nil
                self.resendCode()
            }
        })
        otpPopup?.present(alert, animated: true)
    }

    private func clearOTPFields() {
        otpPopup?.clearAndFocus()
    }

    private func clearPendingSignup() {
        resendTimer?.invalidate()
        resendTimer    = nil
        pendingName    = nil
        pendingEmail   = nil
        pendingPassword = nil
        generatedOTP   = nil
        otpCreatedAt   = nil
        otpFields.removeAll()
        otpPopup        = nil
        isProcessingOTP = false
    }

    private func createFirebaseAccount() {
        guard let name     = pendingName,
              let email    = pendingEmail,
              let password = pendingPassword else {
            dismissLoading()
            clearPendingSignup()
            return
        }

        Auth.auth().createUser(withEmail: email, password: password) { [weak self] result, error in
            guard let self else { return }

            if let error {
                DispatchQueue.main.async {
                    self.dismissLoading { [weak self] in
                        self?.showAlert(
                            title: "Sign-Up Failed",
                            message: self?.signupErrorMessage(for: error) ?? error.localizedDescription
                        )
                    }
                }
                return
            }

            guard let user = result?.user else {
                DispatchQueue.main.async {
                    self.dismissLoading { [weak self] in
                        self?.showAlert(title: "Sign-Up Failed", message: RegistrationError.unknown.localizedDescription)
                    }
                }
                return
            }

            user.sendEmailVerification { error in
                if let error {
                    print("[SignupVC] Firebase verification email failed: \(error.localizedDescription)")
                }
            }

            let profile = UserProfile(
                userId: UUID(uuidString: user.uid) ?? UUID(),
                profileImageData: nil,
                name: name,
                email: email.lowercased(),
                userName: email.lowercased(),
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

            self.dataController.currentUserId   = user.uid
            self.dataController.userProfile     = profile
            self.dataController.isProfileLoaded = true
            self.dataController.createUserDocumentIfNeeded {
                UserDefaults.standard.set(true,      forKey: "isLoggedIn")
                UserDefaults.standard.set("email",   forKey: "loginType")
                UserDefaults.standard.set(user.uid,  forKey: "userId")

                DispatchQueue.main.async {
                    self.dismissLoading { [weak self] in
                        guard let self else { return }
                        self.clearPendingSignup()
                        let alert = UIAlertController(
                            title: "Account Created",
                            message: "Email verified successfully. Welcome to Blooma!",
                            preferredStyle: .alert
                        )
                        alert.addAction(UIAlertAction(title: "Continue", style: .default) { [weak self] _ in
                            self?.morphToAgeVC()
                        })
                        self.present(alert, animated: true)
                    }
                }
            }
        }
    }

    private func signupErrorMessage(for error: Error) -> String {
        if let conflict = error as? AccountProviderConflict {
            return conflict.errorDescription ?? "Please use the correct sign-in method."
        }
        if let regError = error as? RegistrationError {
            return regError.errorDescription ?? error.localizedDescription
        }
        return error.localizedDescription
    }

    private func morphToAgeVC() {
        let elements = allFormElements().reversed() as [UIView]
        elements.enumerated().forEach { index, view in
            UIView.animate(
                withDuration: 0.20, delay: Double(index) * 0.030,
                options: .curveEaseIn
            ) {
                view.alpha     = 0
                view.transform = CGAffineTransform(translationX: 0, y: -18)
            }
        }

        UIView.animate(withDuration: 0.18) {
            self.welcomeLabel.alpha = 0
            self.subLabel.alpha     = 0
        }

        let contentDuration = Double(elements.count) * 0.030 + 0.20
        DispatchQueue.main.asyncAfter(deadline: .now() + contentDuration) {
            self.containerBottomConstraint.constant = -85.33
            UIView.animate(
                withDuration: 0.42, delay: 0,
                usingSpringWithDamping: 0.82, initialSpringVelocity: 0.2,
                options: .curveEaseInOut
            ) {
                self.view.layoutIfNeeded()
            } completion: { _ in
                let sb = UIStoryboard(name: "Personalisation", bundle: nil)
                guard let ageVC = sb.instantiateViewController(
                    withIdentifier: "AgeVC"
                ) as? AgeViewController else { return }

                ageVC.dataController         = self.dataController
                ageVC.modalPresentationStyle = .overFullScreen
                self.present(ageVC, animated: false)
            }
        }
    }

    @IBAction func googleTapped(_ sender: UIButton) {
        dataController.signInWithGoogle(from: self) { [weak self] result, state in
            guard let self else { return }
            DispatchQueue.main.async {
                switch result {
                case .success:
                    print("🟣 [SignupVC] Google sign-in success — state: \(state)")
                    state == .newUser ? self.navigateToOnboarding() : self.goToHome()
                case .failure(let e):
                    print("🟣 [SignupVC] Google sign-in failed: \(e)")
                    if let conflict = e as? AccountProviderConflict {
                        self.showAlert(
                            title: "Use a Different Sign-In Method",
                            message: conflict.errorDescription ?? "Please use the correct sign-in method."
                        )
                    } else {
                        self.showAlert(title: "Google Sign-In Failed", message: e.localizedDescription)
                    }
                }
            }
        }
    }

    @IBAction func appleTapped(_ sender: UIButton) {
        showAlert(
            title: "Apple Sign-In",
            message: "Apple Sign-In will be available in the next build. Please use Google or email sign-in for now."
        )
    }

    // MARK: - Navigation

    private func navigateToOnboarding() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let sceneDelegate = scene.delegate as? SceneDelegate else { return }
        sceneDelegate.routeToOnboarding(at: -1)
    }

    private func goToHome() {
        setLoading(true)
        dataController.loadProfileFromFirestore { [weak self] profile in
            guard let self else { return }
            if let profile { self.dataController.userProfile = profile }
            self.dataController.loadTodayRoutineSnapshot {
                DispatchQueue.main.async {
                    self.dataController.startProgressListener()
                    self.setLoading(false)
                    let sb = UIStoryboard(name: "Main", bundle: nil)
                    guard let tabVC = sb.instantiateViewController(
                        withIdentifier: "MainTabBarController"
                    ) as? MainTabBarController else { return }
                    tabVC.dataController = self.dataController
                    self.transition(to: tabVC)
                }
            }
        }
    }

    private func transition(to vc: UIViewController) {
        guard let scene  = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else { return }
        UIView.transition(with: window, duration: 0.4, options: .transitionCrossDissolve) {
            window.rootViewController = vc
        }
    }

    // MARK: - Loading / Helpers

    private func showLoading(message: String) {
        guard loadingAlert == nil else { return }
        let alert = UIAlertController(title: nil, message: "\n\n\(message)", preferredStyle: .alert)
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.startAnimating()
        alert.view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: alert.view.centerXAnchor),
            spinner.topAnchor.constraint(equalTo: alert.view.topAnchor, constant: 20)
        ])
        loadingAlert = alert
        present(alert, animated: true)
    }

    private func dismissLoading(completion: (() -> Void)? = nil) {
        guard let loadingAlert else { completion?(); return }
        loadingAlert.dismiss(animated: true) { [weak self] in
            self?.loadingAlert = nil
            completion?()
        }
    }

    private func setLoading(_ loading: Bool) {
        signupButton.isEnabled = !loading
        signupButton.setTitle(loading ? "Creating account..." : "Create account", for: .normal)
        signupButton.alpha = loading ? 0.7 : 1.0
    }

    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITextFieldDelegate

extension SignupViewController: UITextFieldDelegate {

    func textField(
        _ textField: UITextField,
        shouldChangeCharactersIn range: NSRange,
        replacementString string: String
    ) -> Bool {
        guard let fieldIndex = otpFields.firstIndex(of: textField) else { return true }

        let digits = string.filter(\.isNumber)

        if string.isEmpty {
            textField.text = ""
            if fieldIndex > 0 { otpFields[fieldIndex - 1].becomeFirstResponder() }
            return false
        }

        guard !digits.isEmpty else { return false }

        if digits.count > 1 {
            otpFields.forEach { $0.text = "" }
            for (offset, digit) in digits.prefix(6).enumerated() {
                otpFields[offset].text = String(digit)
            }
            if digits.count >= otpFields.count {
                otpFields.last?.resignFirstResponder()
                DispatchQueue.main.async { [weak self] in self?.validateEnteredOTP() }
            } else {
                otpFields[digits.count].becomeFirstResponder()
            }
            return false
        }

        textField.text = String(digits.first!)
        if fieldIndex < otpFields.count - 1 {
            otpFields[fieldIndex + 1].becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
            DispatchQueue.main.async { [weak self] in self?.validateEnteredOTP() }
        }
        return false
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if otpFields.contains(textField) { return true }
        switch textField {
        case nameField:            emailField.becomeFirstResponder()
        case emailField:           passwordField.becomeFirstResponder()
        case passwordField:        confirmPasswordField.becomeFirstResponder()
        case confirmPasswordField: textField.resignFirstResponder(); signupTapped(signupButton)
        default:                   textField.resignFirstResponder()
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

// MARK: - OTP Popup

private final class OTPVerificationViewController: UIViewController, UITextFieldDelegate {

    let otpFields: [UITextField]
    var onCancel: (() -> Void)?
    var onResend: (() -> Void)?
    var onCodeCompleted: ((String) -> Void)?

    private let email: String
    private let accentColor: UIColor
    private let resendButton = UIButton(type: .system)

    init(email: String, accentColor: UIColor) {
        self.email = email
        self.accentColor = accentColor
        self.otpFields = (0..<6).map { _ in OTPDigitTextField() }
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        otpFields.first?.becomeFirstResponder()
    }

    func updateResend(secondsRemaining: Int) {
        resendButton.isEnabled = secondsRemaining <= 0
        resendButton.setTitle(
            secondsRemaining > 0 ? "Resend Code (\(secondsRemaining))" : "Resend Code",
            for: .normal
        )
        resendButton.alpha = secondsRemaining > 0 ? 0.5 : 1
    }

    func clearAndFocus() {
        otpFields.forEach { $0.text = "" }
        otpFields.first?.becomeFirstResponder()
    }

    private func buildUI() {
        view.backgroundColor = UIColor.black.withAlphaComponent(0.34)

        let card = UIView()
        card.backgroundColor = .secondarySystemBackground
        card.layer.cornerRadius = 28
        card.layer.cornerCurve = .continuous
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.18
        card.layer.shadowRadius = 30
        card.layer.shadowOffset = CGSize(width: 0, height: 16)
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let titleLabel = UILabel()
        titleLabel.text = "Verify Your Email"
        titleLabel.font = .systemFont(ofSize: 24, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center

        let messageLabel = UILabel()
        messageLabel.text = "We've sent a 6-digit verification code to"
        messageLabel.font = .systemFont(ofSize: 15)
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        let emailLabel = UILabel()
        emailLabel.text = email
        emailLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        emailLabel.textColor = accentColor
        emailLabel.textAlignment = .center
        emailLabel.adjustsFontSizeToFitWidth = true
        emailLabel.minimumScaleFactor = 0.75

        let instructionLabel = UILabel()
        instructionLabel.text = "Enter the code below to continue creating your account."
        instructionLabel.font = .systemFont(ofSize: 14)
        instructionLabel.textColor = .secondaryLabel
        instructionLabel.textAlignment = .center
        instructionLabel.numberOfLines = 0

        let otpStack = UIStackView(arrangedSubviews: otpFields)
        otpStack.axis = .horizontal
        otpStack.alignment = .fill
        otpStack.distribution = .fillEqually
        otpStack.spacing = 8

        otpFields.enumerated().forEach { index, field in
            field.delegate = self
            field.keyboardType = .numberPad
            field.textContentType = .oneTimeCode
            field.textAlignment = .center
            field.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
            field.textColor = .label
            field.tintColor = accentColor
            field.backgroundColor = .tertiarySystemBackground
            field.layer.cornerRadius = 12
            field.layer.cornerCurve = .continuous
            field.layer.borderWidth = 1.5
            field.layer.borderColor = accentColor.withAlphaComponent(0.35).cgColor
            field.tag = index
            field.accessibilityLabel = "Verification digit \(index + 1)"
            field.heightAnchor.constraint(equalToConstant: 54).isActive = true
            (field as? OTPDigitTextField)?.onBackspaceWhenEmpty = { [weak self, weak field] in
                guard let self, let field,
                      let index = self.otpFields.firstIndex(of: field),
                      index > 0 else { return }
                self.otpFields[index - 1].text = ""
                self.otpFields[index - 1].becomeFirstResponder()
            }
        }

        styleActionButton(resendButton, title: "Resend Code", filled: true)
        resendButton.addTarget(self, action: #selector(resendTapped), for: .touchUpInside)

        let cancelButton = UIButton(type: .system)
        styleActionButton(cancelButton, title: "Cancel", filled: false)
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [
            titleLabel, messageLabel, emailLabel, instructionLabel,
            otpStack, resendButton, cancelButton
        ])
        stack.axis = .vertical
        stack.spacing = 14
        stack.setCustomSpacing(20, after: emailLabel)
        stack.setCustomSpacing(22, after: instructionLabel)
        stack.setCustomSpacing(24, after: otpStack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -20),
            card.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -36),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 360),

            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 26),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22)
        ])
    }

    private func styleActionButton(_ button: UIButton, title: String, filled: Bool) {
        var configuration = UIButton.Configuration.filled()
        configuration.title = title
        configuration.cornerStyle = .large
        configuration.baseBackgroundColor = filled ? accentColor : UIColor.tertiarySystemBackground
        configuration.baseForegroundColor = filled ? .white : .label
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 13, leading: 16, bottom: 13, trailing: 16)
        button.configuration = configuration
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
    }

    @objc private func cancelTapped() {
        dismiss(animated: true) { [weak self] in
            self?.onCancel?()
        }
    }

    @objc private func resendTapped() {
        onResend?()
    }

    func textField(
        _ textField: UITextField,
        shouldChangeCharactersIn range: NSRange,
        replacementString string: String
    ) -> Bool {
        guard let index = otpFields.firstIndex(of: textField) else { return true }

        if string.isEmpty {
            textField.text = ""
            if index > 0 { otpFields[index - 1].becomeFirstResponder() }
            return false
        }

        let digits = string.filter(\.isNumber)
        guard !digits.isEmpty else { return false }

        for (offset, digit) in digits.prefix(otpFields.count - index).enumerated() {
            otpFields[index + offset].text = String(digit)
        }

        let nextIndex = index + min(digits.count, otpFields.count - index)
        if nextIndex < otpFields.count {
            otpFields[nextIndex].becomeFirstResponder()
        } else {
            otpFields.last?.resignFirstResponder()
            let code = otpFields.compactMap(\.text).joined()
            if code.count == otpFields.count {
                onCodeCompleted?(code)
            }
        }
        return false
    }
}

private final class OTPDigitTextField: UITextField {
    var onBackspaceWhenEmpty: (() -> Void)?

    override func deleteBackward() {
        if text?.isEmpty != false {
            onBackspaceWhenEmpty?()
        } else {
            super.deleteBackward()
        }
    }
}

// MARK: - EmailJS

private enum EmailJSClient {

    private static let serviceID  = "service_xw6jj92"
    private static let templateID = "template_bh3c9gb"

    private static let publicKey  = "7nvrjrr3avrJywSo8"

    // IMPORTANT:
    // Copy this directly from EmailJS Dashboard > Account > General
    private static let privateKey = "_2koKazB5B7O58V7Hng0U"

    private static let endpoint = URL(string: "https://api.emailjs.com/api/v1.0/email/send")!

    static func sendOTP(
        email: String,
        passcode: String,
        time: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {

        let payload: [String: Any] = [
            "service_id": serviceID,
            "template_id": templateID,
            "user_id": publicKey,
            "accessToken": privateKey,
            "template_params": [
                "email": email,
                "passcode": passcode,
                "time": time
            ]
        ]

        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload) else {
            completion(.failure(EmailJSError.encodingFailed))
            return
        }

        print("========== EMAILJS REQUEST ==========")
        print(String(data: jsonData, encoding: .utf8) ?? "")
        print("=====================================")

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = jsonData

        URLSession.shared.dataTask(with: request) { data, response, error in

            if let error = error {
                print("❌ NETWORK ERROR: \(error.localizedDescription)")
                completion(.failure(error))
                return
            }

            if let data = data,
               let body = String(data: data, encoding: .utf8) {
                print("📩 EMAILJS RESPONSE: \(body)")
            }

            guard let http = response as? HTTPURLResponse else {
                completion(.failure(EmailJSError.invalidResponse))
                return
            }

            print("📩 STATUS CODE: \(http.statusCode)")

            guard (200...299).contains(http.statusCode) else {
                completion(.failure(EmailJSError.httpError(http.statusCode)))
                return
            }

            completion(.success(()))
        }
        .resume()
    }
}

private enum EmailJSError: LocalizedError {
    case encodingFailed
    case invalidResponse
    case httpError(Int)

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "Failed to encode email request."
        case .invalidResponse:
            return "Invalid response from email server."
        case .httpError(let code):
            return "Email server returned status \(code)."
        }
    }
}
