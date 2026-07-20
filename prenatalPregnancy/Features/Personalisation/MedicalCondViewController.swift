//
//  MedicalCondViewController.swift
//  Blooma
//
//  Created by ANOOP on 03/06/26.
//

import UIKit

class MedicalCondViewController: UIViewController {

    // MARK: - Outlets
    @IBOutlet weak var backButton: UIButton!
    // NOTE: backButton has NO animation — visible and fixed at all times.
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var titleBottomConstraint: NSLayoutConstraint!          // storyboard: -100, aim: 40
    @IBOutlet weak var subTitleLabel: UILabel!
    @IBOutlet weak var containerSheet: UIView!
    @IBOutlet weak var containerSheetBottomConstraint: NSLayoutConstraint! // storyboard: -120, resting: 0
    @IBOutlet weak var subs: UILabel!
    @IBOutlet var medCondition: [UIButton]!
    @IBOutlet weak var info: UIImageView!
    @IBOutlet weak var desc: UILabel!
    @IBOutlet weak var nextButton: UIButton!
    @IBOutlet weak var nextButtonBottomConstraint: NSLayoutConstraint!     // storyboard: 187, resting: 67

    // MARK: - Design tokens
    private let accentPink  = UIColor(hex: "#C96A86")
    private let hardShadow  = UIColor(hex: "#a0506b")
    private let purpleSub   = UIColor(hex: "#9882C4")
    private let highlightBg = UIColor(hex: "#F9EEF3")

    // MARK: - Injected
    var dataController: DataController!
    var isReturningFromNext = false

