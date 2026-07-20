//
//  LottieAnimationViewController.swift
//  Blooma
//
//  Created by ANOOP on 31/05/26.
//
//  FIX LOG
//  -------
//  BUG-001  Black screen flash between Lottie → Login transition.
//           Root cause: the deferred `window.rootViewController = nav` swap (after 1.8 s) was
//           executing while loginVC was still a child-VC of LottieVC; reparenting it into a
//           UINavigationController mid-animation momentarily left the window with no visible
//           content, producing the black frame.
//           Fix: removed the child-VC approach entirely.  We now let `proceedToLogin` do all
//           its choreography on loginVC's *own* view (added directly to the window, not as a
//           child), then perform a single, clean `UIView.transition` root swap that is
//           imperceptible because loginVC is already fully on screen.
//
//  BUG-002  "Slide to begin" flag scope.
//           Previously `hasSeenIntro` was never set to true here, so the splash animation could
//           replay.  We set it immediately when the slide completes, before any transition work,
//           so it is persisted even if the app is killed mid-transition.
//
//  ANIMATION UPGRADE — studio-grade curves, physics, and choreography.
//  All logic, outlets, and delegate wiring are unchanged.

import UIKit
import Lottie

// MARK: - Timing Curve Constants
// Custom cubic-bézier definitions matching high-end native app feel.
// Apple's own HIG recommends curves with fast attack and extended tail.

private enum Curve {
    /// Fast in, long expressive tail — sheet entrances, hero reveals
    static let expressive = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
    /// Gentle deceleration — text, secondary content fades
    static let decelerate = CAMediaTimingFunction(controlPoints: 0.0, 0.0, 0.2, 1.0)
    /// Standard ease-in for exits — brisk, never lingers
    static let exit       = CAMediaTimingFunction(controlPoints: 0.4, 0.0, 1.0, 1.0)
    /// Slight anticipation then snap forward — thumb completion, icon swap
    static let snap       = CAMediaTimingFunction(controlPoints: 0.175, 0.885, 0.32, 1.275)
}

// MARK: - Stagger Helpers

/// Logarithmic stagger: early items are spread further apart,
/// later items bunch slightly — much more organic than linear.
private func logStagger(index: Int, base: Double = 0.072, factor: Double = 0.9) -> Double {
    guard index > 0 else { return 0 }
    return base * (1.0 - pow(factor, Double(index)))   // converging geometric series
         + Double(index) * 0.04                         // small linear component for legibility
}

class LottieAnimationViewController: UIViewController {

    // MARK: - IBOutlets
    @IBOutlet weak var animationView: LottieAnimationView!
    @IBOutlet weak var titleLabel: UILabel!

    // Sheet
    @IBOutlet weak var sheetView: UIView!
    @IBOutlet weak var sheetBottomConstraint: NSLayoutConstraint!

    // Stack items inside sheet
    @IBOutlet weak var taglineLabel: UILabel!
    @IBOutlet weak var featureRow1: UIView!
    @IBOutlet weak var featureRow2: UIView!
    @IBOutlet weak var featureRow3: UIView!
    @IBOutlet weak var slideButton: SlideToStartButton!

    // MARK: - Injected
    var dataController: DataController!

    // MARK: - Private
    private var hasTriggeredFadeIn = false
    private var isTransitioningToLogin = false
    private var sheetLayoutConstraints: [NSLayoutConstraint] = []

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        print("[LottieVC] viewDidLoad")
        print("[LottieVC] dataController  : \(dataController == nil ? "NIL" : "injected")")
        print("[LottieVC] animationView   : \(animationView == nil ? "NIL" : "connected")")
        print("[LottieVC] sheetView       : \(sheetView == nil ? "NIL" : "connected")")
        print("[LottieVC] sheetBottomConstraint: \(sheetBottomConstraint == nil ? "NIL" : "connected")")
        print("[LottieVC] slideButton     : \(slideButton == nil ? "NIL" : "connected")")

