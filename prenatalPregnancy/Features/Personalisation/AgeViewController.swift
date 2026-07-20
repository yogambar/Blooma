//
//  AgeViewController.swift
//  Blooma
//
//  Created by ANOOP on 02/06/26.
//

import UIKit

class AgeViewController: UIViewController {

    // MARK: - Outlets

    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var containerBottomConstraint: NSLayoutConstraint!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var titleConstraint: NSLayoutConstraint!   // set to -100 in storyboard
    @IBOutlet weak var subLabel: UILabel!
    @IBOutlet weak var ageBigLabel: UILabel!
    @IBOutlet weak var ageUnitLabel: UILabel!
    @IBOutlet weak var decrementButton: UIButton!
    @IBOutlet weak var incrementButton: UIButton!
    @IBOutlet weak var ageSlider: BloomaSlider!
    @IBOutlet weak var sliderMinLabel: UILabel!
    @IBOutlet weak var sliderMaxLabel: UILabel!
    @IBOutlet weak var divider: UIView!
    @IBOutlet var ageButtons: [UIButton]!
    @IBOutlet weak var nextButton: UIButton!
    @IBOutlet weak var nextButtonConstraint: NSLayoutConstraint!

    // MARK: - Design tokens (mirrors HTML exactly)

    private let accentPink   = UIColor(hex: "#C96A86")          // primary action colour
    private let hardShadow   = UIColor(hex: "#a0506b")          // hard drop-shadow colour
    private let softPink     = UIColor(hex: "#F48FB1")          // light fill / border tint
    private let purpleSub    = UIColor(hex: "#9882C4")          // subtitle / unit colour

    // MARK: - Injected

    var dataController: DataController!
    var isReturningFromNext = false

    // MARK: - State

    private let minAge: Float = 18
    private let maxAge: Float = 45
    private var currentAge: Float = 24 {
        didSet { syncAgeUI(animated: true) }
    }

