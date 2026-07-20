//
//  AnimViewController.swift
//  Blooma
//
//  Refined — studio-quality animation pass
//

import UIKit
import Lottie

// MARK: - Easing helpers

private extension CAMediaTimingFunction {
    /// Apple "expressive" feel — fast out, gentle settle
    static let expressive = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
    /// Smooth deceleration
    static let decelerate  = CAMediaTimingFunction(controlPoints: 0.0,  0.0, 0.2, 1.0)
    /// Anticipate + overshoot (material-style)
    static let anticipate  = CAMediaTimingFunction(controlPoints: 0.4,  0.0, 0.6, 1.2)
    /// Subtle ease-in for exits
    static let exitAccel   = CAMediaTimingFunction(controlPoints: 0.4,  0.0, 1.0, 1.0)
}

// MARK: - UIView spring shorthand

private extension UIView {
    /// One-liner for the most common bouncy spring.
    static func springAnimate(
        duration: TimeInterval,
        delay: TimeInterval = 0,
        damping: CGFloat,
        velocity: CGFloat = 0,
        options: UIView.AnimationOptions = [],
        animations: @escaping () -> Void,
        completion: ((Bool) -> Void)? = nil
    ) {
        UIView.animate(
            withDuration: duration, delay: delay,
            usingSpringWithDamping: damping,
            initialSpringVelocity: velocity,
            options: options,
            animations: animations,
            completion: completion
        )
    }
}

// MARK: - AnimViewController

class AnimViewController: UIViewController {

    // MARK: - Outlets
    @IBOutlet weak var lottieAnim: LottieAnimationView!
    @IBOutlet weak var centeredView: UIView!
    @IBOutlet weak var centeredViewBottomContainer: NSLayoutConstraint!
    @IBOutlet weak var centeredViewHeight: NSLayoutConstraint!
    @IBOutlet weak var centeredViewLeading: NSLayoutConstraint!
    @IBOutlet weak var centeredViewTrailing: NSLayoutConstraint!

    // MARK: - Injected
    var dataController: DataController!

    // MARK: - Design tokens
    private let accentPink  = UIColor(hex: "#C96A86")
    private let hardShadow  = UIColor(hex: "#a0506b")
    private let purpleSub   = UIColor(hex: "#9882C4")
    private let tealAccent  = UIColor(hex: "#6AB8C9")
    private let amberAccent = UIColor(hex: "#C9A068")

    // MARK: - Glass views
    private var containerEffectView: UIVisualEffectView!
    private var pillView: UIVisualEffectView!
    private var pillLabel: UILabel!

    // MARK: - Orb state
    private var orbViews: [UIVisualEffectView] = []
    private var displayLink: CADisplayLink?
    private var orbitAngle: CGFloat = 0
    private let orbitRadius: CGFloat = 148
    private let orbSize:     CGFloat = 96

    // Breathing pulse timer
    private var pulseTimer: Timer?

