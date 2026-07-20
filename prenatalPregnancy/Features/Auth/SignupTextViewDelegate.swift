//
//  SignupTextViewDelegate.swift
//  Blooma
//
//

import UIKit

extension SignupViewController: UITextViewDelegate {

    // MARK: - Setup (call in viewDidLoad)

    func setupLegalTextViews() {
        let theme = dataController.theme
        setupTermsTextView(theme: theme)
        setupSignInTextView(theme: theme)
    }

    // MARK: - Terms TextView

    private func setupTermsTextView(theme: AppTheme) {
        termsTextView.delegate           = self
        termsTextView.isEditable         = false
        termsTextView.isScrollEnabled    = false
        termsTextView.backgroundColor    = .clear
        termsTextView.textContainerInset = .zero
        termsTextView.textContainer.lineFragmentPadding = 0
        termsTextView.textAlignment      = .center

        let base = NSMutableAttributedString(
            string: "By signing up you agree to our ",
            attributes: [
                .foregroundColor: theme.tertiaryText,
                .font: BloomaType.caption
            ]
        )
        base.append(NSAttributedString(
            string: "Terms of Service",
            attributes: [
                .link: URL(string: "blooma://terms")!,
                .foregroundColor: theme.accentSecondary,
                .font: BloomaType.caption
            ]
        ))
        base.append(NSAttributedString(
            string: " and ",
            attributes: [
                .foregroundColor: theme.tertiaryText,
                .font: BloomaType.caption
            ]
        ))
        base.append(NSAttributedString(
            string: "Privacy Policy",
            attributes: [
                .link: URL(string: "blooma://privacy")!,
                .foregroundColor: theme.accentSecondary,
                .font: BloomaType.caption
            ]
        ))

        termsTextView.attributedText     = base
        termsTextView.linkTextAttributes = [
            .foregroundColor: theme.accentSecondary,
            .font: BloomaType.caption
        ]

        disableLongPress(on: termsTextView)
    }

    // MARK: - Sign In TextView

    private func setupSignInTextView(theme: AppTheme) {
        signInTextView.delegate           = self
        signInTextView.isEditable         = false
        signInTextView.isScrollEnabled    = false
        signInTextView.backgroundColor    = .clear
        signInTextView.textContainerInset = .zero
        signInTextView.textContainer.lineFragmentPadding = 0
        signInTextView.textAlignment      = .center

        let centeredParagraph = NSMutableParagraphStyle()
        centeredParagraph.alignment = .center

        let base = NSMutableAttributedString(
            string: "Already have an account?  ",
            attributes: [
                .foregroundColor: theme.tertiaryText,
                .font: BloomaType.subtitle,
                .paragraphStyle: centeredParagraph
            ]
        )
        base.append(NSAttributedString(
            string: "Sign in",
            attributes: [
                .link: URL(string: "blooma://signin")!,
                .foregroundColor: theme.accentSecondary,
                .font: BloomaType.subtitle,
                .paragraphStyle: centeredParagraph
            ]
        ))

        signInTextView.attributedText     = base
        signInTextView.linkTextAttributes = [
            .foregroundColor: theme.accentSecondary,
            .font: BloomaType.subtitle
        ]

        disableLongPress(on: signInTextView)
    }

    // MARK: - Long-Press Suppression
    private func disableLongPress(on textView: UITextView) {
        textView.gestureRecognizers?
            .filter { $0 is UILongPressGestureRecognizer }
            .forEach { $0.isEnabled = false }
    }

    // MARK: - UITextViewDelegate

    // iOS 17+ (preferred)
    func textView(
        _ textView: UITextView,
        shouldInteractWith url: URL,
        in characterRange: NSRange
    ) -> Bool {
        handleURL(url)
        return false
    }

    // iOS 16 and below (fallback)
    @available(iOS, deprecated: 17.0)
    func textView(
        _ textView: UITextView,
        shouldInteractWith url: URL,
        in characterRange: NSRange,
        interaction: UITextItemInteraction
    ) -> Bool {
        handleURL(url)
        return false
    }

    private func handleURL(_ url: URL) {
        switch url.absoluteString {
        case "blooma://terms":   openTerms()
        case "blooma://privacy": openPrivacy()
        case "blooma://signin":  goBackToLogin()
        default:                 break
        }
    }

    // MARK: - Handlers

    private func openTerms() {
        print("[SignupVC] Open Terms of Service")
        // Option A: if let url = URL(string: "https://yourapp.com/terms") { UIApplication.shared.open(url) }
        // Option B: present an in-app web view
    }

    private func openPrivacy() {
        print("[SignupVC] Open Privacy Policy")
    }
    private func goBackToLogin() {
        print("[SignupVC] goBackToLogin — starting exit animation")
        animateOut {
            print("[SignupVC] Exit animation done — dismissing")
            self.dismiss(animated: false) {
                print("[SignupVC] Dismissed — firing onDismiss callback")
                self.onDismiss?()
            }
        }
    }
}