    private let chipAges: [Float] = [18, 20, 24, 28, 32, 36, 40]
    private var isAnimatingIn = false

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("[AgeVC] viewDidLoad")
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll(theme: theme)
        setupSlider()
        view.layoutIfNeeded()
        prepareForAnimation()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (ageViewController: AgeViewController, _) in
            ageViewController.refreshTheme()
        }
        print("[AgeVC] viewDidLoad — complete")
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

    deinit { print("[AgeVC] deinit") }

    // MARK: - Prepare

    private func prepareForAnimation() {
        titleConstraint?.constant = -100
        titleLabel?.alpha     = 0
        subLabel?.alpha       = 0
        subLabel?.transform   = CGAffineTransform(translationX: 0, y: 20)

        if isReturningFromNext {
            // Sheet and nextButton are already positioned correctly by PregnancyVC's
            // back animation — don't touch them, just hide the form elements
            allFormElements()
                .filter { $0 !== nextButton }
                .forEach {
                    $0.alpha     = 0
                    $0.transform = CGAffineTransform(translationX: 0, y: 20)
                }
        } else {
            // Normal first-entry: everything hidden including nextButton
            allFormElements().forEach {
                $0.alpha     = 0
                $0.transform = CGAffineTransform(translationX: 0, y: 20)
            }
        }

        view.layoutIfNeeded()
    }

    // MARK: - Animate In

    func animateIn() {
        isAnimatingIn = true

        if isReturningFromNext {
            // Sheet is already at -85.33, nextButton already at 152.33 — just ensure visible
            nextButton?.alpha     = 1
            nextButton?.transform = .identity
            nextButton?.isUserInteractionEnabled = true
        } else {
            // Coming from SignupVC — sheet is already up (SignupVC lifted it to -85.33
            // via morphToAgeVC), nextButton starts hidden and bounces in with the form
            nextButton?.alpha     = 0
            nextButton?.transform = CGAffineTransform(translationX: 0, y: 20)
        }

        UIView.animate(
            withDuration: 0.55, delay: 0,
            usingSpringWithDamping: 0.65, initialSpringVelocity: 0.4,
            options: .curveEaseOut
        ) {
            self.titleLabel?.alpha          = 1
            self.titleLabel?.transform      = .identity
            self.titleConstraint?.constant  = 40
            self.view.layoutIfNeeded()
        }

        UIView.animate(
            withDuration: 0.45, delay: 0.08,
            options: .curveEaseOut
        ) {
            self.subLabel?.alpha     = 1
            self.subLabel?.transform = .identity
        } completion: { _ in
            self.bounceFormIn()
        }
    }

    private func bounceFormIn() {
        // When returning from next, nextButton is already visible — exclude it
        let elements = isReturningFromNext
            ? allFormElements().filter { $0 !== nextButton }
            : allFormElements()

        elements.enumerated().forEach { index, view in
            UIView.animate(
                withDuration: 0.45, delay: Double(index) * 0.07,
                usingSpringWithDamping: 0.74, initialSpringVelocity: 0.3,
                options: .curveEaseOut
            ) {
                view.alpha     = 1
                view.transform = .identity
            }
        }

        let totalDuration = Double(elements.count) * 0.07 + 0.45
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDuration) {
            self.isAnimatingIn      = false
            self.isReturningFromNext = false   // reset for any future re-use
            print("[AgeVC] animateIn — complete")
        }
    }

    private func allFormElements() -> [UIView] {
        let chipsSorted = (ageButtons ?? []).sorted { $0.tag < $1.tag }
        return ([ageBigLabel, ageUnitLabel,
                 decrementButton, incrementButton,
                 ageSlider, sliderMinLabel, sliderMaxLabel,
                 divider]                                   // ← divider included
                + chipsSorted
                + [nextButton]).compactMap { $0 as UIView? }
    }

    // MARK: - Animate Out

    func animateOut(completion: @escaping () -> Void) {
        // 1. Fade out title + subLabel immediately
        UIView.animate(withDuration: 0.18) {
            self.titleLabel?.alpha = 0
            self.subLabel?.alpha   = 0
        }

        // 2. All form elements animate out EXCEPT nextButton
        let elementsWithoutNext = allFormElements().filter { $0 !== nextButton }
        elementsWithoutNext.enumerated().forEach { index, view in
            UIView.animate(
                withDuration: 0.22, delay: Double(index) * 0.025,
                options: .curveEaseIn
            ) {
                view.alpha     = 0
                view.transform = CGAffineTransform(translationX: 0, y: -20)
            }
        }

        // 3. After elements gone, bounce container up + shift nextButton constraint
        let elementsFadeTime = Double(elementsWithoutNext.count) * 0.025 + 0.22
        DispatchQueue.main.asyncAfter(deadline: .now() + elementsFadeTime) {
            self.containerBottomConstraint?.constant = 0
            self.nextButtonConstraint?.constant      = 67

            UIView.animate(
                withDuration: 0.62, delay: 0,
                usingSpringWithDamping: 0.72, initialSpringVelocity: 0.5,
                options: .curveEaseOut
            ) {
                self.view.layoutIfNeeded()
            } completion: { _ in
                completion()
            }
        }
    }
    
    /// Reverses the animateOut collapse: slides sheet back to -85.33 and
    /// returns nextButton shadow offset to its resting position, then calls completion.
    func animateSheetBackIn(completion: @escaping () -> Void) {
        // Make sure next button is re-enabled and form elements are still hidden
        nextButton?.isUserInteractionEnabled = true

        // Step 1: restore nextButton constraint back to resting (152.33 equivalent)
        // and sheet back to -85.33 — mirror of animateOut step 3
        containerBottomConstraint?.constant  = -85.33
        nextButtonConstraint?.constant       = 152.33   // ← your storyboard resting value

        UIView.animate(
            withDuration: 0.62, delay: 0,
            usingSpringWithDamping: 0.72, initialSpringVelocity: 0.5,
            options: .curveEaseOut
        ) {
            self.view.layoutIfNeeded()
        } completion: { _ in
            completion()
        }
    }

    // MARK: - Styling

    private func refreshTheme() {
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll(theme: theme)
        syncAgeUI(animated: false)
    }

    private func styleAll(theme: AppTheme) {
        styleContainer(theme: theme)
        styleLabels(theme: theme)
        styleAgeDisplay(theme: theme)
        styleStepperButtons(theme: theme)
        styleSlider(theme: theme)
        styleSliderRangeLabels(theme: theme)
        styleDivider(theme: theme)
        styleChipButtons(theme: theme)
        styleNextButton(theme: theme)
    }

    private func styleContainer(theme: AppTheme) {
        containerView?.applyBloomaSheet(theme: theme)
    }

    private func styleLabels(theme: AppTheme) {
        titleLabel?.font      = BloomaType.hero
        titleLabel?.textColor = theme.primaryText
        titleLabel?.text      = "Tell us about yourself"

        subLabel?.font      = BloomaType.subtitle
        subLabel?.textColor = theme.secondaryText
        subLabel?.text      = "How old are you?"
    }

    private func styleAgeDisplay(theme: AppTheme) {
        ageBigLabel?.font          = BloomaType.stat
        ageBigLabel?.textColor     = theme.primaryText
        ageBigLabel?.textAlignment = .center
        ageBigLabel?.text          = "\(Int(currentAge))"
        // Subtle shadow depth
        ageBigLabel?.layer.shadowColor   = accentPink.withAlphaComponent(0.18).cgColor
        ageBigLabel?.layer.shadowOffset  = CGSize(width: 0, height: 4)
        ageBigLabel?.layer.shadowOpacity = 1
        ageBigLabel?.layer.shadowRadius  = 0

        ageUnitLabel?.font          = BloomaType.control
        ageUnitLabel?.textColor     = theme.secondaryText
        ageUnitLabel?.textAlignment = .center
        ageUnitLabel?.text          = "years old"
    }

    private func styleStepperButtons(theme: AppTheme) {
        [decrementButton, incrementButton].forEach { btn in
            guard let btn else { return }
            btn.configuration = nil
            btn.menu = nil
            btn.showsMenuAsPrimaryAction = false
            btn.setTitle(nil, for: .normal)
            btn.setTitle(nil, for: .highlighted)
            btn.setTitle(nil, for: .selected)
            btn.backgroundColor    = theme.buttonGlassBackground
            btn.tintColor          = theme.accentSecondary
            btn.layer.cornerRadius = 12
            btn.layer.cornerCurve = .continuous
            btn.layer.borderWidth  = 1.5
            btn.layer.borderColor  = theme.buttonGlassBorder.cgColor
            btn.layer.masksToBounds  = false
            btn.layer.shadowColor    = theme.shadowSoft.cgColor
            btn.layer.shadowOffset   = CGSize(width: 0, height: 4)
            btn.layer.shadowOpacity  = 1
            btn.layer.shadowRadius   = 10
        }
        let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        decrementButton?.setImage(UIImage(systemName: "minus", withConfiguration: cfg), for: .normal)
        incrementButton?.setImage(UIImage(systemName: "plus",  withConfiguration: cfg), for: .normal)
    }

    private func styleSlider(theme: AppTheme) {
        ageSlider?.trackFillStart   = theme.accentPrimary
        ageSlider?.trackFillEnd     = theme.accentSecondary
        ageSlider?.trackEmptyColor  = theme.accentPrimary.withAlphaComponent(0.15)
        ageSlider?.trackHeight      = 6
        ageSlider?.thumbDiameter    = 28
        ageSlider?.thumbBorderColor = theme.accentSecondary
        ageSlider?.thumbFillColor = theme.onboardingSurface
        ageSlider?.thumbBorderWidth = 3
    }

    private func styleSliderRangeLabels(theme: AppTheme) {
        [sliderMinLabel, sliderMaxLabel].forEach {
            $0?.font      = BloomaType.caption
            $0?.textColor = theme.tertiaryText
        }
        sliderMinLabel?.text = "\(Int(minAge))"
        sliderMaxLabel?.text = "\(Int(maxAge))+"
    }

    private func styleDivider(theme: AppTheme) {
        divider?.backgroundColor = theme.divider
    }

    private func styleChipButtons(theme: AppTheme) {
        (ageButtons ?? []).sorted { $0.tag < $1.tag }.enumerated().forEach { index, btn in
            btn.backgroundColor  = theme.buttonGlassBackground
            btn.setTitleColor(theme.primaryText, for: .normal)
            btn.setConfiguredTitleColor(theme.primaryText)
            btn.titleLabel?.font = BloomaType.control
            btn.layer.cornerRadius  = 12
            btn.layer.cornerCurve = .continuous
            btn.layer.borderWidth   = 1.0
            btn.layer.borderColor   = theme.buttonGlassBorder.cgColor
            btn.layer.masksToBounds = false
            btn.layer.shadowColor   = UIColor.clear.cgColor
            btn.layer.shadowOffset  = CGSize(width: 0, height: 5)
            btn.layer.shadowOpacity = 1
            btn.layer.shadowRadius  = 0
        }
    }

    private func styleNextButton(theme: AppTheme) {
        nextButton?.applyBloomaPrimaryButton(theme: theme)
        nextButton?.layer.cornerRadius = 18
    }

    // MARK: - Slider Setup

    private func setupSlider() {
        ageSlider.minimumValue = minAge
        ageSlider.maximumValue = maxAge
        ageSlider.value        = currentAge
        ageSlider.addTarget(self, action: #selector(sliderChanged(_:)), for: .valueChanged)
        ageSlider.addTarget(self, action: #selector(sliderTouchDown(_:)), for: .touchDown)
        ageSlider.addTarget(self, action: #selector(sliderTouchUp(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        syncAgeUI(animated: false)
        print("[AgeVC] slider frame after setupSlider: \(ageSlider.frame)")
        print("[AgeVC] slider superview: \(String(describing: ageSlider.superview))")
        print("[AgeVC] slider isUserInteractionEnabled: \(ageSlider.isUserInteractionEnabled)")
        print("[AgeVC] slider isEnabled: \(ageSlider.isEnabled)")
        print("[AgeVC] slider minimumValue: \(ageSlider.minimumValue), maximumValue: \(ageSlider.maximumValue), value: \(ageSlider.value)")
    }

    @objc private func sliderTouchDown(_ sender: BloomaSlider) {
        print("[AgeVC] 👇 slider touchDown — value: \(sender.value)")
    }

    @objc private func sliderTouchUp(_ sender: BloomaSlider) {
        print("[AgeVC] 👆 slider touchUp — value: \(sender.value)")
    }

    // MARK: - Sync UI

    private func syncAgeUI(animated: Bool) {
        let ageInt = Int(currentAge)
        print("[syncAgeUI] ▶ called — currentAge: \(currentAge), ageInt: \(ageInt), animated: \(animated)")
        print("[syncAgeUI] ageBigLabel is nil: \(ageBigLabel == nil)")
        print("[syncAgeUI] ageSlider is nil: \(ageSlider == nil)")

        if animated {
            UIView.transition(with: ageBigLabel,
                              duration: 0.18,
                              options: .transitionCrossDissolve) {
                self.ageBigLabel?.text = "\(ageInt)"
                print("[syncAgeUI] ageBigLabel text set to \(ageInt)")
            }
            UIView.animate(
                withDuration: 0.12, delay: 0,
                usingSpringWithDamping: 0.5, initialSpringVelocity: 0.8,
                options: .curveEaseOut
            ) {
                self.ageBigLabel?.transform = CGAffineTransform(scaleX: 1.06, y: 1.06)
            } completion: { _ in
                UIView.animate(withDuration: 0.12) {
                    self.ageBigLabel?.transform = .identity
                }
            }
        } else {
            ageBigLabel?.text = "\(ageInt)"
            print("[syncAgeUI] ageBigLabel text set (no anim) to \(ageInt)")
        }

        print("[syncAgeUI] slider value BEFORE set: \(ageSlider?.value ?? -1)")
        ageSlider?.setValue(currentAge, animated: animated)
        print("[syncAgeUI] slider value AFTER set: \(ageSlider?.value ?? -1)")

        highlightMatchingChip(age: ageInt)
    }

    private func highlightMatchingChip(age: Int) {
        print("[highlightChip] ▶ looking for age: \(age)")
        print("[highlightChip] ageButtons count: \(ageButtons?.count ?? 0)")
        print("[highlightChip] chipAges: \(chipAges)")

        (ageButtons ?? []).forEach { btn in
            let index = btn.tag
            guard index < chipAges.count else {
                print("[highlightChip] ⚠️ btn.tag \(index) is out of chipAges range (\(chipAges.count))")
                return
            }
            let chipAge = Int(chipAges[index])
            let selected = chipAge == age
            print("[highlightChip] btn.tag: \(index), chipAge: \(chipAge), selected: \(selected)")

            UIView.animate(withDuration: 0.20) {
                let theme = self.dataController.theme
                if selected {
                    btn.backgroundColor = theme.onboardingSelectedFill
                    btn.setTitleColor(theme.primaryText, for: .normal)
                    btn.setConfiguredTitleColor(theme.primaryText)
                    btn.layer.borderColor = theme.accentSecondary.cgColor
                    btn.layer.shadowColor   = theme.accentSecondary.withAlphaComponent(0.14).cgColor
                    btn.layer.shadowOpacity = 1
                    btn.layer.shadowOffset  = CGSize(width: 0, height: 2)
                    btn.layer.shadowRadius  = 8
                } else {
                    btn.backgroundColor = theme.buttonGlassBackground
                    btn.setTitleColor(theme.primaryText, for: .normal)
                    btn.setConfiguredTitleColor(theme.primaryText)
                    btn.layer.borderColor = theme.buttonGlassBorder.cgColor
                    btn.layer.shadowColor   = UIColor.clear.cgColor
                    btn.layer.shadowOpacity = 0
                    btn.layer.shadowOffset  = CGSize(width: 0, height: 0)
                    btn.layer.shadowRadius  = 0
                }
            }
        }
    }

    // MARK: - Actions

    @objc private func sliderChanged(_ sender: BloomaSlider) {
        print("[sliderChanged] ▶ new value: \(sender.value)")
        currentAge = sender.value
        print("[sliderChanged] currentAge set to: \(currentAge)")
    }

    @IBAction func decrementTapped(_ sender: UIButton) {
        print("[decrement] ▶ currentAge before: \(currentAge), minAge: \(minAge)")
        guard currentAge > minAge else {
            print("[decrement] ⚠️ already at min, ignoring")
            return
        }
        currentAge = max(minAge, currentAge - 1)
        print("[decrement] currentAge after: \(currentAge)")
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @IBAction func incrementTapped(_ sender: UIButton) {
        print("[increment] ▶ currentAge before: \(currentAge), maxAge: \(maxAge)")
        guard currentAge < maxAge else {
            print("[increment] ⚠️ already at max, ignoring")
            return
        }
        currentAge = min(maxAge, currentAge + 1)
        print("[increment] currentAge after: \(currentAge)")
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    @IBAction func chipTapped(_ sender: UIButton) {
        print("[chipTapped] ▶ btn.tag: \(sender.tag)")
        let index = sender.tag
        guard index < chipAges.count else {
            print("[chipTapped] ⚠️ tag \(index) out of range, chipAges.count: \(chipAges.count)")
            return
        }
        print("[chipTapped] setting currentAge from \(currentAge) to \(chipAges[index])")
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        currentAge = chipAges[index]
        print("[chipTapped] currentAge is now \(currentAge)")
    }

    @IBAction func nextTapped(_ sender: UIButton) {
        print("[AgeVC] nextTapped — selected age: \(Int(currentAge))")
        dataController.userProfile.age = Int(currentAge)
        // Persist step 0 so a crash/kill here can resume at PregnancyDates
        dataController.saveOnboardingStep(0)
        // Disable to prevent double-tap during animation
        nextButton?.isUserInteractionEnabled = false

        animateOut {
            let storyboard = UIStoryboard(name: "Personalisation", bundle: nil)
            let pregnancyVC = storyboard.instantiateViewController(withIdentifier: "PregnancyDatesVC") as! PregnancyDatesViewController
            pregnancyVC.dataController = self.dataController
            pregnancyVC.modalPresentationStyle = .fullScreen
            pregnancyVC.modalTransitionStyle = .crossDissolve
            self.present(pregnancyVC, animated: false)
        }
    }

    // MARK: - Button Press Animations

    @IBAction func nextTouchDown(_ sender: UIButton)    { press(sender, down: true,  s: 5) }
    @IBAction func nextTouchUp(_ sender: UIButton)      { press(sender, down: false, s: 5) }
    @IBAction func stepperTouchDown(_ sender: UIButton) { press(sender, down: true,  s: 4) }
    @IBAction func stepperTouchUp(_ sender: UIButton)   { press(sender, down: false, s: 4) }
    @IBAction func chipTouchDown(_ sender: UIButton)    { press(sender, down: true,  s: 3) }
    @IBAction func chipTouchUp(_ sender: UIButton)      { press(sender, down: false, s: 3) }

    private func press(_ btn: UIButton, down: Bool, s: CGFloat) {
        UIView.animate(withDuration: 0.12, delay: 0,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            btn.transform          = down ? CGAffineTransform(translationX: 0, y: s - 1) : .identity
            btn.layer.shadowOffset = CGSize(width: 0, height: down ? 1 : s)
        }
    }
}