    // MARK: - Haptics
    private let softImpact  = UIImpactFeedbackGenerator(style: .light)
    private let medImpact   = UIImpactFeedbackGenerator(style: .medium)

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        softImpact.prepare()
        medImpact.prepare()
        applyAnimatedBackground(theme: dataController.theme)
        styleCenteredView()
        setupLottie()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        runSequence()
    }

    // MARK: - Initial style

    private func styleCenteredView() {
        centeredView.applyBloomaSheet(theme: dataController.theme)
    }

    private func setupLottie() {
        lottieAnim.animation   = LottieAnimation.named("Gears")
        lottieAnim.loopMode    = .loop
        lottieAnim.contentMode = .scaleAspectFit
        lottieAnim.alpha       = 0
    }

    // MARK: - Master sequence

    private func runSequence() {
        buildRoutineGenerationScreen()
    }

    private func buildRoutineGenerationScreen() {
        centeredView.isHidden = true
        lottieAnim.isHidden = true

        let theme = dataController.theme
        let safe = view.safeAreaLayoutGuide

        let titleLabel = UILabel()
        titleLabel.text = "Building your routine"
        titleLabel.font = BloomaType.screenTitle
        titleLabel.textColor = theme.primaryText
        titleLabel.textAlignment = .left

        let subtitleLabel = UILabel()
        subtitleLabel.text = "Using the details that shape your daily plan."
        subtitleLabel.font = BloomaType.body
        subtitleLabel.textColor = theme.secondaryText
        subtitleLabel.numberOfLines = 0

        let progressTrack = UIView()
        progressTrack.backgroundColor = theme.buttonGlassBackground
        progressTrack.layer.cornerRadius = 4
        progressTrack.layer.cornerCurve = .continuous

        let progressFill = UIView()
        progressFill.backgroundColor = theme.accentSecondary
        progressFill.layer.cornerRadius = 4
        progressFill.layer.cornerCurve = .continuous
        progressFill.translatesAutoresizingMaskIntoConstraints = false
        progressTrack.addSubview(progressFill)

        let progressWidth = progressFill.widthAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            progressFill.leadingAnchor.constraint(equalTo: progressTrack.leadingAnchor),
            progressFill.topAnchor.constraint(equalTo: progressTrack.topAnchor),
            progressFill.bottomAnchor.constraint(equalTo: progressTrack.bottomAnchor),
            progressWidth
        ])

        let statusLabel = UILabel()
        statusLabel.text = "Preparing recommendations..."
        statusLabel.font = BloomaType.bodyMedium
        statusLabel.textColor = theme.secondaryText
        statusLabel.textAlignment = .center

        let inputStack = UIStackView()
        inputStack.axis = .vertical
        inputStack.spacing = 14

        let cards = routineInputCards(theme: theme)
        cards.forEach {
            $0.alpha = 0
            $0.transform = CGAffineTransform(translationX: 0, y: 18)
            inputStack.addArrangedSubview($0)
        }

        let mainStack = UIStackView(arrangedSubviews: [
            titleLabel,
            subtitleLabel,
            progressTrack,
            inputStack,
            statusLabel
        ])
        mainStack.axis = .vertical
        mainStack.spacing = 18
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mainStack)

        NSLayoutConstraint.activate([
            mainStack.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 28),
            mainStack.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -28),
            mainStack.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            progressTrack.heightAnchor.constraint(equalToConstant: 8)
        ])

        view.layoutIfNeeded()

        UIView.animate(withDuration: 0.45, delay: 0.15, options: .curveEaseOut) {
            progressWidth.constant = progressTrack.bounds.width * 0.22
            self.view.layoutIfNeeded()
        }

        cards.enumerated().forEach { index, card in
            UIView.animate(
                withDuration: 0.44,
                delay: 0.30 + Double(index) * 0.22,
                usingSpringWithDamping: 0.82,
                initialSpringVelocity: 0.4,
                options: .curveEaseOut
            ) {
                card.alpha = 1
                card.transform = .identity
                progressWidth.constant = progressTrack.bounds.width * CGFloat(index + 2) / CGFloat(cards.count + 1)
                self.view.layoutIfNeeded()
            } completion: { _ in
                self.softImpact.impactOccurred(intensity: 0.45)
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
            UIView.transition(with: statusLabel, duration: 0.25, options: .transitionCrossDissolve) {
                statusLabel.text = "Routine generated"
                statusLabel.textColor = theme.accentSecondary
            }
            UIView.animate(withDuration: 0.35, delay: 0, options: .curveEaseOut) {
                progressWidth.constant = progressTrack.bounds.width
                self.view.layoutIfNeeded()
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            self.goToMainApp()
        }
    }

    private func routineInputCards(theme: AppTheme) -> [UIView] {
        let profile = dataController.userProfile
        let conditions = profile.medicalConditions.isEmpty
            ? "None"
            : profile.medicalConditions.map { $0.displayName }.joined(separator: ", ")

        let pregnancyText = "Week \(profile.gestationalWeek) + \(profile.gestationalDay) day, \(profile.trimester.displayTitle)"

        let items: [(icon: String, title: String, value: String, color: UIColor)] = [
            ("person", "Age", "\(profile.age) years", accentPink),
            ("calendar", "Pregnancy date", pregnancyText, purpleSub),
            ("cross.case", "Medical condition", conditions, tealAccent),
            ("figure.walk", "Activity level", profile.activityLevel.displayName, amberAccent)
        ]

        return items.map { makeRoutineInputCard(icon: $0.icon, title: $0.title, value: $0.value, color: $0.color, theme: theme) }
    }

    private func makeRoutineInputCard(icon: String, title: String, value: String, color: UIColor, theme: AppTheme) -> UIView {
        let card = UIView()
        card.backgroundColor = theme.onboardingSurface
        card.layer.cornerRadius = 18
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 1
        card.layer.borderColor = theme.glassBorderLight.cgColor
        card.layer.shadowColor = theme.shadowSoft.cgColor
        card.layer.shadowOpacity = 1
        card.layer.shadowOffset = CGSize(width: 0, height: 8)
        card.layer.shadowRadius = 18

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = color
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = BloomaType.caption
        titleLabel.textColor = theme.tertiaryText

        let valueLabel = UILabel()
        valueLabel.text = value
        valueLabel.font = BloomaType.bodyMedium
        valueLabel.textColor = theme.primaryText
        valueLabel.numberOfLines = 2

        let textStack = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        textStack.axis = .vertical
        textStack.spacing = 4

        let row = UIStackView(arrangedSubviews: [iconView, textStack])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 14
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16)
        ])

        return card
    }

    // MARK: - Phase 1: white sheet → bouncy circle

    private func morphToCircle(completion: @escaping () -> Void) {
        let currentFrame = centeredView.frame
        centeredView.translatesAutoresizingMaskIntoConstraints = true
        centeredView.frame = currentFrame

        let size: CGFloat = 104
        let targetFrame = CGRect(
            x: view.center.x - size / 2,
            y: view.center.y - size / 2,
            width: size, height: size
        )

        // Phase 1a: collapse to a rounded rect first (feels intentional, not abrupt)
        UIView.springAnimate(duration: 0.38, delay: 0.06, damping: 0.88, velocity: 0.4) {
            self.centeredView.layer.cornerRadius = 28
            self.centeredView.layer.maskedCorners = [
                .layerMinXMinYCorner, .layerMaxXMinYCorner,
                .layerMinXMaxYCorner, .layerMaxXMaxYCorner
            ]
        }

        // Phase 1b: morph into circle with expressive overshoot
        UIView.springAnimate(
            duration: 0.70, delay: 0.22,
            damping: 0.52, velocity: 0.55,
            options: .curveEaseOut
        ) {
            self.centeredView.frame              = targetFrame
            self.centeredView.layer.cornerRadius = size / 2
        } completion: { _ in
            // Micro-bounce shadow to reinforce the settle
            self.centeredView.layer.animateShadowPop()
            self.softImpact.impactOccurred()
            completion()
        }
    }

    // MARK: - Phase 2: UIGlassContainerEffect + pill

    private func setupGlassContainer(completion: @escaping () -> Void) {
        guard #available(iOS 26.0, *) else {
            buildFallbackPill()
            completion()
            return
        }

        let containerEffect         = UIGlassContainerEffect()
        containerEffect.spacing     = 18
        containerEffectView         = UIVisualEffectView(effect: containerEffect)
        containerEffectView.frame   = view.bounds
        containerEffectView.isUserInteractionEnabled = false
        view.insertSubview(containerEffectView, aboveSubview: centeredView)

        // Fade out the white circle as glass materialises
        UIView.animate(withDuration: 0.25) { self.centeredView.alpha = 0 }

        // Build pill — starts at centeredView position + scale
        let pillW: CGFloat = 210
        let pillH: CGFloat = 54
        pillView = UIVisualEffectView()
        pillView.frame = CGRect(
            x: view.center.x - pillW / 2,
            y: view.center.y - pillH / 2,
            width: pillW, height: pillH
        )
        pillView.layer.cornerRadius  = pillH / 2
        pillView.layer.masksToBounds = true
        pillView.transform           = CGAffineTransform(scaleX: 0.48, y: 0.48)
        pillView.alpha               = 0

        pillLabel                    = UILabel()
        pillLabel.text               = "Generating your routine…"
        let theme = dataController.theme
        pillLabel.font               = BloomaType.control
        pillLabel.textColor          = theme.primaryText
        pillLabel.textAlignment      = .center
        pillLabel.numberOfLines      = 1
        pillLabel.adjustsFontSizeToFitWidth = true
        pillLabel.translatesAutoresizingMaskIntoConstraints = false
        pillView.contentView.addSubview(pillLabel)
        NSLayoutConstraint.activate([
            pillLabel.centerXAnchor.constraint(equalTo: pillView.contentView.centerXAnchor),
            pillLabel.centerYAnchor.constraint(equalTo: pillView.contentView.centerYAnchor),
            pillLabel.widthAnchor.constraint(lessThanOrEqualTo: pillView.contentView.widthAnchor, constant: -24)
        ])

        containerEffectView.contentView.addSubview(pillView)

        // Materialise: effect + spring scale-up
        UIView.animate(withDuration: 0.30, delay: 0.05) {
            self.pillView.effect = UIGlassEffect()
        }
        UIView.springAnimate(
            duration: 0.62, delay: 0.04,
            damping: 0.60, velocity: 0.8
        ) {
            self.pillView.alpha     = 1
            self.pillView.transform = .identity
        } completion: { _ in
            completion()
        }
    }

    private func buildFallbackPill() {
        let pillW: CGFloat = 210, pillH: CGFloat = 54
        pillView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
        pillView.frame = CGRect(
            x: view.center.x - pillW / 2,
            y: view.center.y - pillH / 2,
            width: pillW, height: pillH
        )
        pillView.layer.cornerRadius  = pillH / 2
        pillView.layer.masksToBounds = true
        pillView.transform           = CGAffineTransform(scaleX: 0.48, y: 0.48)
        pillView.alpha               = 0
        view.addSubview(pillView)

        pillLabel            = UILabel()
        pillLabel.text       = "Generating your routine…"
        let theme = dataController.theme
        pillLabel.font       = BloomaType.subtitle
        pillLabel.textColor  = theme.primaryText
        pillLabel.textAlignment = .center
        pillLabel.numberOfLines = 1
        pillLabel.adjustsFontSizeToFitWidth = true
        pillLabel.translatesAutoresizingMaskIntoConstraints = false
        pillView.contentView.addSubview(pillLabel)
        NSLayoutConstraint.activate([
            pillLabel.centerXAnchor.constraint(equalTo: pillView.contentView.centerXAnchor),
            pillLabel.centerYAnchor.constraint(equalTo: pillView.contentView.centerYAnchor),
            pillLabel.widthAnchor.constraint(lessThanOrEqualTo: pillView.contentView.widthAnchor, constant: -24)
        ])

        UIView.springAnimate(duration: 0.60, damping: 0.62, velocity: 0.8) {
            self.pillView.alpha     = 1
            self.pillView.transform = .identity
        }
    }

    // MARK: - Pill breathing (subtle scale pulse during processing)

    private func startPillBreathing() {
        // CAKeyframeAnimation for buttery smooth infinite pulse
        let pulse        = CAKeyframeAnimation(keyPath: "transform.scale")
        pulse.values     = [1.0, 1.028, 1.0, 0.974, 1.0]
        pulse.keyTimes   = [0, 0.25, 0.5, 0.75, 1.0]
        pulse.duration   = 2.6
        pulse.repeatCount = .infinity
        pulse.timingFunctions = [
            .init(name: .easeInEaseOut),
            .init(name: .easeInEaseOut),
            .init(name: .easeInEaseOut),
            .init(name: .easeInEaseOut)
        ]
        pulse.isRemovedOnCompletion = false
        pillView.layer.add(pulse, forKey: "pillBreath")

        // Opacity pulse, slightly offset phase
        let fade          = CAKeyframeAnimation(keyPath: "opacity")
        fade.values       = [1.0, 0.88, 1.0, 0.93, 1.0]
        fade.keyTimes     = [0, 0.3, 0.5, 0.78, 1.0]
        fade.duration     = 2.6
        fade.repeatCount  = .infinity
        fade.timingFunctions = pulse.timingFunctions
        fade.isRemovedOnCompletion = false
        pillView.layer.add(fade, forKey: "pillFade")
    }

    private func stopPillBreathing() {
        // Ease out the breathing before merge sequence
        let current = (pillView.layer.presentation()?.value(forKeyPath: "transform.scale") as? CGFloat) ?? 1.0
        pillView.layer.removeAnimation(forKey: "pillBreath")
        pillView.layer.removeAnimation(forKey: "pillFade")
        // Snap cleanly back to identity from wherever the pulse left off
        if abs(current - 1.0) > 0.001 {
            UIView.springAnimate(duration: 0.30, damping: 0.70) {
                self.pillView.transform = .identity
            }
        }
    }

    // MARK: - Lottie

    private func fadeLottieIn() {
        lottieAnim.removeFromSuperview()
        let iconSize = pillView.bounds.height - 20
        lottieAnim.frame = CGRect(x: 10, y: 10, width: iconSize, height: iconSize)
        lottieAnim.alpha = 0
        lottieAnim.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        pillView.contentView.addSubview(lottieAnim)

        UIView.springAnimate(duration: 0.45, delay: 0.10, damping: 0.65, velocity: 0.5) {
            self.lottieAnim.alpha     = 1
            self.lottieAnim.transform = .identity
        }
        lottieAnim.play()
    }

    private func fadeLottieOut(completion: @escaping () -> Void) {
        UIView.springAnimate(duration: 0.28, damping: 0.80) {
            self.lottieAnim.alpha     = 0
            self.lottieAnim.transform = CGAffineTransform(scaleX: 0.6, y: 0.6)
        } completion: { _ in
            self.lottieAnim.stop()
            completion()
        }
    }

    // MARK: - Phase 3: spawn 4 glass orbs

    private func spawnOrbs(completion: @escaping () -> Void) {
        let p = dataController.userProfile

        let conditions = p.medicalConditions.isEmpty
            ? "None"
            : p.medicalConditions.map { $0.displayName }.joined(separator: ", ")

        let orbData: [(value: String, dot: UIColor)] = [
            ("\(p.name), \(p.age) yrs",                                 accentPink),
            ("Week \(p.gestationalWeek) · \(p.trimester.displayTitle)", purpleSub),
            (conditions,                                                 tealAccent),
            (p.activityLevel.displayName,                               amberAccent),
        ]

        orbViews = []

        orbData.enumerated().forEach { index, data in
            let angle        = CGFloat(index) * (.pi / 2)
            let targetCenter = orbCenter(angle: angle, radius: orbitRadius)
            let orb          = makeGlassOrb(value: data.value, dotColor: data.dot)

            orb.frame     = CGRect(
                x: view.center.x - orbSize / 2,
                y: view.center.y - orbSize / 2,
                width: orbSize, height: orbSize
            )
            orb.alpha     = 0
            // Start tiny + slightly rotated for character
            orb.transform = CGAffineTransform(scaleX: 0.08, y: 0.08)
                .rotated(by: .pi / 6)

            if #available(iOS 26.0, *), let container = containerEffectView {
                container.contentView.addSubview(orb)
            } else {
                view.insertSubview(orb, belowSubview: pillView)
            }

            orbViews.append(orb)

            let stagger = Double(index) * 0.11

            DispatchQueue.main.asyncAfter(deadline: .now() + stagger) {
                // 1. Materialise glass surface
                UIView.animate(withDuration: 0.50, delay: 0) {
                    if #available(iOS 26.0, *) { orb.effect = UIGlassEffect() }
                }

                // 2. Spring fly-out with rotation unwind
                UIView.springAnimate(
                    duration: 0.72, delay: 0,
                    damping: 0.58, velocity: 0.6,
                    options: .curveEaseOut
                ) {
                    orb.alpha     = 1
                    orb.center    = targetCenter
                    orb.transform = .identity
                }

                // 3. Shimmer sweep on the orb after it arrives
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                    orb.addShimmer()
                    self.softImpact.impactOccurred(intensity: 0.5)
                }
            }
        }

        let totalDelay = Double(orbData.count - 1) * 0.11 + 0.72 + 0.18
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDelay) {
            completion()
        }
    }

    // MARK: - Phase 4: orbit with depth parallax

    private func startOrbit() {
        displayLink = CADisplayLink(target: self, selector: #selector(orbitTick))
        displayLink?.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120)
        displayLink?.add(to: .main, forMode: .common)
    }

    @objc private func orbitTick() {
        // Gentle eased angular velocity (feels alive, not mechanical)
        orbitAngle += 0.0055 + 0.0018 * sin(orbitAngle * 0.7)

        orbViews.enumerated().forEach { index, orb in
            let angle  = orbitAngle + CGFloat(index) * (.pi / 2)
            orb.center = orbCenter(angle: angle, radius: orbitRadius)

            // Depth illusion: slightly smaller at the top of the arc
            let depthFactor = 1.0 - 0.07 * (1.0 - sin(angle))  // 0.93 … 1.00
            orb.transform   = CGAffineTransform(scaleX: depthFactor, y: depthFactor)
        }
    }

    private func stopOrbit() {
        displayLink?.invalidate()
        displayLink = nil
    }

    // MARK: - Phase 5: merge orbs sequentially

    private func mergeOrbs(completion: @escaping () -> Void) {
        guard !orbViews.isEmpty else { completion(); return }

        let orb = orbViews.removeFirst()

        // Fly into pill with an arcing path (CAKeyframeAnimation on position)
        let startPt  = orb.layer.presentation()?.position ?? orb.center
        let endPt    = CGPoint(x: pillView.center.x, y: pillView.center.y)
        let midPt    = CGPoint(
            x: (startPt.x + endPt.x) / 2 + (endPt.y - startPt.y) * 0.3,
            y: (startPt.y + endPt.y) / 2 - (endPt.x - startPt.x) * 0.3
        )

        let path = UIBezierPath()
        path.move(to: startPt)
        path.addQuadCurve(to: endPt, controlPoint: midPt)

        let posAnim          = CAKeyframeAnimation(keyPath: "position")
        posAnim.path         = path.cgPath
        posAnim.duration     = 0.56
        posAnim.timingFunction = CAMediaTimingFunction.expressive
        posAnim.fillMode     = .forwards
        posAnim.isRemovedOnCompletion = false
        orb.layer.add(posAnim, forKey: "mergeArc")

        // Scale + fade out simultaneously
        UIView.springAnimate(
            duration: 0.56, delay: 0,
            damping: 0.90, velocity: 0.2
        ) {
            orb.transform = CGAffineTransform(scaleX: 0.12, y: 0.12)
            orb.alpha     = 0
            if #available(iOS 26.0, *) { orb.effect = nil }
        }

        // Pill absorb pulse — unique character per merge
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            self.medImpact.impactOccurred(intensity: 0.55)
            self.pillAbsorbPulse()
        }

        // Chain next orb
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.60) {
            self.mergeOrbs(completion: completion)
        }
    }

    /// A more expressive pill pulse: quick squash → overshoot expand → settle
    private func pillAbsorbPulse() {
        let squash = CAKeyframeAnimation(keyPath: "transform.scale")
        squash.values    = [1.0, 0.92, 1.22, 0.97, 1.0]
        squash.keyTimes  = [0,   0.10, 0.35, 0.65, 1.0]
        squash.duration  = 0.42
        squash.timingFunctions = [
            .init(name: .easeIn),
            .init(name: .easeOut),
            .init(name: .easeInEaseOut),
            .init(name: .easeInEaseOut)
        ]
        pillView.layer.add(squash, forKey: "absorbPulse")
    }

    // MARK: - Phase 6: finish

    private func finishAndExit() {
        fadeLottieOut {
            // Char-by-char reveal of "Routine generated"
            self.revealSuccessLabel {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    self.dismissWithBloom()
                }
            }
        }
    }

    /// Animate label text character by character (crossfade per chunk)
    private func revealSuccessLabel(completion: @escaping () -> Void) {
        let finalText  = "Routine generated ✦"
        let chunkSize  = 3
        var charIndex  = 0
        var displayed  = ""

        // First, crossfade the label to empty
        UIView.transition(with: pillLabel, duration: 0.20, options: .transitionCrossDissolve) {
            self.pillLabel.text      = ""
            self.pillLabel.textColor = self.accentPink
        }

        // Ticker-style reveal
        func revealNext() {
            guard charIndex < finalText.count else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { completion() }
                return
            }
            let end      = min(charIndex + chunkSize, finalText.count)
            let slice    = String(finalText[finalText.index(finalText.startIndex, offsetBy: charIndex) ..<
                                            finalText.index(finalText.startIndex, offsetBy: end)])
            displayed   += slice
            charIndex    = end

            UIView.transition(with: pillLabel, duration: 0.08, options: .transitionCrossDissolve) {
                self.pillLabel.text = displayed
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.055) { revealNext() }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { revealNext() }
    }

    /// Expand + bloom fade — like a soap bubble disappearing
    private func dismissWithBloom() {
        // Soft haptic before dismiss
        softImpact.impactOccurred(intensity: 0.6)

        UIView.springAnimate(
            duration: 0.55, delay: 0,
            damping: 0.88, velocity: 0.3,
            options: []
        ) {
            self.pillView.transform = CGAffineTransform(scaleX: 1.14, y: 1.14)
            self.pillView.alpha     = 0
            if #available(iOS 26.0, *) {
                self.pillView.effect             = nil
                self.containerEffectView?.alpha  = 0
            }
        } completion: { _ in
            self.goToMainApp()
        }
    }

    // MARK: - Helpers

    private func orbCenter(angle: CGFloat, radius: CGFloat) -> CGPoint {
        CGPoint(
            x: view.center.x + cos(angle) * radius,
            y: view.center.y + sin(angle) * radius
        )
    }

    private func makeGlassOrb(value: String, dotColor: UIColor) -> UIVisualEffectView {
        let orb                 = UIVisualEffectView()
        orb.frame               = CGRect(x: 0, y: 0, width: orbSize, height: orbSize)
        orb.layer.cornerRadius  = orbSize / 2
        orb.layer.masksToBounds = true

        let valueLbl            = UILabel()
        valueLbl.text           = value
        let theme = dataController.theme
        valueLbl.font           = BloomaType.caption
        valueLbl.textColor      = theme.primaryText
        valueLbl.textAlignment  = .center
        valueLbl.numberOfLines  = 3
        valueLbl.adjustsFontSizeToFitWidth = true
        valueLbl.minimumScaleFactor        = 0.68

        let dot                 = UIView()
        dot.backgroundColor     = dotColor
        dot.layer.cornerRadius  = 3
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 6).isActive  = true
        dot.heightAnchor.constraint(equalToConstant: 6).isActive = true

        let stack               = UIStackView(arrangedSubviews: [valueLbl, dot])
        stack.axis              = .vertical
        stack.alignment         = .center
        stack.spacing           = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        orb.contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: orb.contentView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: orb.contentView.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualTo: orb.contentView.widthAnchor, constant: -14)
        ])

        return orb
    }

    // MARK: - Navigate

    private func goToMainApp() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let sceneDelegate = scene.delegate as? SceneDelegate else { return }
        sceneDelegate.showMainApp()
    }
}

