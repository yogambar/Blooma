//
//  PregnancyDatesViewController.swift
//  Blooma
//
//  Created by ANOOP on 03/06/26.
//

import UIKit

final class PregnancyDatesViewController: UIViewController {

    // MARK: - Outlets
    @IBOutlet weak var backButton: UIButton!
    @IBOutlet weak var backButtonLeadingConstraint: NSLayoutConstraint! // storyboard: -100, aim: 16
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subTitleLabel: UILabel!
    @IBOutlet weak var titleBottomConstraint: NSLayoutConstraint!       // storyboard: -100, aim: 40
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var containerBottomConstraint: NSLayoutConstraint!
    @IBOutlet weak var lmpButton: UIButton!
    @IBOutlet weak var orLabel: UILabel!
    @IBOutlet weak var eddButton: UIButton!
    @IBOutlet weak var pickerContainerView: UIView!
    @IBOutlet weak var pickerTitleLabel: UILabel!
    @IBOutlet weak var datePicker: BloomaDatePicker!
    @IBOutlet weak var resultPillView: UIView!
    @IBOutlet weak var resultTitleLabel: UILabel!
    @IBOutlet weak var resultValueLabel: UILabel!
    @IBOutlet weak var nextButton: UIButton!
    @IBOutlet weak var nextButtonConstraint: NSLayoutConstraint!

    // MARK: - Design tokens
    private let accentPink  = UIColor(hex: "#C96A86")
    private let hardShadow  = UIColor(hex: "#a0506b")
    private let purpleSub   = UIColor(hex: "#9882C4")
    private let highlightBg = UIColor(hex: "#F9EEF3")

    // MARK: - Injected
    var dataController: DataController!

    // MARK: - Flags
    var isReturningFromNext = false

    // MARK: - Mode

    enum Mode { case lmp, edd }

    private var selectedMode: Mode = .lmp {
        didSet {
            guard oldValue != selectedMode else { return }
            print("[PregnancyVC] mode → \(selectedMode)")
            clampSelectionToValidRange()
            syncModeUI()
            recalculate()
        }
    }

    // MARK: - Calendar data

    private let monthNames = ["January","February","March","April","May","June",
                              "July","August","September","October","November","December"]
    private let allDays   = Array(1...31)
    private let allMonths = Array(1...12)
    private let allYears: [Int] = {
        let y = Calendar.current.component(.year, from: Date())
        return Array((y - 2)...(y + 2))
    }()

    // MARK: - Selection state (1-based)
    private var selDay:   Int = 1
    private var selMonth: Int = 1
    private var selYear:  Int = Calendar.current.component(.year, from: Date())

    // MARK: - Animation guard
    private var isAnimatingIn = false

    // MARK: - Computed bounds

    private var today: Date {
        Calendar.current.startOfDay(for: Date())
    }

    private var minDate: Date {
        switch selectedMode {
        case .lmp: return Calendar.current.date(byAdding: .month, value: -18, to: today)!
        case .edd: return today
        }
    }

