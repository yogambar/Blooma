//
//  ActivityViewController.swift
//  Blooma
//
//  Created by ANOOP on 04/06/26.
//

import UIKit

class ActivityViewController: UIViewController {

    // MARK: - Outlets
    @IBOutlet weak var backButton: UIButton!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var titleBottomConstraint: NSLayoutConstraint!          // storyboard: -100, aim: 40
    @IBOutlet weak var subTitleLabel: UILabel!
    @IBOutlet weak var containerSheet: UIView!
    @IBOutlet weak var containerSheetBottomConstraint: NSLayoutConstraint! // storyboard: -120, resting: -120
    @IBOutlet weak var subs: UILabel!
    @IBOutlet var activityLevel: [UIButton]!
    @IBOutlet weak var nextButton: UIButton!
    @IBOutlet weak var nextButtonBottomConstraint: NSLayoutConstraint!     // storyboard: 152, resting: 152

    // MARK: - Design tokens
    private let accentPink  = UIColor(hex: "#C96A86")
    private let hardShadow  = UIColor(hex: "#a0506b")
    private let purpleSub   = UIColor(hex: "#9882C4")
    private let highlightBg = UIColor(hex: "#F9EEF3")

    // MARK: - Injected
    var dataController: DataController!

    // MARK: - State
    private var selectedLevel: Int? = nil
    private var isAnimatingIn = false

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("[ActivityVC] viewDidLoad")
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll()
        prepareForAnimation()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (activityViewController: ActivityViewController, _) in
            activityViewController.refreshTheme()
        }
        print("[ActivityVC] viewDidLoad — complete")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshTheme()
        prepareForAnimation()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !isAnimatingIn else { return }
        animateIn()
    }

    deinit { print("[ActivityVC] deinit") }

    // MARK: - Prepare for animation

    private func prepareForAnimation() {
        titleLabel?.alpha = 0
        titleBottomConstraint?.constant = -100

        subTitleLabel?.alpha = 0
        subTitleLabel?.transform = CGAffineTransform(translationX: 0, y: 20)

        allFormElements().forEach {
            $0.alpha = 0
            $0.transform = CGAffineTransform(translationX: 0, y: 20)
        }

        view.layoutIfNeeded()
    }

    // MARK: - Animate In

    func animateIn() {
        isAnimatingIn = true
        nextButton?.isUserInteractionEnabled = selectedLevel != nil

        UIViewPropertyAnimator(
            duration: 0.55,
            controlPoint1: CGPoint(x: 0.34, y: 1.56),
            controlPoint2: CGPoint(x: 0.64, y: 1.0)
        ) {
            self.titleLabel?.alpha = 1
            self.titleBottomConstraint?.constant = 40
            self.view.layoutIfNeeded()
        }.startAnimation(afterDelay: 0.08)

        UIViewPropertyAnimator(
            duration: 0.45,
            controlPoint1: CGPoint(x: 0.25, y: 0.46),
            controlPoint2: CGPoint(x: 0.45, y: 1.0)
        ) {
            self.subTitleLabel?.alpha = 1
            self.subTitleLabel?.transform = .identity
        }.startAnimation(afterDelay: 0.15)

        let elements = allFormElements()
        elements.enumerated().forEach { index, view in
            UIView.animate(
                withDuration: 0.45, delay: 0.22 + Double(index) * 0.07,
                usingSpringWithDamping: 0.74, initialSpringVelocity: 0.3,
                options: .curveEaseOut
            ) {
                view.alpha = 1
                view.transform = .identity
            }
        }

        let totalDuration = 0.22 + Double(elements.count) * 0.07 + 0.45
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDuration) {
            self.isAnimatingIn = false
            print("[ActivityVC] animateIn — complete")
        }
    }

    // MARK: - Animate Out

    func animateOut(completion: @escaping () -> Void) {
        print("[ActivityVC] animateOut — start")

        UIView.animate(withDuration: 0.18) {
            self.titleLabel?.alpha    = 0
            self.subTitleLabel?.alpha = 0
        }

        let elements = allFormElements()
        elements.enumerated().forEach { index, view in
            UIView.animate(
                withDuration: 0.22, delay: Double(index) * 0.025,
                options: .curveEaseIn
            ) {
                view.alpha     = 0
                view.transform = CGAffineTransform(translationX: 0, y: -20)
            }
        }

        let elementsFadeTime = Double(elements.count) * 0.025 + 0.22
        DispatchQueue.main.asyncAfter(deadline: .now() + elementsFadeTime) {
            print("[ActivityVC] animateOut — complete")
            completion()
        }
    }

    // MARK: - Back tapped

    @IBAction func backTapped(_ sender: UIButton) {
        print("[ActivityVC] backTapped")
        backButton?.isUserInteractionEnabled = false

        let elementsToFade: [UIView?] = [titleLabel, subTitleLabel]
            + allFormElements().map { $0 as UIView? }
        elementsToFade.enumerated().forEach { index, view in
            guard let view else { return }
            UIView.animate(
                withDuration: 0.20, delay: Double(index) * 0.025,
                options: .curveEaseIn
            ) {
                view.alpha     = 0
                view.transform = CGAffineTransform(translationX: 0, y: -16)
            }
        }

        let fadeOutDuration = Double(elementsToFade.count) * 0.025 + 0.20

        DispatchQueue.main.asyncAfter(deadline: .now() + fadeOutDuration) {
            self.containerSheetBottomConstraint?.constant = -85
            self.nextButtonBottomConstraint?.constant     = 152

            UIView.animate(
                withDuration: 0.62, delay: 0,
                usingSpringWithDamping: 0.72, initialSpringVelocity: 0.5,
                options: .curveEaseOut
            ) {
                self.view.layoutIfNeeded()
            } completion: { _ in
                guard let medCondVC = self.presentingViewController as? MedicalCondViewController else {
                    print("[ActivityVC] backTapped — WARNING: presentingViewController is NOT MedicalCondViewController")
                    return
                }

                // Snap MedCondVC constraints to match where morph landed
                medCondVC.containerSheetBottomConstraint?.constant = -85
                medCondVC.nextButtonBottomConstraint?.constant = 152
                medCondVC.view.layoutIfNeeded()

                medCondVC.isReturningFromNext = true
                self.dismiss(animated: false) {
                    medCondVC.animateIn()
                }
            }
        }
    }

    // MARK: - Next tapped

    @IBAction func nextTapped(_ sender: UIButton) {
        print("[ActivityVC] nextTapped — level: \(String(describing: selectedLevel))")

        // Save activity level
        if let tag = selectedLevel {
            let level: ActivityLevel
            switch tag {
            case 0: level = .low
            case 1: level = .moderate
            case 2: level = .high
            default: level = .low
            }
            dataController.updateActivityLevel(level)
        }

        let p = dataController.userProfile
        let f = DateFormatter(); f.dateFormat = "dd MMM yyyy"

        print("┌─────────────────────────────────────────")
        print("│  ONBOARDING COMPLETE — USER PROFILE")
        print("├─────────────────────────────────────────")
        print("│  Name           : \(p.name)")
        print("│  Email          : \(p.email ?? "nil")")
        print("│  Age            : \(p.age)")
        print("│  LMP Date       : \(p.lmpDate.map { f.string(from: $0) } ?? "nil")")
        print("│  EDD Date       : \(p.eddDate.map { f.string(from: $0) } ?? "nil")")
        print("│  Gest. Week     : \(p.gestationalWeek)")
        print("│  Trimester      : \(p.trimester.displayTitle)")
        print("│  Conditions     : \(p.medicalConditions.map { $0.displayName }.joined(separator: ", "))")
        print("│  Activity Level : \(p.activityLevel.displayName)")
        print("└─────────────────────────────────────────")

        nextButton?.isUserInteractionEnabled = false

        // Persist step 3 first (guards against kill between profile-save and onboarding flag)
        dataController.saveOnboardingStep(3)
        // Save the complete profile, then mark onboarding done
        dataController.isProfileLoaded = true
        dataController.saveProfileToFirestore()
        dataController.markOnboardingCompleted()

        animateOut {
            // Start progress listener now that onboarding is complete
            let storyboard = UIStoryboard(name: "Personalisation", bundle: nil)
            let animVC = storyboard.instantiateViewController(withIdentifier: "AnimVC") as! AnimViewController
            animVC.dataController = self.dataController
            animVC.modalPresentationStyle = .fullScreen
            animVC.modalTransitionStyle = .crossDissolve
            self.present(animVC, animated: true)
        }
    }

    // MARK: - Activity level tapped

    @IBAction func activityTapped(_ sender: UIButton) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        selectedLevel = sender.tag
        syncActivityUI()
    }

    // MARK: - Sync UI

    private func syncActivityUI() {
        let theme = dataController.theme
        (activityLevel ?? []).forEach { btn in
            let selected = btn.tag == selectedLevel
            UIView.animate(withDuration: 0.20) {
                btn.backgroundColor     = selected ? theme.onboardingSelectedFill : theme.buttonGlassBackground
                btn.layer.borderColor   = selected ? theme.accentSecondary.cgColor : theme.buttonGlassBorder.cgColor
                btn.layer.shadowColor   = selected ? theme.accentSecondary.withAlphaComponent(0.12).cgColor : UIColor.clear.cgColor
                btn.layer.shadowOffset  = CGSize(width: 0, height: selected ? 2 : 0)
                btn.layer.shadowOpacity = selected ? 1 : 0
                btn.layer.shadowRadius  = selected ? 10 : 0
                btn.setTitleColor(theme.primaryText, for: .normal)
                btn.setConfiguredTitleColor(theme.primaryText)
            }
        }

        // Activate next button when something is selected
        UIView.animate(withDuration: 0.25) {
            self.nextButton?.backgroundColor   = theme.onboardingPrimaryButton
            self.nextButton?.layer.shadowColor = theme.accentSecondary.withAlphaComponent(0.42).cgColor
            self.nextButton?.setTitleColor(theme.onboardingPrimaryButtonText, for: .normal)
        }
        self.nextButton?.isUserInteractionEnabled = true
    }
    // MARK: - Form elements

    private func allFormElements() -> [UIView] {
        let levelsSorted = (activityLevel ?? []).sorted { $0.tag < $1.tag }
        return ([subs] + levelsSorted).compactMap { $0 as UIView? }
    }

    // MARK: - Styling

    private func refreshTheme() {
        applyAnimatedBackground(theme: dataController.theme)
        styleAll()
        if selectedLevel == nil {
            nextButton?.isUserInteractionEnabled = false
        } else {
            syncActivityUI()
        }
    }

    private func styleAll() {
        styleBackButton()
        styleLabels()
        styleContainer()
        styleSubs()
        styleActivityButtons()
        styleNextButton()
    }

    private func styleBackButton() {
        let theme = dataController.theme
        backButton?.applyBloomaIconButton(theme: theme)
        let cfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        backButton?.setImage(UIImage(systemName: "chevron.left", withConfiguration: cfg), for: .normal)
    }

    private func styleLabels() {
        let theme = dataController.theme
        titleLabel?.font      = BloomaType.screenTitle
        titleLabel?.textColor = theme.primaryText
        titleLabel?.text      = "Activity level"

        subTitleLabel?.font      = BloomaType.subtitle
        subTitleLabel?.textColor = theme.secondaryText
        subTitleLabel?.text      = "How active are you normally?"
    }

    private func styleContainer() {
        containerSheet?.applyBloomaSheet(theme: dataController.theme)
    }

    private func styleSubs() {
        let theme = dataController.theme
        subs?.font      = BloomaType.subtitle
        subs?.textColor = theme.secondaryText
        subs?.text      = "Choose the option that best describes you."
    }

    private func styleActivityButtons() {
        let theme = dataController.theme
        (activityLevel ?? []).forEach { btn in
            btn.backgroundColor     = theme.buttonGlassBackground
            btn.layer.cornerRadius  = 14
            btn.layer.cornerCurve = .continuous
            btn.layer.masksToBounds = false
            btn.layer.borderWidth   = 1
            btn.layer.borderColor   = theme.buttonGlassBorder.cgColor
            btn.layer.shadowColor   = UIColor.clear.cgColor
            btn.layer.shadowOpacity = 0
            btn.titleLabel?.font = BloomaType.body
            btn.setTitleColor(theme.primaryText, for: .normal)
            btn.setConfiguredTitleColor(theme.primaryText)
            btn.contentHorizontalAlignment = .leading
            btn.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        }
    }

    private func styleNextButton() {
        let theme = dataController.theme
        nextButton?.backgroundColor     = theme.onboardingDisabledFill
        nextButton?.layer.cornerRadius  = 18
        nextButton?.layer.cornerCurve = .continuous
        nextButton?.layer.masksToBounds = false
        nextButton?.layer.shadowColor   = UIColor.clear.cgColor
        nextButton?.layer.shadowOffset  = CGSize(width: 0, height: 5)
        nextButton?.layer.shadowOpacity = 1
        nextButton?.layer.shadowRadius  = 0
        nextButton?.titleLabel?.font = BloomaType.button
        nextButton?.setTitleColor(theme.tertiaryText, for: .normal)
        nextButton?.isUserInteractionEnabled = false
    }

    // MARK: - Press animations

    @IBAction func backTouchDown(_ sender: UIButton)     { press(sender, down: true,  s: 3) }
    @IBAction func backTouchUp(_ sender: UIButton)       { press(sender, down: false, s: 3) }
    @IBAction func activityTouchDown(_ sender: UIButton) { press(sender, down: true,  s: 4) }
    @IBAction func activityTouchUp(_ sender: UIButton)   { press(sender, down: false, s: 4) }
    @IBAction func nextTouchDown(_ sender: UIButton)     { press(sender, down: true,  s: 5) }
    @IBAction func nextTouchUp(_ sender: UIButton)       { press(sender, down: false, s: 5) }

    private func press(_ btn: UIButton, down: Bool, s: CGFloat) {
        UIView.animate(withDuration: 0.12, delay: 0,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            btn.transform          = down ? CGAffineTransform(translationX: 0, y: s - 1) : .identity
            btn.layer.shadowOffset = CGSize(width: 0, height: down ? 1 : s)
        }
    }
}
