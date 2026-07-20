//
//  ForgotPasswordExtension.swift
//  Blooma
//
// 
//

import UIKit
import FirebaseAuth

extension LoginViewController {
    private var forgotCloseButtonTag: Int { 60904 }
    private var forgotCloseButton: UIButton? {
        forgotSheetView.viewWithTag(forgotCloseButtonTag) as? UIButton
    }

    // MARK: - Setup (call in viewDidLoad)

    func setupForgotSheet() {
        let theme = dataController.theme

        // Dim overlay — starts invisible
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.25)
        dimView.alpha = 0
        dimView.isHidden = true

        // Tap dim to dismiss
        let tap = UITapGestureRecognizer(target: self, action: #selector(forgotCancelTapped(_:)))
        dimView.addGestureRecognizer(tap)

        setupForgotHeader()
        styleForgotSheet(theme: theme)

        // Add swipe down to dismiss
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(forgotCancelTapped(_:)))
        swipe.direction = .down
        forgotSheetView.addGestureRecognizer(swipe)
    }

    private func setupForgotHeader() {
        forgotHandleView.isHidden = true
        forgotCancelButton.isHidden = true
        forgotCancelButton.isUserInteractionEnabled = false

        forgotSheetView.superview?.constraints
            .filter {
                ($0.firstItem === forgotSheetView && $0.firstAttribute == .height)
                    || ($0.secondItem === forgotSheetView && $0.secondAttribute == .height)
            }
            .forEach { $0.isActive = false }
        forgotSheetView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.38).isActive = true

        forgotSheetView.constraints
            .filter { $0.firstItem === forgotTitleLabel && $0.firstAttribute == .top }
            .forEach { $0.isActive = false }
        forgotTitleLabel.topAnchor.constraint(equalTo: forgotSheetView.topAnchor, constant: 32).isActive = true

        forgotSheetView.constraints
            .filter { $0.firstItem === forgotSubLabel && $0.firstAttribute == .top }
            .forEach { $0.isActive = false }
        forgotSubLabel.topAnchor.constraint(equalTo: forgotTitleLabel.bottomAnchor, constant: 24).isActive = true

        guard forgotCloseButton == nil else { return }

        let closeButton = UIButton(type: .system)
        closeButton.tag = forgotCloseButtonTag
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(self, action: #selector(forgotCancelTapped(_:)), for: .touchUpInside)
        forgotSheetView.addSubview(closeButton)

        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: forgotSheetView.topAnchor, constant: 22),
            closeButton.trailingAnchor.constraint(equalTo: forgotSheetView.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    func styleForgotSheet(theme: AppTheme) {
        // Sheet corners
        forgotSheetView.applyBloomaSheet(theme: theme)
        forgotSheetView.backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: "#241A20")
                : UIColor(hex: "#FFF8FA")
        }
        forgotSheetView.layer.borderColor = theme.glassBorderStrong.resolvedColor(with: traitCollection).cgColor
        forgotSheetView.layer.shadowOpacity = 1
        forgotSheetView.layer.shadowRadius = 28

        // Labels
        forgotTitleLabel.font      = BloomaType.button
        forgotTitleLabel.textColor = theme.primaryText
        forgotTitleLabel.text      = "Forgot password?"
        forgotTitleLabel.textAlignment = .center

        forgotSubLabel.font        = BloomaType.subtitle
        forgotSubLabel.textColor   = theme.secondaryText
        forgotSubLabel.text        = "Enter your email and we'll send you a reset link right away."
        forgotSubLabel.numberOfLines = 0

        // Email field
        forgotEmailField.keyboardType       = .emailAddress
        forgotEmailField.autocapitalizationType = .none
        forgotEmailField.returnKeyType      = .send
        forgotEmailField.delegate           = self
        forgotEmailField.applyBloomaInput(theme: theme, placeholder: "Email address", icon: "envelope")

        // Send button
        forgotSendButton.applyBloomaPrimaryButton(theme: theme)

        styleForgotCloseButton(theme: theme)
    }

    private func styleForgotCloseButton(theme: AppTheme) {
        guard let closeButton = forgotCloseButton else { return }
        closeButton.applyBloomaIconButton(theme: theme, size: 44)
        let cfg = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: cfg), for: .normal)
        closeButton.tintColor = theme.accentSecondary
        closeButton.accessibilityLabel = "Close"
    }

    // MARK: - Show / Hide

    func showForgotSheet() {
        view.endEditing(true)
        dimView.isHidden = false
        forgotEmailField.text = ""

        NotificationCenter.default.addObserver(self,
            selector: #selector(forgotKeyboardWillShow(_:)),
            name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self,
            selector: #selector(forgotKeyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification, object: nil)

        forgotSheetBottomConstraint.constant = 0

        UIView.animate(
            withDuration: 0.55, delay: 0,
            usingSpringWithDamping: 0.78, initialSpringVelocity: 0.3,
            options: .curveEaseOut
        ) {
            self.dimView.alpha = 1
            self.view.layoutIfNeeded()
        } completion: { _ in
            self.forgotEmailField.becomeFirstResponder()
        }
    }

    func hideForgotSheet(completion: (() -> Void)? = nil) {
        view.endEditing(true)

        NotificationCenter.default.removeObserver(self,
            name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.removeObserver(self,
            name: UIResponder.keyboardWillHideNotification, object: nil)

        forgotSheetBottomConstraint.constant = -400

        UIView.animate(
            withDuration: 0.38, delay: 0,
            usingSpringWithDamping: 0.88, initialSpringVelocity: 0.2,
            options: .curveEaseIn
        ) {
            self.dimView.alpha = 0
            self.view.layoutIfNeeded()
        } completion: { _ in
            self.dimView.isHidden = true
            completion?()
        }
    }

    @objc func forgotKeyboardWillShow(_ notification: Notification) {
        guard let info     = notification.userInfo,
              let kbFrame  = info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval
        else { return }

        forgotSheetBottomConstraint.constant = kbFrame.height - 30

        UIView.animate(withDuration: duration, delay: 0, options: .curveEaseOut) {
            self.view.layoutIfNeeded()
        }
    }

    @objc func forgotKeyboardWillHide(_ notification: Notification) {
        guard let info     = notification.userInfo,
              let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval
        else { return }

        forgotSheetBottomConstraint.constant = 0

        UIView.animate(withDuration: duration, delay: 0, options: .curveEaseOut) {
            self.view.layoutIfNeeded()
        }
    }



    @IBAction func forgotTapped(_ sender: UIButton) {
        showForgotSheet()
    }

    @IBAction func forgotSendTapped(_ sender: UIButton) {
        guard let email = forgotEmailField.text?.trimmingCharacters(in: .whitespaces),
              !email.isEmpty else {
            shakeForgotField()
            return
        }

        // Button press feedback
        UIView.animate(withDuration: 0.12) {
            sender.transform = CGAffineTransform(translationX: 0, y: 4)
            sender.layer.shadowOffset = CGSize(width: 0, height: 1)
        } completion: { _ in
            UIView.animate(withDuration: 0.2) {
                sender.transform = .identity
                sender.layer.shadowOffset = CGSize(width: 0, height: 5)
            }
        }

        setForgotLoading(true)

        Auth.auth().sendPasswordReset(withEmail: email) { [weak self] error in
            guard let self else { return }
            DispatchQueue.main.async {
                self.setForgotLoading(false)
                if let error = error {
                    self.shakeForgotField()
                    self.showAlert(title: "Couldn't send link", message: error.localizedDescription)
                } else {
                    self.hideForgotSheet {
                        self.showAlert(
                            title: "Check your inbox",
                            message: "We've sent a reset link to \(email)"
                        )
                    }
                }
            }
        }
    }

    @objc func forgotCancelTapped(_ sender: Any) {
        hideForgotSheet()
    }

    // MARK: - Helpers

    private func setForgotLoading(_ loading: Bool) {
        forgotSendButton.isEnabled = !loading
        forgotSendButton.setTitle(loading ? "Sending..." : "Send reset link", for: .normal)
        forgotSendButton.alpha = loading ? 0.7 : 1.0
    }

    private func shakeForgotField() {
        let a = CAKeyframeAnimation(keyPath: "transform.translation.x")
        a.values   = [-8, 8, -6, 6, -3, 3, 0]
        a.duration = 0.4
        forgotEmailField.layer.add(a, forKey: "shake")
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}