    private var maxDate: Date {
        switch selectedMode {
        case .lmp: return Calendar.current.date(byAdding: .day, value: -1, to: today)!
        case .edd: return Calendar.current.date(byAdding: .month, value: 10, to: today)!
        }
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("[PregnancyVC] viewDidLoad")
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        resetToDefaultDate()
        styleAll()
        setupPicker()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (viewController: PregnancyDatesViewController, _) in
            viewController.refreshTheme()
        }
        syncModeUI()
        recalculate()
        prepareForAnimation()
        print("[PregnancyVC] viewDidLoad — complete")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshTheme()
        print("[PregnancyVC] viewWillAppear — isReturningFromNext: \(isReturningFromNext)")
        print("[PregnancyVC] viewWillAppear — containerBottom: \(containerBottomConstraint?.constant ?? -999), nextButtonConstraint: \(nextButtonConstraint?.constant ?? -999)")
        guard !isReturningFromNext else {
            print("[PregnancyVC] viewWillAppear — SKIPPING prepareForAnimation (returning from next)")
            return
        }
        print("[PregnancyVC] viewWillAppear — calling prepareForAnimation")
        prepareForAnimation()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        print("[PregnancyVC] viewDidAppear — isAnimatingIn: \(isAnimatingIn), isReturningFromNext: \(isReturningFromNext)")
        print("[PregnancyVC] viewDidAppear — containerBottom: \(containerBottomConstraint?.constant ?? -999), nextButtonConstraint: \(nextButtonConstraint?.constant ?? -999)")
        // If returning from MedicalCondVC, animateIn is triggered by MedicalCondVC's
        // dismiss completion — NOT here. viewDidAppear fires too early (before morph ends).
        guard !isAnimatingIn && !isReturningFromNext else {
            print("[PregnancyVC] viewDidAppear — SKIPPING animateIn (isAnimatingIn: \(isAnimatingIn), isReturningFromNext: \(isReturningFromNext))")
            return
        }
        print("[PregnancyVC] viewDidAppear — calling animateIn")
        animateIn()
    }

    deinit { print("[PregnancyVC] deinit") }

    // MARK: - Default date

    private func resetToDefaultDate() {
        let cal = Calendar.current
        let target: Date
        switch selectedMode {
        case .lmp: target = cal.date(byAdding: .day, value: -1, to: today)!
        case .edd: target = cal.date(byAdding: .day, value: 280, to: today)!
        }
        let clamped = min(max(target, minDate), maxDate)
        let comps   = cal.dateComponents([.day, .month, .year], from: clamped)
        selDay   = comps.day!
        selMonth = comps.month!
        selYear  = comps.year!
    }

    private func clampSelectionToValidRange() {
        let cal    = Calendar.current
        let maxDay = daysInMonth(month: selMonth, year: selYear)
        selDay     = min(selDay, maxDay)
        var comps   = DateComponents()
        comps.day   = selDay; comps.month = selMonth; comps.year = selYear
        guard let date = cal.date(from: comps) else { return }
        let clamped = min(max(date, minDate), maxDate)
        let cc      = cal.dateComponents([.day, .month, .year], from: clamped)
        selDay   = cc.day!
        selMonth = cc.month!
        selYear  = cc.year!
    }

    // MARK: - Picker

    private func setupPicker() {
        let theme = dataController.theme
        datePicker.highlightColor = theme.onboardingSelectedFill
        datePicker.accentColor = theme.accentSecondary
        datePicker.dataSource = self
        datePicker.delegate   = self
        scrollPickerToSelection(animated: false)
    }

    private func scrollPickerToSelection(animated: Bool) {
        let dayIdx   = allDays.firstIndex(of: selDay)     ?? 0
        let monthIdx = allMonths.firstIndex(of: selMonth) ?? 0
        let yearIdx  = allYears.firstIndex(of: selYear)   ?? 0
        datePicker.reloadAllComponents()
        datePicker.selectRow(dayIdx,   inComponent: 0, animated: animated)
        datePicker.selectRow(monthIdx, inComponent: 1, animated: animated)
        datePicker.selectRow(yearIdx,  inComponent: 2, animated: animated)
    }

    // MARK: - Helpers

    private func daysInMonth(month: Int, year: Int) -> Int {
        var comps = DateComponents(); comps.month = month; comps.year = year
        let cal = Calendar.current
        guard let date  = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: date) else { return 31 }
        return range.count
    }

    private var selectedDate: Date? {
        var comps = DateComponents()
        comps.day = selDay; comps.month = selMonth; comps.year = selYear
        return Calendar.current.date(from: comps)
    }

    private func isDayRowEnabled(_ row: Int) -> Bool {
        let day = allDays[row]
        guard day <= daysInMonth(month: selMonth, year: selYear) else { return false }
        var c = DateComponents(); c.day = day; c.month = selMonth; c.year = selYear
        guard let d = Calendar.current.date(from: c) else { return false }
        return d >= minDate && d <= maxDate
    }

    private func isMonthRowEnabled(_ row: Int) -> Bool {
        let month = allMonths[row]
        let cal   = Calendar.current
        var sc = DateComponents(); sc.day = 1;  sc.month = month; sc.year = selYear
        var ec = DateComponents(); ec.day = daysInMonth(month: month, year: selYear)
        ec.month = month; ec.year = selYear
        guard let first = cal.date(from: sc), let last = cal.date(from: ec) else { return false }
        return first <= maxDate && last >= minDate
    }

    private func isYearRowEnabled(_ row: Int) -> Bool {
        let year = allYears[row]
        let cal  = Calendar.current
        var sc = DateComponents(); sc.day = 1;  sc.month = 1;  sc.year = year
        var ec = DateComponents(); ec.day = 31; ec.month = 12; ec.year = year
        guard let first = cal.date(from: sc), let last = cal.date(from: ec) else { return false }
        return first <= maxDate && last >= minDate
    }

    // MARK: - Recalculate

    private func recalculate() {
        guard let pickedDate = selectedDate else { return }
        let f = DateFormatter(); f.dateFormat = "dd MMMM, yyyy"
        switch selectedMode {
        case .lmp:
            let edd = Calendar.current.date(byAdding: .day, value: 280, to: pickedDate)!
            resultTitleLabel?.text = "ESTIMATED DUE DATE"
            resultValueLabel?.text = f.string(from: edd)
        case .edd:
            let lmp = Calendar.current.date(byAdding: .day, value: -280, to: pickedDate)!
            resultTitleLabel?.text = "LAST PERIOD AROUND"
            resultValueLabel?.text = f.string(from: lmp)
        }
    }

    // MARK: - Save

    private func savePregnancyDates() {
        guard let pickedDate = selectedDate else { return }
        let cal = Calendar.current
        let lmpDate: Date
        let eddDate: Date
        switch selectedMode {
        case .lmp:
            lmpDate = pickedDate
            eddDate = cal.date(byAdding: .day, value: 280, to: lmpDate)!
        case .edd:
            eddDate = pickedDate
            lmpDate = cal.date(byAdding: .day, value: -280, to: eddDate)!
        }
        let calculation = PregnancyDateCalculation.fromLMP(lmpDate, calendar: cal, today: today)
        dataController.updatePregnancyDates(
            lmpDate: calculation.lmpDate,
            eddDate: eddDate,
            gestationalWeek: calculation.gestationalWeek,
            gestationalDay: calculation.gestationalDay,
            trimester: calculation.trimester
        )
    }

    // MARK: - Sync mode UI
    // Selected button: white bg, pink border, hard shadow (hard shadow replaces fill)
    // Deselected button: white bg, faint border, no shadow

    private func syncModeUI() {
        let isLMP = selectedMode == .lmp
        let theme = dataController.theme

        UIView.animate(withDuration: 0.20) {
            // LMP button
            self.lmpButton?.backgroundColor   = isLMP ? theme.onboardingSelectedFill : theme.buttonGlassBackground
            self.lmpButton?.layer.borderColor = isLMP
                ? theme.accentSecondary.cgColor
                : theme.buttonGlassBorder.cgColor
            self.lmpButton?.layer.shadowColor  = isLMP ? theme.accentSecondary.withAlphaComponent(0.12).cgColor : UIColor.clear.cgColor
            self.lmpButton?.layer.shadowOffset = CGSize(width: 0, height: isLMP ? 2 : 0)
            self.lmpButton?.layer.shadowOpacity = isLMP ? 1 : 0
            self.lmpButton?.layer.shadowRadius = isLMP ? 10 : 0

            // EDD button
            self.eddButton?.backgroundColor   = isLMP ? theme.buttonGlassBackground : theme.onboardingSelectedFill
            self.eddButton?.layer.borderColor = isLMP
                ? theme.buttonGlassBorder.cgColor
                : theme.accentSecondary.cgColor
            self.eddButton?.layer.shadowColor  = isLMP ? UIColor.clear.cgColor : theme.accentSecondary.withAlphaComponent(0.12).cgColor
            self.eddButton?.layer.shadowOffset = CGSize(width: 0, height: isLMP ? 0 : 2)
            self.eddButton?.layer.shadowOpacity = isLMP ? 0 : 1
            self.eddButton?.layer.shadowRadius = isLMP ? 0 : 10
        }

        // Rebuild icon + label stacks with correct tint
        setupModeButtonContent(lmpButton, icon: "calendar",
                               title: "Last Period", sub: "LMP date", selected: isLMP)
        setupModeButtonContent(eddButton, icon: "target",
                               title: "Due Date",    sub: "EDD date", selected: !isLMP)

        pickerTitleLabel?.text = isLMP ? "FIRST DAY OF LAST PERIOD" : "YOUR ESTIMATED DUE DATE"
        scrollPickerToSelection(animated: false)
    }

    // MARK: - Styling

    private func refreshTheme() {
        let theme = dataController.theme
        applyAnimatedBackground(theme: theme)
        styleAll()
        datePicker.highlightColor = theme.onboardingSelectedFill
        datePicker.accentColor = theme.accentSecondary
        syncModeUI()
        recalculate()
    }

    private func styleAll() {
        styleBackButton(); styleLabels(); styleContainer()
        styleOrLabel(); styleModeButtons()
        stylePickerContainer(); styleResultPill(); styleNextButton()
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
        titleLabel?.text      = "Pregnancy dates"
        subTitleLabel?.font      = BloomaType.subtitle
        subTitleLabel?.textColor = theme.secondaryText
        subTitleLabel?.text      = "Tell us what you know — we'll handle the rest"
    }

    private func styleContainer() {
        containerView?.applyBloomaSheet(theme: dataController.theme)
    }

    private func styleOrLabel() {
        let theme = dataController.theme
        orLabel?.font      = BloomaType.caption
        orLabel?.textColor = theme.tertiaryText
        orLabel?.text      = "or"
    }

    private func styleModeButtons() {
        let theme = dataController.theme
        [lmpButton, eddButton].forEach { btn in
            guard let btn else { return }
            btn.backgroundColor     = theme.buttonGlassBackground
            btn.layer.cornerRadius  = 14
            btn.layer.cornerCurve = .continuous
            btn.layer.masksToBounds = false
            btn.layer.borderWidth   = 2
            btn.layer.shadowOpacity = 1
            btn.layer.shadowRadius  = 0
        }
        // Initial state: LMP selected
        lmpButton?.backgroundColor = theme.onboardingSelectedFill
        lmpButton?.layer.borderColor  = theme.accentSecondary.cgColor
        lmpButton?.layer.shadowColor  = theme.accentSecondary.withAlphaComponent(0.12).cgColor
        lmpButton?.layer.shadowOffset = CGSize(width: 0, height: 2)
        lmpButton?.layer.shadowRadius = 10

        eddButton?.layer.borderColor  = theme.buttonGlassBorder.cgColor
        eddButton?.layer.shadowColor  = UIColor.clear.cgColor
        eddButton?.layer.shadowOffset = .zero

        setupModeButtonContent(lmpButton, icon: "calendar",
                               title: "Last Period", sub: "LMP date", selected: true)
        setupModeButtonContent(eddButton, icon: "target",
                               title: "Due Date",    sub: "EDD date", selected: false)
    }

    private func setupModeButtonContent(_ btn: UIButton?, icon: String,
                                        title: String, sub: String, selected: Bool) {
        guard let btn else { return }
        btn.subviews.compactMap { $0 as? UIStackView }.forEach { $0.removeFromSuperview() }

        let stack = UIStackView()
        stack.axis = .vertical; stack.alignment = .center; stack.spacing = 4
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false

        let img = UIImageView(image: UIImage(systemName: icon))
        let theme = dataController.theme
        // Selected: accent pink tint on white bg. Deselected: muted grey.
        img.tintColor = selected ? theme.accentSecondary : theme.tertiaryText
        img.contentMode = .scaleAspectFit
        img.widthAnchor.constraint(equalToConstant: 22).isActive  = true
        img.heightAnchor.constraint(equalToConstant: 22).isActive = true

        let titleLbl = UILabel()
        titleLbl.text      = title
        titleLbl.font      = BloomaType.smallButton
        titleLbl.textColor = selected ? theme.primaryText : theme.secondaryText

        let subLbl = UILabel()
        subLbl.text      = sub
        subLbl.font      = BloomaType.caption
        subLbl.textColor = selected
            ? theme.secondaryText
            : theme.tertiaryText

        stack.addArrangedSubview(img)
        stack.addArrangedSubview(titleLbl)
        stack.addArrangedSubview(subLbl)
        btn.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: btn.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: btn.centerYAnchor)
        ])
    }

    private func stylePickerContainer() {
        let theme = dataController.theme
        pickerContainerView?.backgroundColor    = theme.onboardingMutedSurface
        pickerContainerView?.layer.cornerRadius = 16
        pickerTitleLabel?.font      = BloomaType.caption
        pickerTitleLabel?.textColor = theme.accentSecondary
        pickerTitleLabel?.text      = "FIRST DAY OF LAST PERIOD"
    }

    private func styleResultPill() {
        let theme = dataController.theme
        resultPillView?.backgroundColor    = theme.buttonGlassBackground
        resultPillView?.layer.cornerRadius = 12
        resultPillView?.layer.borderWidth  = 1
        resultPillView?.layer.borderColor  = theme.buttonGlassBorder.cgColor
        resultTitleLabel?.font      = BloomaType.caption
        resultTitleLabel?.textColor = theme.secondaryText
        resultValueLabel?.font      = BloomaType.bodyMedium
        resultValueLabel?.textColor = theme.primaryText
    }

    private func styleNextButton() {
        nextButton?.applyBloomaPrimaryButton(theme: dataController.theme)
        nextButton?.layer.cornerRadius = 18
    }

    // MARK: - Animations

    private func prepareForAnimation() {
        // Header
        backButton?.alpha = 0
        backButtonLeadingConstraint?.constant = -100
        titleLabel?.alpha = 0
        titleBottomConstraint?.constant = -100
        subTitleLabel?.alpha = 0
        subTitleLabel?.transform = CGAffineTransform(translationX: 0, y: 20)

        // Form content — hidden so they can stagger back in on both first entry and return
        allFormElements().forEach {
            $0.alpha = 0
            $0.transform = CGAffineTransform(translationX: 0, y: 20)
        }

        view.layoutIfNeeded()
    }

    func animateIn() {
        isAnimatingIn = true
        nextButton?.isUserInteractionEnabled = true

        // Back button — snappy slide in from left
        UIViewPropertyAnimator(duration: 0.45, controlPoint1: CGPoint(x: 0.34, y: 1.56), controlPoint2: CGPoint(x: 0.64, y: 1.0)) {
            self.backButton?.alpha = 1
            self.backButtonLeadingConstraint?.constant = 16
            self.view.layoutIfNeeded()
        }.startAnimation(afterDelay: 0.05)

        // Title — overshoots then settles
        UIViewPropertyAnimator(duration: 0.55, controlPoint1: CGPoint(x: 0.34, y: 1.56), controlPoint2: CGPoint(x: 0.64, y: 1.0)) {
            self.titleLabel?.alpha = 1
            self.titleBottomConstraint?.constant = 40
            self.view.layoutIfNeeded()
        }.startAnimation(afterDelay: 0.08)

        // Subtitle — smooth ease out
        UIViewPropertyAnimator(duration: 0.45, controlPoint1: CGPoint(x: 0.25, y: 0.46), controlPoint2: CGPoint(x: 0.45, y: 1.0)) {
            self.subTitleLabel?.alpha     = 1
            self.subTitleLabel?.transform = .identity
        }.startAnimation(afterDelay: 0.15)

        // Form content staggers in
        let elements = allFormElements()
        elements.enumerated().forEach { index, view in
            UIView.animate(
                withDuration: 0.45, delay: 0.20 + Double(index) * 0.07,
                usingSpringWithDamping: 0.74, initialSpringVelocity: 0.3,
                options: .curveEaseOut
            ) {
                view.alpha = 1
                view.transform = .identity
            }
        }

        let totalDuration = 0.20 + Double(elements.count) * 0.07 + 0.45
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDuration) {
            self.isAnimatingIn = false
            self.isReturningFromNext = false  // ✅ so the next forward→back cycle works
            print("[PregnancyVC] animateIn — complete")
        }
    }

    private func allFormElements() -> [UIView] {
        return ([lmpButton, orLabel, eddButton,
                 pickerContainerView, resultPillView] as [UIView?])
            .compactMap { $0 }
    }

    func animateOut(completion: @escaping () -> Void) {
        print("[PregnancyVC] animateOut — start")

        // Title and subtitle fade out — back button NOT touched (MedicalCondVC has it too)
        UIViewPropertyAnimator(duration: 0.18, controlPoint1: CGPoint(x: 0.55, y: 0.0), controlPoint2: CGPoint(x: 1.0, y: 0.45)) {
            self.titleLabel?.alpha               = 0
            self.titleBottomConstraint?.constant = -100
            self.subTitleLabel?.alpha            = 0
            self.view.layoutIfNeeded()
        }.startAnimation()

        // Content elements stagger out
        let elements: [UIView?] = [self.lmpButton, self.orLabel, self.eddButton,
                                   self.pickerContainerView, self.resultPillView]
        elements.enumerated().forEach { index, view in
            guard let view else { return }
            UIView.animate(
                withDuration: 0.18, delay: Double(index) * 0.025,
                options: .curveEaseIn
            ) {
                view.alpha     = 0
                view.transform = CGAffineTransform(translationX: 0, y: -16)
            }
        }

        // Container morphs 0 → -120, nextButton 67 → 187
        let containerAnim = UIViewPropertyAnimator(duration: 0.52, controlPoint1: CGPoint(x: 0.55, y: 0.0), controlPoint2: CGPoint(x: 0.85, y: 0.45)) {
            self.containerBottomConstraint?.constant = -120
            self.nextButtonConstraint?.constant      = 187
            self.view.layoutIfNeeded()
        }
        containerAnim.addCompletion { _ in
            print("[PregnancyVC] animateOut — complete")
            completion()
        }
        containerAnim.startAnimation(afterDelay: 0.08)
    }

    // MARK: - IBActions

    @IBAction func backTapped(_ sender: UIButton) {
        print("[PregnancyVC] backTapped")
        backButton?.isUserInteractionEnabled = false

        let elementsToFade: [UIView?] = [
            backButton, titleLabel, subTitleLabel,
            lmpButton, orLabel, eddButton,
            pickerContainerView, resultPillView
        ]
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
            if let ageVC = self.presentingViewController as? AgeViewController {
                ageVC.containerBottomConstraint?.constant = -85.33
                ageVC.nextButtonConstraint?.constant      = 152.33
                ageVC.view.layoutIfNeeded()
            }

            self.containerBottomConstraint?.constant   = -85.33
            self.nextButtonConstraint?.constant        = 152.33
            self.backButtonLeadingConstraint?.constant = -100

            UIView.animate(
                withDuration: 0.62, delay: 0,
                usingSpringWithDamping: 0.72, initialSpringVelocity: 0.5,
                options: .curveEaseOut
            ) {
                self.view.layoutIfNeeded()
            } completion: { _ in
                if let ageVC = self.presentingViewController as? AgeViewController {
                    ageVC.isReturningFromNext = true
                }
                self.dismiss(animated: false) {
                    guard let ageVC = self.presentingViewController as? AgeViewController else { return }
                    ageVC.animateIn()
                }
            }
        }
    }

    @IBAction func lmpTapped(_ sender: UIButton) {
        guard selectedMode != .lmp else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        selectedMode = .lmp
    }

    @IBAction func eddTapped(_ sender: UIButton) {
        guard selectedMode != .edd else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        selectedMode = .edd
    }

    @IBAction func nextTapped(_ sender: UIButton) {
        savePregnancyDates()
        // Persist step 1 so a crash/kill here can resume at MedicalCond
        dataController.saveOnboardingStep(1)
        nextButton?.isUserInteractionEnabled = false
        animateOut {
            let storyboard = UIStoryboard(name: "Personalisation", bundle: nil)
            let medVC = storyboard.instantiateViewController(withIdentifier: "MedicalCondVC") as! MedicalCondViewController
            medVC.dataController = self.dataController
            medVC.modalPresentationStyle = .fullScreen
            medVC.modalTransitionStyle   = .crossDissolve
            self.present(medVC, animated: false)
        }
    }

    @IBAction func backTouchDown(_ sender: UIButton)  { press(sender, down: true,  s: 3) }
    @IBAction func backTouchUp(_ sender: UIButton)    { press(sender, down: false, s: 3) }
    @IBAction func lmpTouchDown(_ sender: UIButton)   { press(sender, down: true,  s: 4) }
    @IBAction func lmpTouchUp(_ sender: UIButton)     { press(sender, down: false, s: 4) }
    @IBAction func eddTouchDown(_ sender: UIButton)   { press(sender, down: true,  s: 4) }
    @IBAction func eddTouchUp(_ sender: UIButton)     { press(sender, down: false, s: 4) }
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