// MARK: - CALayer shadow pop helper

private extension CALayer {
    /// Quick shadow scale pop to reinforce a physical settle.
    func animateShadowPop() {
        let anim         = CAKeyframeAnimation(keyPath: "shadowRadius")
        anim.values      = [shadowRadius, shadowRadius * 2.4, shadowRadius * 0.7, shadowRadius]
        anim.keyTimes    = [0, 0.30, 0.65, 1.0]
        anim.duration    = 0.45
        anim.timingFunctions = [
            .init(name: .easeOut),
            .init(name: .easeInEaseOut),
            .init(name: .easeIn)
        ]
        add(anim, forKey: "shadowPop")
    }
}

// MARK: - Shimmer helper

private extension UIView {
    /// One-pass shimmer sweep using a gradient mask animation.
    func addShimmer() {
        let shimmerLayer         = CAGradientLayer()
        shimmerLayer.frame       = CGRect(x: -bounds.width, y: 0,
                                          width: bounds.width * 3, height: bounds.height)
        shimmerLayer.colors      = [
            UIColor.white.withAlphaComponent(0.0).cgColor,
            UIColor.white.withAlphaComponent(0.36).cgColor,
            UIColor.white.withAlphaComponent(0.0).cgColor
        ]
        shimmerLayer.locations   = [0, 0.5, 1]
        shimmerLayer.startPoint  = CGPoint(x: 0, y: 0.5)
        shimmerLayer.endPoint    = CGPoint(x: 1, y: 0.5)
        shimmerLayer.transform   = CATransform3DMakeRotation(.pi / 5, 0, 0, 1)
        layer.addSublayer(shimmerLayer)

        let anim              = CABasicAnimation(keyPath: "position.x")
        anim.fromValue        = -bounds.width
        anim.toValue          = bounds.width * 2
        anim.duration         = 0.70
        anim.timingFunction   = CAMediaTimingFunction(name: .easeInEaseOut)
        anim.fillMode         = .forwards
        anim.isRemovedOnCompletion = false

        CATransaction.begin()
        CATransaction.setCompletionBlock { shimmerLayer.removeFromSuperlayer() }
        shimmerLayer.add(anim, forKey: "shimmer")
        CATransaction.commit()
    }
}