    // MARK: - State
    private var selectedConditions: Set<Int> = []
    private var isAnimatingIn = false

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("[MedCondVC] viewDidLoad")
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll()
        prepareForAnimation()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (medicalCondViewController: MedicalCondViewController, _) in
            medicalCondViewController.refreshTheme()
        }
        print("[MedCondVC] viewDidLoad — complete")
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

    deinit { print("[MedCondVC] deinit") }

    // MARK: - Prepare for animation
    // Container and nextButton start at storyboard values (-120 / 187) — never touched here.
    // Back button is always visible — never touched.
    // Only title, subtitle, and form elements are hidden ready to animate in.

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
    // Container and nextButton are NOT touched — they arrive at -120/187 via
    // PregnancyVC's morph and stay there. Only content animates in.

    func animateIn() {
        isAnimatingIn = true
        nextButton?.isUserInteractionEnabled = true

        // Title — overshoots then settles
        UIViewPropertyAnimator(
            duration: 0.55,
            controlPoint1: CGPoint(x: 0.34, y: 1.56),
            controlPoint2: CGPoint(x: 0.64, y: 1.0)
        ) {
            self.titleLabel?.alpha = 1
            self.titleBottomConstraint?.constant = 40
            self.view.layoutIfNeeded()
        }.startAnimation(afterDelay: 0.08)

        // Subtitle — smooth ease out
        UIViewPropertyAnimator(
            duration: 0.45,
            controlPoint1: CGPoint(x: 0.25, y: 0.46),
            controlPoint2: CGPoint(x: 0.45, y: 1.0)
        ) {
            self.subTitleLabel?.alpha = 1
            self.subTitleLabel?.transform = .identity
        }.startAnimation(afterDelay: 0.15)

        // Form elements stagger in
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
                self.isReturningFromNext = false
                print("[MedCondVC] animateIn — complete")
            }
    }

    // MARK: - Animate Out (Next tapped — forward navigation)
    // Container and nextButton are NOT touched — the next screen owns that morph.
    // Only content fades out.

    func animateOut(completion: @escaping () -> Void) {
        print("[MedCondVC] animateOut — start")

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
            print("[MedCondVC] animateOut — complete")
            completion()
        }
    }

    // MARK: - Back tapped (reverse morph back to PregnancyVC)
    // 1. Stagger out title, subtitle, chips, info
    // 2. Animate container -120 → 0, nextButton 187 → 67  (the reverse morph)
    // 3. Snap PregnancyVC's matching constraints to 0/67 instantly so they align
    // 4. Dismiss → PregnancyVC animateIn

    @IBAction func backTapped(_ sender: UIButton) {
        print("[MedCondVC] backTapped")
        backButton?.isUserInteractionEnabled = false

        // 1. Stagger out title, subtitle and form elements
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

        // 2. After content is gone, run the reverse morph on this VC's container/nextButton
        DispatchQueue.main.asyncAfter(deadline: .now() + fadeOutDuration) {
            self.containerSheetBottomConstraint?.constant = 0
            self.nextButtonBottomConstraint?.constant     = 67

            UIView.animate(
                withDuration: 0.62, delay: 0,
                usingSpringWithDamping: 0.72, initialSpringVelocity: 0.5,
                options: .curveEaseOut
            ) {
                self.view.layoutIfNeeded()
            } completion: { _ in
                guard let pregnancyVC = self.presentingViewController as? PregnancyDatesViewController else {
                    print("[MedCondVC] backTapped — WARNING: presentingViewController is NOT PregnancyDatesViewController")
                    return
                }

                // ✅ Snap PregnancyVC's constraints to match where the morph just landed
                pregnancyVC.containerBottomConstraint?.constant = 0
                pregnancyVC.nextButtonConstraint?.constant = 67
                pregnancyVC.view.layoutIfNeeded()  // commit instantly, no animation

                pregnancyVC.isReturningFromNext = true
                self.dismiss(animated: false) {
                    pregnancyVC.animateIn()
                }
            }
        }
    }

    // MARK: - Next tapped

    @IBAction func nextTapped(_ sender: UIButton) {
        saveConditions()
        // Persist step 2 so a crash/kill here can resume at ActivityVC
        dataController.saveOnboardingStep(2)
        nextButton?.isUserInteractionEnabled = false
        animateOut {
            let storyboard = UIStoryboard(name: "Personalisation", bundle: nil)
            let activityVC = storyboard.instantiateViewController(withIdentifier: "ActivityVC") as! ActivityViewController
            activityVC.dataController = self.dataController
            activityVC.modalPresentationStyle = .fullScreen
            activityVC.modalTransitionStyle   = .crossDissolve
            self.present(activityVC, animated: false)
        }
    }

    // MARK: - Condition chip tapped

    @IBAction func conditionTapped(_ sender: UIButton) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        let tag = sender.tag
        if tag == 0 {
            selectedConditions = selectedConditions.contains(0) ? [] : [0]
        } else {
            selectedConditions.remove(0)
            if selectedConditions.contains(tag) {
                selectedConditions.remove(tag)
            } else {
                selectedConditions.insert(tag)
            }
        }
        syncChipUI()
    }

    // MARK: - Sync chip UI

    private func syncChipUI() {
        let theme = dataController.theme
        (medCondition ?? []).forEach { btn in
            let selected = selectedConditions.contains(btn.tag)
            UIView.animate(withDuration: 0.20) {
                btn.backgroundColor    = selected ? theme.onboardingSelectedFill : theme.buttonGlassBackground
                btn.layer.borderColor  = selected
                    ? theme.accentSecondary.cgColor
                    : theme.buttonGlassBorder.cgColor
                btn.layer.shadowColor  = selected ? theme.accentSecondary.withAlphaComponent(0.12).cgColor : UIColor.clear.cgColor
                btn.layer.shadowOffset = CGSize(width: 0, height: selected ? 2 : 0)
                btn.layer.shadowOpacity = selected ? 1 : 0
                btn.layer.shadowRadius = selected ? 8 : 0
                btn.setTitleColor(theme.primaryText, for: .normal)
                btn.setConfiguredTitleColor(theme.primaryText)
            }
        }
    }

    // MARK: - Save

    private func saveConditions() {
        if selectedConditions.isEmpty {
            selectedConditions = [0]
        }
        
        let conditions = selectedConditions.compactMap { tag -> MedicalCondition? in
            switch tag {
            case 0: return MedicalCondition.none
            case 1: return .anemia
            case 2: return .hypertension
            case 3: return .diabetes
            case 4: return .thyroid
            case 5: return .obesity
            default: return nil
            }
        }
        dataController.updateMedicalCondition(conditions)
    }

    // MARK: - Form elements (excludes nextButton — it morphs, never fades)

    private func allFormElements() -> [UIView] {
        let chipsSorted = (medCondition ?? []).sorted { $0.tag < $1.tag }
        return ([subs] + chipsSorted + [info, desc]).compactMap { $0 as UIView? }
    }

    // MARK: - Styling

    private func refreshTheme() {
        applyAnimatedBackground(theme: dataController.theme)
        styleAll()
        syncChipUI()
    }

    private func styleAll() {
        styleBackButton()
        styleLabels()
        styleContainer()
        styleSubs()
        styleChips()
        styleInfoRow()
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
        titleLabel?.text      = "Health information"

        subTitleLabel?.font      = BloomaType.subtitle
        subTitleLabel?.textColor = theme.secondaryText
        subTitleLabel?.text      = "We'll use this to suggest safe and suitable routines"
    }

    private func styleContainer() {
        containerSheet?.applyBloomaSheet(theme: dataController.theme)
    }
    
    private func styleSubs() {
        let theme = dataController.theme
        subs?.font      = BloomaType.subtitle
        subs?.textColor = theme.secondaryText
        subs?.text = "Select any health conditions that apply to you."
    }

    private func styleChips() {
        let theme = dataController.theme
        (medCondition ?? []).forEach { btn in
            btn.backgroundColor     = theme.buttonGlassBackground
            btn.layer.cornerRadius  = 14
            btn.layer.cornerCurve = .continuous
            btn.layer.masksToBounds = false
            btn.layer.borderWidth   = 2
            btn.layer.borderColor   = theme.buttonGlassBorder.cgColor
            btn.layer.shadowColor   = UIColor.clear.cgColor
            btn.layer.shadowOffset  = .zero
            btn.layer.shadowOpacity = 1
            btn.layer.shadowRadius  = 0
            btn.titleLabel?.font    = BloomaType.bodyMedium
            btn.setTitleColor(theme.primaryText, for: .normal)
            btn.setConfiguredTitleColor(theme.primaryText)
        }
    }

    private func styleInfoRow() {
        let theme = dataController.theme
        info?.tintColor     = theme.accentSecondary
        desc?.font          = BloomaType.caption
        desc?.textColor     = theme.tertiaryText
        desc?.numberOfLines = 0
    }

    private func styleNextButton() {
        nextButton?.applyBloomaPrimaryButton(theme: dataController.theme)
        nextButton?.layer.cornerRadius = 18
    }

    // MARK: - Press animations

    @IBAction func backTouchDown(_ sender: UIButton)  { press(sender, down: true,  s: 3) }
    @IBAction func backTouchUp(_ sender: UIButton)    { press(sender, down: false, s: 3) }
    @IBAction func condTouchDown(_ sender: UIButton)  { press(sender, down: true,  s: 4) }
    @IBAction func condTouchUp(_ sender: UIButton)    { press(sender, down: false, s: 4) }
    @IBAction func nextTouchDown(_ sender: UIButton)  { press(sender, down: true,  s: 5) }
    @IBAction func nextTouchUp(_ sender: UIButton)    { press(sender, down: false, s: 5) }

    private func press(_ btn: UIButton, down: Bool, s: CGFloat) {
        UIView.animate(withDuration: 0.12, delay: 0,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            btn.transform          = down ? CGAffineTransform(translationX: 0, y: s - 1) : .identity
            btn.layer.shadowOffset = CGSize(width: 0, height: down ? 1 : s)
        }
    }
}