// MARK: - UIPickerViewDataSource & Delegate

extension PregnancyDatesViewController: UIPickerViewDataSource, UIPickerViewDelegate {

    func numberOfComponents(in pickerView: UIPickerView) -> Int { 3 }

    func pickerView(_ pickerView: UIPickerView,
                    numberOfRowsInComponent component: Int) -> Int {
        switch component {
        case 0: return allDays.count
        case 1: return allMonths.count
        case 2: return allYears.count
        default: return 0
        }
    }

    func pickerView(_ pickerView: UIPickerView,
                    rowHeightForComponent component: Int) -> CGFloat { 44 }

    func pickerView(_ pickerView: UIPickerView,
                    widthForComponent component: Int) -> CGFloat {
        let w = pickerView.bounds.width
        switch component {
        case 0: return w * 0.20
        case 1: return w * 0.42
        case 2: return w * 0.38
        default: return 0
        }
    }

    func pickerView(_ pickerView: UIPickerView,
                    viewForRow row: Int,
                    forComponent component: Int,
                    reusing view: UIView?) -> UIView {

        let selectedRow = pickerView.selectedRow(inComponent: component)
        let isSelected  = row == selectedRow

        let enabled: Bool
        switch component {
        case 0: enabled = isDayRowEnabled(row)
        case 1: enabled = isMonthRowEnabled(row)
        case 2: enabled = isYearRowEnabled(row)
        default: enabled = true
        }

        var text = ""
        switch component {
        case 0: text = String(format: "%02d", allDays[row])
        case 1: text = monthNames[allMonths[row] - 1]
        case 2: text = "\(allYears[row])"
        default: break
        }

        let label = (view as? UILabel) ?? UILabel()
        label.text          = text
        label.textAlignment = .center
        let theme = dataController.theme

        if !enabled {
            label.font      = BloomaType.subtitle
            label.textColor = theme.tertiaryText.withAlphaComponent(0.45)
        } else if isSelected {
            label.font      = BloomaType.sheetTitle
            label.textColor = theme.primaryText
        } else {
            label.font      = BloomaType.body
            label.textColor = theme.tertiaryText
        }

        return label
    }

    func pickerView(_ pickerView: UIPickerView,
                    didSelectRow row: Int,
                    inComponent component: Int) {

        switch component {
        case 0:
            selDay = allDays[row]
        case 1:
            selMonth = allMonths[row]
            let maxDay = daysInMonth(month: selMonth, year: selYear)
            if selDay > maxDay {
                selDay = maxDay
                pickerView.selectRow(allDays.firstIndex(of: selDay) ?? 0,
                                     inComponent: 0, animated: true)
            }
        case 2:
            selYear = allYears[row]
            let maxDay = daysInMonth(month: selMonth, year: selYear)
            if selDay > maxDay {
                selDay = maxDay
                pickerView.selectRow(allDays.firstIndex(of: selDay) ?? 0,
                                     inComponent: 0, animated: true)
            }
        default: break
        }

        if let date = selectedDate, (date < minDate || date > maxDate) {
            let clamped = min(max(date, minDate), maxDate)
            let cc = Calendar.current.dateComponents([.day, .month, .year], from: clamped)
            selDay = cc.day!; selMonth = cc.month!; selYear = cc.year!
            scrollPickerToSelection(animated: true)
            return
        }

        pickerView.reloadAllComponents()
        recalculate()
    }
}