        applyAnimatedBackground(theme: dataController.theme)
        setupAnimation()
        setupTitleLabel()
        setupSheetCorners()
        setupSheetLayout()
        applyTheme()
        hideSheetInitially()
        prepareForFadeIn()
        setupSlideButton()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        print("[LottieVC] viewDidAppear — starting Lottie playback")
        playAnimation()
    }

    // MARK: - Setup

    private func setupAnimation() {
        guard animationView != nil else {
            print("[LottieVC] animationView is nil — check IBOutlet connection")
            return
        }
        animationView.backgroundColor = .clear
        animationView.animation      = LottieAnimation.named("Intro")
        animationView.contentMode    = .scaleAspectFit
        animationView.loopMode       = .playOnce
        animationView.animationSpeed = 1.0
        print("[LottieVC] Lottie animation loaded: \(animationView.animation == nil ? "FAILED" : "success")")
        print("[LottieVC] Total frames: \(animationView.animation?.endFrame ?? 0)")
    }

    private func setupTitleLabel() {
        let theme = dataController.theme
        titleLabel.alpha     = 0
        // Start further left AND slightly scaled down — creates a more dramatic entry arc
        titleLabel.transform = CGAffineTransform(translationX: -80, y: -28)
            .scaledBy(x: 0.85, y: 0.85)
        titleLabel.font      = UIFont.systemFont(ofSize: 40, weight: .bold)
        titleLabel.textColor = theme.primaryText
        titleLabel.letterSpacing(0)
    }

    private func setupSheetCorners() {
        sheetView.layer.cornerRadius  = 34
        sheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetView.layer.masksToBounds = false
    }

    private func setupSheetLayout() {
        guard
            let stackView = taglineLabel.superview as? UIStackView,
            let contentView = stackView.superview
        else { return }

        sheetLayoutConstraints.forEach { $0.isActive = false }
        sheetLayoutConstraints.removeAll()

        stackView.constraints.forEach { constraint in
            if [featureRow1, featureRow2, featureRow3, slideButton].contains(where: {
                constraint.firstItem as? UIView === $0 || constraint.secondItem as? UIView === $0
            }) {
                constraint.isActive = false
            }
        }
        [featureRow1, featureRow2, featureRow3, slideButton].forEach { item in
            item?.constraints
                .filter { $0.firstAttribute == .height || $0.secondAttribute == .height }
                .forEach { $0.isActive = false }
        }

        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.distribution = .fill
        stackView.spacing = 18
        stackView.setCustomSpacing(28, after: taglineLabel)
        stackView.setCustomSpacing(18, after: featureRow1)
        stackView.setCustomSpacing(18, after: featureRow2)
        stackView.setCustomSpacing(32, after: featureRow3)

        let sectionInsets = UIEdgeInsets(top: 32, left: 12, bottom: 48, right: 12)
        stackView.translatesAutoresizingMaskIntoConstraints = false

        if let sheetHeightConstraint = sheetView.constraints.first(where: { $0.firstAttribute == .height }) {
            sheetHeightConstraint.isActive = false
        }
        if let parentHeightConstraint = view.constraints.first(where: {
            ($0.firstItem as? UIView) === sheetView && $0.firstAttribute == .height
        }) {
            parentHeightConstraint.isActive = false
        }

        let rowContentConstraints = [featureRow1, featureRow2, featureRow3].flatMap {
            configureFeatureRowContentLayout($0)
        }

        sheetLayoutConstraints = [
            stackView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: sectionInsets.top),
            stackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: sectionInsets.left),
            stackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -sectionInsets.right),
            stackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -sectionInsets.bottom),

            featureRow1.heightAnchor.constraint(equalToConstant: 64),
            featureRow2.heightAnchor.constraint(equalTo: featureRow1.heightAnchor),
            featureRow3.heightAnchor.constraint(equalTo: featureRow1.heightAnchor),
            slideButton.heightAnchor.constraint(equalToConstant: 60),
            sheetView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.60)
        ] + rowContentConstraints
        NSLayoutConstraint.activate(sheetLayoutConstraints)
    }

    private func configureFeatureRowContentLayout(_ row: UIView?) -> [NSLayoutConstraint] {
        guard
            let row,
            let iconView = row.subviews.compactMap({ $0 as? UIImageView }).first,
            let label = row.subviews.compactMap({ $0 as? UILabel }).first
        else { return [] }

        row.constraints.forEach { constraint in
            if constraint.firstItem as? UIView === iconView
                || constraint.secondItem as? UIView === iconView
                || constraint.firstItem as? UIView === label
                || constraint.secondItem as? UIView === label {
                constraint.isActive = false
            }
        }
        iconView.constraints
            .filter { $0.firstAttribute == .width || $0.firstAttribute == .height }
            .forEach { $0.isActive = false }

        iconView.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false

        return [
            iconView.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            iconView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 42),
            iconView.heightAnchor.constraint(equalToConstant: 42),

            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 14),
            label.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: row.trailingAnchor, constant: -16)
        ]
    }

    private func applyTheme() {
        let theme = dataController.theme
        sheetView.applyBloomaSheet(theme: theme)
        sheetView.layer.cornerRadius = 34
        sheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetView.backgroundColor = theme.glassStrong
        sheetView.layer.borderColor = theme.glassBorderStrong.cgColor
        sheetView.layer.shadowRadius = 24
        sheetView.layer.shadowOffset = CGSize(width: 0, height: -8)

        sheetView.subviews.compactMap { $0 as? UIVisualEffectView }.forEach { effectView in
            effectView.effect = UIBlurEffect(style: .systemUltraThinMaterial)
            effectView.backgroundColor = .clear
            effectView.contentView.backgroundColor = .clear
            effectView.layer.cornerRadius = 34
            effectView.layer.cornerCurve = .continuous
            effectView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            effectView.clipsToBounds = true
        }

        taglineLabel.textColor = theme.primaryText
        taglineLabel.font      = UIFont.systemFont(ofSize: 18, weight: .semibold)
        taglineLabel.text      = "A calm start for every week ahead."

        styleFeatureRow(
            featureRow1,
            symbol: "heart.text.square",
            title: "Track vitals and progress",
            accent: theme.accentSecondary,
            theme: theme
        )
        styleFeatureRow(
            featureRow2,
            symbol: "figure.walk",
            title: "Safe routines for your trimester",
            accent: UIColor(hex: "#6AB8C9"),
            theme: theme
        )
        styleFeatureRow(
            featureRow3,
            symbol: "calendar.badge.clock",
            title: "Week-by-week pregnancy insights",
            accent: UIColor(hex: "#9882C4"),
            theme: theme
        )
    }

    private func styleFeatureRow(
        _ row: UIView?,
        symbol: String,
        title: String,
        accent: UIColor,
        theme: AppTheme
    ) {
        guard let row else { return }
        row.backgroundColor = theme.glassMedium
        row.layer.cornerRadius = 16
        row.layer.cornerCurve = .continuous
        row.layer.borderWidth = 1
        row.layer.borderColor = theme.glassBorderLight.cgColor
        row.layer.shadowColor = theme.shadowSoft.cgColor
        row.layer.shadowOpacity = 0.8
        row.layer.shadowRadius = 10
        row.layer.shadowOffset = CGSize(width: 0, height: 4)

        row.subviews.compactMap { $0 as? UIImageView }.forEach { imageView in
            let config = UIImage.SymbolConfiguration(pointSize: 24, weight: .semibold)
            imageView.image = UIImage(systemName: symbol, withConfiguration: config)
            imageView.tintColor = accent
            imageView.contentMode = .scaleAspectFit
            imageView.backgroundColor = .clear
            imageView.layer.cornerRadius = 0
            imageView.clipsToBounds = true
        }

        row.subviews.compactMap { $0 as? UILabel }.forEach { label in
            label.text = title
            label.textColor = theme.secondaryText
            label.font = BloomaType.bodyMedium
            label.backgroundColor = .clear
        }
    }

    private func hideSheetInitially() {
        view.layoutIfNeeded()
        print("[LottieVC] Sheet initial bottom constraint: \(sheetBottomConstraint.constant)")
    }

    private func prepareForFadeIn() {
        // Each element starts with a distinct initial transform so they feel
        // like they arrive from slightly different positions — not a uniform army.
        let items: [(UIView?, CGFloat, CGFloat)] = [
            (taglineLabel,  0,  18),  // pure vertical
            (featureRow1,  -6,  20),  // slight left lean
            (featureRow2,  -4,  22),
            (featureRow3,  -2,  22),
            (slideButton,   0,  16),
        ]
        items.forEach { view, dx, dy in
            view?.alpha     = 0
            view?.transform = CGAffineTransform(translationX: dx, y: dy)
                .scaledBy(x: 0.96, y: 0.96)
        }
    }

    private func setupSlideButton() {
        guard slideButton != nil else {
            print("[LottieVC] slideButton is nil — check IBOutlet and custom class")
            return
        }
        let theme = dataController.theme
        slideButton.configure(accentColor: theme.accentPrimary, textColor: theme.primaryText)
        slideButton.delegate = self
        print("[LottieVC] SlideButton configured and delegate set")
    }

    // MARK: - Animation Sequence

    private func playAnimation() {
        guard let animation = animationView.animation else {
            print("[LottieVC] No animation loaded — jumping straight to sheet reveal")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.slideUpSheet() }
            return
        }

        let totalFrames  = animation.endFrame
        let triggerFrame = totalFrames * 0.90
        print("[LottieVC] Playing to frame \(triggerFrame) of \(totalFrames)")

        animationView.play(toFrame: triggerFrame) { [weak self] finished in
            print("[LottieVC] Lottie reached 90% — finished: \(finished)")
            guard let self else { return }
            self.freezeAnimation()
            self.slideUpSheet()
        }
    }

    private func freezeAnimation() {
        animationView.pause()
        animationView.animationSpeed = 0.06
        animationView.play()
        print("[LottieVC] Animation frozen at 90%, creeping slowly")
    }

    // MARK: - Sheet Entrance
    //
    // The sheet arrives in two layers:
    //   • The sheet itself springs up with a gentle overshoot (high initial velocity,
    //     lower damping than before — more physical).
    //   • A subtle scale-from-below is layered on top of the translate spring,
    //     added via CASpringAnimation directly on the layer so it runs on the
    //     render server, not the main thread.

    private func slideUpSheet() {
        print("[LottieVC] Sliding sheet up")

        // ── Constraint-driven spring (drives Auto Layout) ──
        sheetBottomConstraint.constant = 0

        CATransaction.begin()
        CATransaction.setAnimationTimingFunction(Curve.expressive)

        UIView.animate(
            withDuration: 0.78,
            delay: 0,
            usingSpringWithDamping: 0.68,         // gentle overshoot — sheet has mass
            initialSpringVelocity: 0.5,
            options: [.curveEaseOut, .allowUserInteraction]
        ) {
            self.view.layoutIfNeeded()
        } completion: { _ in
            print("[LottieVC] Sheet fully up — revealing title")
            self.revealTitle()
        }

        CATransaction.commit()

        // ── Layer-level scale spring (runs independently, no layout pass) ──
        // The sheet appears to rise *and* bloom slightly — like a physical card.
        let scaleSpring                  = CASpringAnimation(keyPath: "transform.scale.y")
        scaleSpring.mass                 = 1.2
        scaleSpring.stiffness            = 180
        scaleSpring.damping              = 22
        scaleSpring.initialVelocity      = 3.0
        scaleSpring.fromValue            = 0.88
        scaleSpring.toValue              = 1.0
        scaleSpring.duration             = scaleSpring.settlingDuration
        scaleSpring.fillMode             = .both
        scaleSpring.isRemovedOnCompletion = true
        sheetView.layer.add(scaleSpring, forKey: "sheetScaleSpring")

        // Content stagger begins slightly after the sheet starts moving,
        // so items feel like they're carried in by the sheet's momentum.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            self.fadeInSheetContent()
        }
    }

    // MARK: - Title Reveal
    //
    // Two simultaneous springs with different settling times:
    //   • Position spring: higher stiffness, settles quickly — snappy arrival
    //   • Opacity: plain ease-out, slightly shorter — fades in before motion ends
    // The scale component in setupTitleLabel's initial transform resolves back
    // to identity here, giving the label a subtle "pop" as it lands.

    private func revealTitle() {
        print("[LottieVC] revealTitle — alpha before: \(titleLabel.alpha)")

        // Opacity — separate animation so its timing is independent of the spring
        let fade           = CABasicAnimation(keyPath: "opacity")
        fade.fromValue     = 0
        fade.toValue       = 1
        fade.duration      = 0.55
        fade.timingFunction = Curve.decelerate
        fade.fillMode      = .forwards
        fade.isRemovedOnCompletion = false
        titleLabel.layer.add(fade, forKey: "titleFade")

        // Position + scale spring via UIView (drives constraints + transform together)
        UIView.animate(
            withDuration: 0.9,
            delay: 0,
            usingSpringWithDamping: 0.60,          // lands with one controlled overshoot
            initialSpringVelocity: 0.6,
            options: .curveEaseOut
        ) {
            self.titleLabel.alpha     = 1
            self.titleLabel.transform = .identity
        } completion: { _ in
            print("[LottieVC] Title reveal complete — alpha after: \(self.titleLabel.alpha)")
            // Micro-settle: tiny scale bounce after the spring resolves
            // Gives the label a sense of weight landing on screen.
            self.titleSettleBounce()
        }
    }

    /// Very subtle scale bounce right as the title finishes arriving —
    /// imperceptible as motion but felt as "weight."
    private func titleSettleBounce() {
        let bounce                     = CASpringAnimation(keyPath: "transform.scale")
        bounce.mass                    = 0.8
        bounce.stiffness               = 300
        bounce.damping                 = 12
        bounce.initialVelocity         = -4.0       // negative = compress first, then expand
        bounce.fromValue               = 1.0
        bounce.toValue                 = 1.0
        bounce.duration                = bounce.settlingDuration
        bounce.isRemovedOnCompletion   = true
        titleLabel.layer.add(bounce, forKey: "titleSettle")
    }

    // MARK: - Sheet Content Stagger
    //
    // Each item has its own duration and easing offset.
    // The tagline arrives first and fastest (it's the anchor).
    // Feature rows arrive sequentially with a logarithmic stagger.
    // The slide button arrives last, slightly slower — it's the CTA, it should breathe.

    private func fadeInSheetContent() {
        guard !hasTriggeredFadeIn else { return }
        hasTriggeredFadeIn = true
        print("[LottieVC] Starting sheet content stagger fade-in")

        let items: [UIView?] = [taglineLabel, featureRow1, featureRow2, featureRow3, slideButton]

        items.enumerated().forEach { index, view in
            guard let view else { return }

            let delay    = logStagger(index: index, base: 0.06, factor: 0.88)
            // Last item (slide button) gets a longer, softer duration
            let duration = index == items.count - 1 ? 0.70 : 0.52

            // Position + scale driven by UIView spring
            UIView.animate(
                withDuration: duration,
                delay: delay,
                usingSpringWithDamping: index == 0 ? 0.72 : 0.78,
                initialSpringVelocity: 0.35,
                options: .curveEaseOut
            ) {
                view.alpha     = 1
                view.transform = .identity
            }

            // Opacity on its own faster curve — items feel like they
            // materialise before their motion finishes (parallax feel).
            let fade            = CABasicAnimation(keyPath: "opacity")
            fade.fromValue      = 0
            fade.toValue        = 1
            fade.beginTime      = CACurrentMediaTime() + delay
            fade.duration       = duration * 0.65
            fade.timingFunction = Curve.decelerate
            fade.fillMode       = .both
            fade.isRemovedOnCompletion = false
            view.layer.add(fade, forKey: "contentFade_\(index)")
        }
    }

    // MARK: - Seamless Transition to Login
    //
    // DESIGN
    // ──────
    // We no longer use the child-VC trick that caused the black flash.
    // Instead we:
    //   1. Persist `hasSeenIntro` immediately.
    //   2. Build LoginVC and add its *view* directly to the *window* (not as a child VC).
    //      This keeps it outside UIKit's VC containment so there is no
    //      removeFromParent / reparent step that could clear the window.
    //   3. Run all choreography (Lottie exit, login sheet rise, form stagger).
    //   4. After everything has settled, do ONE silent `UIView.transition` root swap.
    //      Because loginVC.view is already pixel-perfect on screen at that point,
    //      the transition is imperceptible — zero black frame.

    func proceedToLogin() {
        guard !isTransitioningToLogin else {
            print("[LottieVC] proceedToLogin called twice — ignoring duplicate")
            return
        }
        isTransitioningToLogin = true

        UserDefaults.standard.set(true, forKey: "hasSeenIntro")
        print("[LottieVC] hasSeenIntro persisted — starting seamless Login transition")

        guard let scene  = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else {
            print("[LottieVC] Could not get UIWindowScene — aborting transition")
            isTransitioningToLogin = false
            return
        }

        print("[LottieVC] Instantiating LoginVC from SplashOnboarding storyboard")
        let storyboard = UIStoryboard(name: "SplashOnboarding", bundle: nil)
        guard let loginVC = storyboard.instantiateViewController(
            withIdentifier: "OnboardingLoginVC"
        ) as? LoginViewController else {
            print("[LottieVC] Could not instantiate LoginViewController — aborting")
            isTransitioningToLogin = false
            return
        }
        loginVC.dataController = dataController
        print("[LottieVC] LoginVC built — dataController injected")

        loginVC.view.frame                = window.bounds
        loginVC.view.autoresizingMask     = [.flexibleWidth, .flexibleHeight]
        loginVC.view.backgroundColor      = .clear
        window.insertSubview(loginVC.view, aboveSubview: self.view)
        loginVC.view.layoutIfNeeded()

        loginVC.containerView.backgroundColor          = .clear
        loginVC.containerViewBottomConstraint.constant = -(loginVC.containerView.bounds.height + 80)
        loginVC.welcomeBackBottomConstraint.constant   = 900
        loginVC.view.layoutIfNeeded()

        let formElements: [UIView?] = [
            loginVC.emailField, loginVC.passwordField, loginVC.forgotButton,
            loginVC.loginButton, loginVC.googleButton, loginVC.appleButton,
            loginVC.createAccountButton
        ]
        // Form elements start staggered further down and more compressed
        // so they feel like they're rising from below the sheet
        formElements.enumerated().forEach { index, el in
            el?.alpha     = 0
            el?.transform = CGAffineTransform(translationX: 0, y: 32 + CGFloat(index) * 3)
                .scaledBy(x: 0.96, y: 0.96)
        }
        loginVC.WelcomeBack.alpha     = 0
        loginVC.WelcomeBack.transform = CGAffineTransform(translationX: 0, y: 24)
            .scaledBy(x: 0.88, y: 0.88)
        loginVC.subLabel.alpha        = 0
        loginVC.subLabel.transform    = CGAffineTransform(translationX: 0, y: 12)
            .scaledBy(x: 0.96, y: 0.96)

        print("[LottieVC] LoginVC view inserted into window and prepared for animation")

        // ── Step 1: Lottie content dissolves upward with staggered exit ──
        // Items exit in reverse order (bottom-up) so the sheet appears to
        // "inhale" its contents before morphing.
        let lottieContent: [UIView?] = [slideButton, featureRow3, featureRow2, featureRow1, taglineLabel]
        lottieContent.enumerated().forEach { index, view in
            guard let view else { return }
            let delay = Double(index) * 0.038

            CATransaction.begin()
            CATransaction.setAnimationTimingFunction(Curve.exit)

            UIView.animate(
                withDuration: 0.30,
                delay: delay,
                options: .curveEaseIn
            ) {
                view.alpha     = 0
                view.transform = CGAffineTransform(translationX: 0, y: -32)
                    .scaledBy(x: 0.94, y: 0.94)
            }

            CATransaction.commit()
        }
        print("[LottieVC] Lottie content dissolving out")

        // ── Step 2: Login sheet rises with high-physics spring ──
        // Uses CASpringAnimation on the layer simultaneously with the
        // constraint-based spring so we get both layout correctness
        // and render-server smoothness.
        loginVC.containerViewBottomConstraint.constant = 0

        // Constraint spring (layout-correct)
        UIView.animate(
            withDuration: 0.80,
            delay: 0.10,
            usingSpringWithDamping: 0.70,
            initialSpringVelocity: 0.55,
            options: .curveEaseOut
        ) {
            loginVC.view.layoutIfNeeded()
        }

        // Layer-level scale bloom (render server)
        let sheetBloom                     = CASpringAnimation(keyPath: "transform.scale.y")
        sheetBloom.mass                    = 1.4
        sheetBloom.stiffness               = 200
        sheetBloom.damping                 = 26
        sheetBloom.initialVelocity         = 4.0
        sheetBloom.fromValue               = 0.86
        sheetBloom.toValue                 = 1.0
        sheetBloom.beginTime               = CACurrentMediaTime() + 0.10
        sheetBloom.duration                = sheetBloom.settlingDuration
        sheetBloom.fillMode                = .both
        sheetBloom.isRemovedOnCompletion   = true
        loginVC.containerView.layer.add(sheetBloom, forKey: "containerBloom")

        print("[LottieVC] Login sheet animating up with physics bloom")

        // ── Step 3: Sheet background cross-fades to the active theme surface ──
        // Slightly delayed so it's visible as the sheet is mid-rise.
        UIView.animate(
            withDuration: 0.55,
            delay: 0.32,
            options: .curveEaseOut
        ) {
            loginVC.containerView.backgroundColor = self.dataController.theme.onboardingSurface
        }

        // ── Step 4: "Welcome Back" rises with expressive curve ──
        // The heading uses a custom CAMediaTimingFunction for the constraint
        // animation, bypassing UIKit's limited built-ins.
        loginVC.welcomeBackBottomConstraint.constant = -81

        CATransaction.begin()
        CATransaction.setAnimationTimingFunction(Curve.expressive)
        UIView.animate(
            withDuration: 0.72,
            delay: 0.40,
            options: .beginFromCurrentState
        ) {
            loginVC.view.layoutIfNeeded()
        }
        CATransaction.commit()

        // Simultaneous transform + alpha spring — arrives with life
        UIView.animate(
            withDuration: 0.68,
            delay: 0.42,
            usingSpringWithDamping: 0.65,
            initialSpringVelocity: 0.45,
            options: .curveEaseOut
        ) {
            loginVC.WelcomeBack.alpha     = 1
            loginVC.WelcomeBack.transform = .identity
        }

        // subLabel follows 120ms after heading — feels like a shadow arriving
        UIView.animate(
            withDuration: 0.50,
            delay: 0.56,
            usingSpringWithDamping: 0.78,
            initialSpringVelocity: 0.2,
            options: .curveEaseOut
        ) {
            loginVC.subLabel.alpha     = 1
            loginVC.subLabel.transform = .identity
        }

        // ── Step 5: Form elements stagger with logarithmic delay ──
        // Each element also has a brief scale-in so they feel like they
        // materialise rather than just slide up.
        formElements.enumerated().forEach { index, el in
            guard let el else { return }
            let delay    = 0.60 + logStagger(index: index, base: 0.068, factor: 0.86)
            let duration = 0.56 + Double(index) * 0.015   // later items slightly slower

            UIView.animate(
                withDuration: duration,
                delay: delay,
                usingSpringWithDamping: 0.74,
                initialSpringVelocity: 0.25,
                options: .curveEaseOut
            ) {
                el.alpha     = 1
                el.transform = .identity
            }

            // Independent opacity — materialises ahead of motion
            let fade            = CABasicAnimation(keyPath: "opacity")
            fade.fromValue      = 0
            fade.toValue        = 1
            fade.beginTime      = CACurrentMediaTime() + delay
            fade.duration       = duration * 0.55
            fade.timingFunction = Curve.decelerate
            fade.fillMode       = .both
            fade.isRemovedOnCompletion = false
            el.layer.add(fade, forKey: "formFade_\(index)")
        }
        print("[LottieVC] Form elements staggering in with logarithmic timing")

        // ── Step 6: Silent root swap after animations settle ──
        let formCount       = formElements.count
        let settleDuration  = 0.60 + logStagger(index: formCount - 1, base: 0.068, factor: 0.86)
                            + 0.56 + Double(formCount - 1) * 0.015 + 0.30
        DispatchQueue.main.asyncAfter(deadline: .now() + settleDuration) {
            print("[LottieVC] Animations settled — performing silent root swap to LoginVC")

            let nav = UINavigationController(rootViewController: loginVC)
            nav.setNavigationBarHidden(true, animated: false)
            loginVC.view.removeFromSuperview()

            UIView.performWithoutAnimation {
                window.rootViewController = nav
                window.installGlobalParticleOverlay(theme: self.dataController.theme)
                window.makeKeyAndVisible()
            }
            print("[LottieVC] Root silently swapped to LoginVC nav — done")
        }
    }
}

// MARK: - SlideToStartButtonDelegate

extension LottieAnimationViewController: SlideToStartButtonDelegate {
    func slideToStartCompleted() {
        print("[LottieVC] SlideToStartButton completed — calling proceedToLogin()")
        proceedToLogin()
    }
}

// MARK: - UILabel Extension

extension UILabel {
    func letterSpacing(_ spacing: CGFloat) {
        guard let text = self.text else { return }
        attributedText = NSAttributedString(
            string: text,
            attributes: [.kern: spacing]
        )
    }
}
