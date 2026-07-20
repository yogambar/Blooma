//
//  AppTheme+OnboardingUI.swift
//  Blooma
//

import UIKit

extension AppTheme {
    var onboardingSurface: UIColor { glassStrong }
    var onboardingSubtleSurface: UIColor { glassMedium }
    var onboardingMutedSurface: UIColor { glassThin }
    var onboardingPrimaryButton: UIColor { accentSecondary }
    var onboardingPrimaryButtonText: UIColor { .white }
    var onboardingSelectedFill: UIColor { accentPrimary.withAlphaComponent(0.16) }
    var onboardingDisabledFill: UIColor { tertiaryText.withAlphaComponent(0.18) }
}

enum BloomaType {
    static let hero = UIFont.systemFont(ofSize: 30, weight: .bold)
    static let screenTitle = UIFont.systemFont(ofSize: 28, weight: .bold)
    static let sheetTitle = UIFont.systemFont(ofSize: 22, weight: .bold)
    static let subtitle = UIFont.systemFont(ofSize: 13, weight: .semibold)
    static let body = UIFont.systemFont(ofSize: 15, weight: .regular)
    static let bodyMedium = UIFont.systemFont(ofSize: 15, weight: .medium)
    static let control = UIFont.systemFont(ofSize: 14, weight: .semibold)
    static let button = UIFont.systemFont(ofSize: 16, weight: .bold)
    static let smallButton = UIFont.systemFont(ofSize: 13, weight: .bold)
    static let caption = UIFont.systemFont(ofSize: 11, weight: .semibold)
    static let stat = UIFont.systemFont(ofSize: 64, weight: .bold)
}

extension UIView {
    private func resolved(_ color: UIColor, theme: AppTheme) -> CGColor {
        color.resolvedColor(with: traitCollection).cgColor
    }

    func applyBloomaCard(theme: AppTheme, radius: CGFloat = 24, maskedCorners: CACornerMask? = nil) {
        backgroundColor = theme.onboardingSurface
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        if let maskedCorners {
            layer.maskedCorners = maskedCorners
        }
        layer.masksToBounds = false
        layer.borderWidth = 1
        layer.borderColor = resolved(theme.glassBorderLight, theme: theme)
        layer.shadowColor = resolved(theme.shadowSoft, theme: theme)
        layer.shadowOpacity = 1
        layer.shadowOffset = CGSize(width: 0, height: 8)
        layer.shadowRadius = 24
    }

    func applyBloomaSheet(theme: AppTheme) {
        applyBloomaCard(
            theme: theme,
            radius: 28,
            maskedCorners: [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        )
        layer.shadowOffset = CGSize(width: 0, height: -6)
        layer.shadowRadius = 20
    }
}

extension UIButton {
    func setConfiguredTitleColor(_ color: UIColor) {
        setTitleColor(color, for: .normal)
        setTitleColor(color, for: .highlighted)
        setTitleColor(color, for: .selected)

        guard var configuration else { return }
        configuration.baseForegroundColor = color
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var updated = attrs
            updated.foregroundColor = color
            return updated
        }
        configuration.subtitleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var updated = attrs
            updated.foregroundColor = color
            return updated
        }
        self.configuration = configuration
    }

    func applyBloomaPrimaryButton(theme: AppTheme, heightShadow: CGFloat = 5) {
        backgroundColor = theme.onboardingPrimaryButton
        setTitleColor(theme.onboardingPrimaryButtonText, for: .normal)
        titleLabel?.font = BloomaType.button
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.masksToBounds = false
        layer.shadowColor = theme.accentSecondary.withAlphaComponent(0.42).resolvedColor(with: traitCollection).cgColor
        layer.shadowOffset = CGSize(width: 0, height: heightShadow)
        layer.shadowOpacity = 1
        layer.shadowRadius = 12
    }

    func applyBloomaSecondaryButton(theme: AppTheme) {
        backgroundColor = theme.buttonGlassBackground
        setTitleColor(theme.accentSecondary, for: .normal)
        titleLabel?.font = BloomaType.button
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 1.5
        layer.borderColor = theme.buttonGlassBorder.resolvedColor(with: traitCollection).cgColor
        layer.masksToBounds = false
        layer.shadowColor = theme.shadowSoft.resolvedColor(with: traitCollection).cgColor
        layer.shadowOffset = CGSize(width: 0, height: 5)
        layer.shadowOpacity = 1
        layer.shadowRadius = 12
    }

    func applyBloomaIconButton(theme: AppTheme, size: CGFloat = 36) {
        backgroundColor = theme.buttonGlassBackground
        tintColor = theme.accentSecondary
        layer.cornerRadius = size / 2
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = theme.buttonGlassBorder.resolvedColor(with: traitCollection).cgColor
        layer.masksToBounds = false
        layer.shadowColor = theme.shadowSoft.resolvedColor(with: traitCollection).cgColor
        layer.shadowOffset = CGSize(width: 0, height: 3)
        layer.shadowOpacity = 1
        layer.shadowRadius = 10
    }
}

extension UITextField {
    func applyBloomaInput(theme: AppTheme, placeholder: String, icon: String, isSecure: Bool = false) {
        isSecureTextEntry = isSecure
        backgroundColor = theme.inputGlassBackground
        textColor = theme.primaryText
        tintColor = theme.accentPrimary
        font = BloomaType.bodyMedium
        borderStyle = .none
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.borderWidth = 1.5
        layer.borderColor = theme.inputGlassBorder.resolvedColor(with: traitCollection).cgColor
        layer.masksToBounds = false
        attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: theme.tertiaryText]
        )

        let container = UIView(frame: CGRect(x: 0, y: 0, width: 42, height: 22))
        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = theme.accentPrimary
        iconView.contentMode = .scaleAspectFit
        iconView.frame = CGRect(x: 12, y: 1, width: 20, height: 20)
        container.addSubview(iconView)
        leftView = container
        leftViewMode = .always
    }
}
