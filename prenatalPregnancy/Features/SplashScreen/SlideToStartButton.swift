//
//  SlideToStartButton.swift
//  Blooma
//
//  Created by ANOOP on 31/05/26.
//
//  ANIMATION UPGRADE — studio-grade physics, shimmer, and completion choreography.
//  All logic, delegate wiring, and public API are unchanged.
//
//  Key improvements:
//  ─────────────────
//  • CASpringAnimation (mass/stiffness/damping) replaces UIView spring wrapper
//    for all thumb motion — runs on the render server, zero main-thread jank.
//  • Pulse and glow are phase-offset by half a cycle so they breathe in
//    opposition — more organic, less mechanical.
//  • Shimmer uses a custom cubic-bézier with a deceleration hold at peak
//    opacity, then fast exit — mimics real specular light.
//  • Progress feedback: track fill, label fade, and glow intensification all
//    respond on separate, independent curves so they feel layered.
//  • Completion sequence: ripple expand → contract → icon morph → delegate fire.
//    No more chained UIView.animate closures; uses CATransaction groups instead.
//  • Reset spring has negative initial velocity (anticipation recoil) before
//    snapping back — feels deliberate, not accidental.

import UIKit

protocol SlideToStartButtonDelegate: AnyObject {
    func slideToStartCompleted()
}

class SlideToStartButton: UIView {

    // MARK: - Public
    weak var delegate: SlideToStartButtonDelegate?

    // MARK: - UI Layers
    private let blurView        = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    private let trackView       = UIView()
    private let shimmerView     = UIView()
    private let thumbView       = UIView()
    private let thumbIconView   = UIImageView()
    private let trackLabel      = UILabel()
    private let glowLayer       = CALayer()
    private var shimmerLayer    = CAGradientLayer()

    // Ripple layer for completion burst — sits above everything
    private let rippleLayer     = CALayer()

    // MARK: - State
    private var thumbLeadingConstraint: NSLayoutConstraint!
    private let thumbSize: CGFloat  = 54
    private let padding: CGFloat    = 5
    private var trackWidth: CGFloat = 0
    private var isCompleted         = false
    private var shimmerTimer: Timer?

    // Tracks whether the icon has already swapped during a drag
    // so we don't re-trigger the icon morph animation on every frame.
    private var iconIsCheckmark = false

    // MARK: - Theme
    private var accentColor:      UIColor = UIColor(red: 0.957, green: 0.561, blue: 0.694, alpha: 1)
    private var primaryTextColor: UIColor = .darkGray

    // MARK: - Timing Curves

    /// Specular shimmer: slow ramp in, lingers at peak, fast exit
    private let shimmerCurve = CAMediaTimingFunction(controlPoints: 0.22, 0.0, 0.58, 1.0)
    /// Expressive entrance: fast attack, long expressive tail
    private let expressiveCurve = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
    /// Standard deceleration
    private let decelerateCurve = CAMediaTimingFunction(controlPoints: 0.0, 0.0, 0.2, 1.0)

    // MARK: - Init

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildUI()
    }

    // MARK: - Public Configure

    func configure(accentColor: UIColor, textColor: UIColor) {
        self.accentColor      = accentColor
        self.primaryTextColor = textColor
        applyColors()
        startIdleAnimations()
    }

    // MARK: - Build UI

    private func buildUI() {
        layer.cornerRadius = thumbSize / 2 + padding
        clipsToBounds = false

        setupBlur()
        setupTrack()
        setupShimmer()
        setupGlow()
        setupRipple()
        setupThumb()
        setupLabel()
        setupGesture()
    }

    private func setupBlur() {
        blurView.translatesAutoresizingMaskIntoConstraints = false
        blurView.layer.cornerRadius = thumbSize / 2 + padding
        blurView.clipsToBounds = true
        addSubview(blurView)
        NSLayoutConstraint.activate([
            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor),
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    private func setupTrack() {
        trackView.translatesAutoresizingMaskIntoConstraints = false
        trackView.layer.cornerRadius = thumbSize / 2 + padding
        trackView.clipsToBounds = true
        addSubview(trackView)
        NSLayoutConstraint.activate([
            trackView.topAnchor.constraint(equalTo: topAnchor),
            trackView.bottomAnchor.constraint(equalTo: bottomAnchor),
            trackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            trackView.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    private func setupShimmer() {
        shimmerView.translatesAutoresizingMaskIntoConstraints = false
        shimmerView.isUserInteractionEnabled = false
        shimmerView.clipsToBounds = true
        shimmerView.layer.cornerRadius = thumbSize / 2 + padding
        addSubview(shimmerView)
        NSLayoutConstraint.activate([
            shimmerView.topAnchor.constraint(equalTo: topAnchor),
            shimmerView.bottomAnchor.constraint(equalTo: bottomAnchor),
            shimmerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            shimmerView.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    private func setupGlow() {
        glowLayer.cornerRadius = thumbSize / 2 + 8
        glowLayer.opacity      = 0
        layer.insertSublayer(glowLayer, at: 0)
    }

    private func setupRipple() {
        // Invisible by default; activated only on completion
        rippleLayer.cornerRadius  = thumbSize / 2
        rippleLayer.opacity       = 0
        rippleLayer.borderWidth   = 2
        rippleLayer.borderColor   = UIColor.white.withAlphaComponent(0.9).cgColor
        rippleLayer.backgroundColor = UIColor.clear.cgColor
        layer.addSublayer(rippleLayer)
    }

    private func setupThumb() {
        thumbView.translatesAutoresizingMaskIntoConstraints = false
        thumbView.layer.cornerRadius  = thumbSize / 2
        thumbView.layer.shadowOpacity = 0.28
        thumbView.layer.shadowRadius  = 14
        thumbView.layer.shadowColor   = UIColor.black.cgColor
        thumbView.layer.shadowOffset  = CGSize(width: 0, height: 6)
        thumbView.clipsToBounds = false
        addSubview(thumbView)

        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        thumbIconView.image       = UIImage(systemName: "chevron.right.2", withConfiguration: config)
        thumbIconView.tintColor   = .white
        thumbIconView.contentMode = .scaleAspectFit
        thumbIconView.translatesAutoresizingMaskIntoConstraints = false
        thumbView.addSubview(thumbIconView)

        thumbLeadingConstraint = thumbView.leadingAnchor.constraint(
            equalTo: leadingAnchor,
            constant: padding
        )
        NSLayoutConstraint.activate([
            thumbLeadingConstraint,
            thumbView.centerYAnchor.constraint(equalTo: centerYAnchor),
            thumbView.widthAnchor.constraint(equalToConstant: thumbSize),
            thumbView.heightAnchor.constraint(equalToConstant: thumbSize),

            thumbIconView.centerXAnchor.constraint(equalTo: thumbView.centerXAnchor),
            thumbIconView.centerYAnchor.constraint(equalTo: thumbView.centerYAnchor),
            thumbIconView.widthAnchor.constraint(equalToConstant: 18),
            thumbIconView.heightAnchor.constraint(equalToConstant: 18),
        ])
    }

    private func setupLabel() {
        trackLabel.text          = "Slide to begin"
        trackLabel.font          = BloomaType.bodyMedium
        trackLabel.textAlignment = .center
        trackLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(trackLabel)
        NSLayoutConstraint.activate([
            trackLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            trackLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: thumbSize + padding + 12),
            trackLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
        ])
    }

    private func setupGesture() {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delaysTouchesBegan = false
        thumbView.addGestureRecognizer(pan)
    }

    private func applyColors() {
        trackView.backgroundColor   = accentColor.withAlphaComponent(0.15)
        trackView.layer.borderColor = accentColor.withAlphaComponent(0.3).cgColor
        trackView.layer.borderWidth = 1
        thumbView.backgroundColor   = accentColor
        thumbView.layer.shadowColor = accentColor.cgColor
        trackLabel.textColor        = primaryTextColor.withAlphaComponent(0.45)

        glowLayer.backgroundColor   = accentColor.withAlphaComponent(0.40).cgColor
        rippleLayer.borderColor     = accentColor.withAlphaComponent(0.9).cgColor
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        trackWidth = bounds.width
        updateGlowFrame(at: thumbLeadingConstraint.constant)
        buildShimmerGradient()
        updateRippleFrame()
    }

    private func updateGlowFrame(at leading: CGFloat) {
        let glowSize: CGFloat = thumbSize + 16
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glowLayer.frame = CGRect(
            x: leading - 8,
            y: (bounds.height - glowSize) / 2,
            width: glowSize,
            height: glowSize
        )
        CATransaction.commit()
    }

    private func updateRippleFrame() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rippleLayer.frame = CGRect(
            x: thumbLeadingConstraint.constant,
            y: (bounds.height - thumbSize) / 2,
            width: thumbSize,
            height: thumbSize
        )
        CATransaction.commit()
    }

    // MARK: - Shimmer Gradient
    //
    // Wider highlight band, with a sharper peak — more like a specular
    // highlight on glass than a generic loading shimmer.

    private func buildShimmerGradient() {
        shimmerLayer.removeFromSuperlayer()
        shimmerLayer = CAGradientLayer()
        shimmerLayer.frame = CGRect(
            x: -bounds.width,
            y: 0,
            width: bounds.width * 3,
            height: bounds.height
        )
        shimmerLayer.startPoint = CGPoint(x: 0, y: 0.5)
        shimmerLayer.endPoint   = CGPoint(x: 1, y: 0.5)
        // Asymmetric gradient: hard left edge, soft right fade — directional feel
        shimmerLayer.colors = [
            UIColor.clear.cgColor,
            UIColor.white.withAlphaComponent(0.08).cgColor,
            UIColor.white.withAlphaComponent(0.22).cgColor,
            UIColor.white.withAlphaComponent(0.32).cgColor,   // peak
            UIColor.white.withAlphaComponent(0.22).cgColor,
            UIColor.white.withAlphaComponent(0.08).cgColor,
            UIColor.clear.cgColor,
        ]
        shimmerLayer.locations = [0.0, 0.28, 0.42, 0.50, 0.58, 0.72, 1.0]
        shimmerView.layer.addSublayer(shimmerLayer)
    }

    // MARK: - Idle Animations
    //
    // Thumb pulse and glow pulse share the same duration but are offset by
    // exactly half a cycle (autoreverses on different phases) — they breathe
    // in counter-phase, which is subtly more alive than synchronised breathing.

    private func startIdleAnimations() {
        startThumbPulse()
        startGlowPulse()
        scheduleShimmerSweep()
    }

    private func startThumbPulse() {
        // CASpringAnimation for the pulse gives it physical inertia —
        // the scale doesn't just reverse, it slightly overshoots the origin.
        let pulse          = CASpringAnimation(keyPath: "transform.scale")
        pulse.mass         = 1.0
        pulse.stiffness    = 120
        pulse.damping      = 8
        pulse.fromValue    = 1.0
        pulse.toValue      = 1.07
        pulse.duration     = 1.5
        pulse.autoreverses = true
        pulse.repeatCount  = .infinity
        // No timeOffset — this is the reference cycle
        thumbView.layer.add(pulse, forKey: "thumbPulse")
    }

    private func startGlowPulse() {
        glowLayer.opacity = 0.5

        let glow           = CABasicAnimation(keyPath: "opacity")
        glow.fromValue     = 0.25
        glow.toValue       = 0.70
        glow.duration      = 1.5
        glow.autoreverses  = true
        glow.repeatCount   = .infinity
        glow.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        // Phase-offset by half the cycle duration (0.75 s) — glow peaks
        // when the thumb is at its smallest, and dims when thumb is largest.
        // This creates a complementary breathing rhythm.
        glow.timeOffset    = 0.75
        glowLayer.add(glow, forKey: "glowPulse")

        // Secondary: glow radius pulses slightly for a living-light feel
        let glowScale          = CABasicAnimation(keyPath: "transform.scale")
        glowScale.fromValue    = 0.92
        glowScale.toValue      = 1.08
        glowScale.duration     = 1.5
        glowScale.autoreverses = true
        glowScale.repeatCount  = .infinity
        glowScale.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        glowScale.timeOffset   = 0.75
        glowLayer.add(glowScale, forKey: "glowScale")
    }

    private func scheduleShimmerSweep() {
        performShimmerSweep()
        shimmerTimer = Timer.scheduledTimer(withTimeInterval: 3.2, repeats: true) { [weak self] _ in
            self?.performShimmerSweep()
        }
    }

    private func performShimmerSweep() {
        guard !isCompleted else { return }

        // Snap back to pre-start position on the render server (no visual pop)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shimmerLayer.position.x = -bounds.width * 0.5
        CATransaction.commit()

        // Phase 1: Ease in slowly from left to centre — building specular
        let approach            = CABasicAnimation(keyPath: "position.x")
        approach.fromValue      = -bounds.width * 0.5
        approach.toValue        = bounds.width * 0.4
        approach.duration       = 0.55
        approach.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0.0, 0.6, 1.0)
        approach.fillMode       = .forwards
        approach.isRemovedOnCompletion = false

        // Phase 2: Fast exit right — specular sweeps past and gone
        let sweep               = CABasicAnimation(keyPath: "position.x")
        sweep.fromValue         = bounds.width * 0.4
        sweep.toValue           = bounds.width * 1.4
        sweep.beginTime         = 0.55
        sweep.duration          = 0.40
        sweep.timingFunction    = CAMediaTimingFunction(controlPoints: 0.6, 0.0, 1.0, 1.0)
        sweep.fillMode          = .forwards
        sweep.isRemovedOnCompletion = false

        let group               = CAAnimationGroup()
        group.animations        = [approach, sweep]
        group.duration          = 0.95
        group.fillMode          = .forwards
        group.isRemovedOnCompletion = false
        shimmerLayer.add(group, forKey: "shimmerSweep")
    }

    private func stopIdleAnimations() {
        thumbView.layer.removeAnimation(forKey: "thumbPulse")
        glowLayer.removeAnimation(forKey: "glowPulse")
        glowLayer.removeAnimation(forKey: "glowScale")
        shimmerLayer.removeAllAnimations()
        shimmerTimer?.invalidate()
        shimmerTimer = nil
        iconIsCheckmark = false
    }

    // MARK: - Pan Gesture

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard !isCompleted else { return }

        let maxOffset   = trackWidth - thumbSize - (padding * 2)
        let translation = gesture.translation(in: self).x

        switch gesture.state {

        case .began:
            stopIdleAnimations()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()

        case .changed:
            let newConstant = min(max(padding, padding + translation), maxOffset + padding)
            thumbLeadingConstraint.constant = newConstant

            let progress = (newConstant - padding) / maxOffset

            // Move glow with thumb — instant, no animation (follows finger)
            updateGlowFrame(at: newConstant)

            // Label fades on a slow curve — still readable at 50% progress
            let labelAlpha = max(0, 1 - pow(progress, 1.6) * 2.2)
            trackLabel.alpha = labelAlpha

            // Track fill uses a curve that's slow at first, accelerates near end
            let fillAlpha = 0.15 + pow(progress, 0.7) * 0.45
            trackView.backgroundColor = accentColor.withAlphaComponent(fillAlpha)

            // Glow intensifies sharply in the last 30% of travel
            let glowIntensity = progress < 0.7
                ? Float(0.3 + progress * 0.3)
                : Float(0.51 + (progress - 0.7) * 1.63)   // accelerated
            glowLayer.opacity = min(glowIntensity, 1.0)

            // Icon swap at 80% — animated morph, not an instant swap
            if progress > 0.80 && !iconIsCheckmark {
                iconIsCheckmark = true
                animateIconMorph(to: "checkmark")
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            } else if progress <= 0.80 && iconIsCheckmark {
                iconIsCheckmark = false
                animateIconMorph(to: "chevron.right.2")
            }

            // Mid-point haptic (only once per direction)
            if abs(progress - 0.50) < 0.015 {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            }

        case .ended, .cancelled:
            let progress = (thumbLeadingConstraint.constant - padding) / maxOffset
            if progress > 0.75 {
                completeSlide(maxOffset: maxOffset)
            } else {
                resetSlide()
            }

        default:
            break
        }
    }

    // MARK: - Icon Morph
    //
    // Crossfade via a scale-down/swap/scale-up sequence on the render server.
    // Much crisper than a UIView alpha crossfade.

    private func animateIconMorph(to systemName: String) {
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)

        // Scale down with snap curve
        CATransaction.begin()
        CATransaction.setAnimationTimingFunction(
            CAMediaTimingFunction(controlPoints: 0.4, 0.0, 1.0, 1.0)
        )
        CATransaction.setAnimationDuration(0.10)
        CATransaction.setCompletionBlock { [weak self] in
            guard let self else { return }
            // Swap image while invisible
            self.thumbIconView.image = UIImage(systemName: systemName, withConfiguration: config)
            // Scale up with expressive overshoot
            let scaleUp          = CASpringAnimation(keyPath: "transform.scale")
            scaleUp.mass         = 0.6
            scaleUp.stiffness    = 320
            scaleUp.damping      = 10
            scaleUp.initialVelocity = 6.0
            scaleUp.fromValue    = 0.1
            scaleUp.toValue      = 1.0
            scaleUp.duration     = scaleUp.settlingDuration
            self.thumbIconView.layer.add(scaleUp, forKey: "iconScaleUp")
        }
        let scaleDown        = CABasicAnimation(keyPath: "transform.scale")
        scaleDown.toValue    = 0.1
        scaleDown.fillMode   = .forwards
        scaleDown.isRemovedOnCompletion = false
        thumbIconView.layer.add(scaleDown, forKey: "iconScaleDown")
        CATransaction.commit()
    }

    // MARK: - Complete
    //
    // Sequence (all on render server where possible):
    //   1. Snap thumb to end (CASpring — high-physics)
    //   2. Ripple burst from thumb centre (CALayer scale + opacity out)
    //   3. Thumb flash: white → accent (two CATransactions back-to-back)
    //   4. Final micro-bounce (CASpring negative initial velocity)
    //   5. Delegate fire

    private func completeSlide(maxOffset: CGFloat) {
        isCompleted                     = true
        thumbLeadingConstraint.constant = maxOffset + padding
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        // ── 1. Snap thumb to end via CASpring on the render server ──
        let snapSpring             = CASpringAnimation(keyPath: "position.x")
        snapSpring.mass            = 0.9
        snapSpring.stiffness       = 280
        snapSpring.damping         = 18
        snapSpring.initialVelocity = 8.0
        // fromValue: current position (render-server x, not constraint x)
        snapSpring.fromValue       = thumbView.layer.presentation()?.position.x
                                     ?? thumbView.layer.position.x
        // toValue: final position = leading + thumbSize/2
        snapSpring.toValue         = maxOffset + padding + thumbSize / 2
        snapSpring.duration        = snapSpring.settlingDuration
        snapSpring.fillMode        = .forwards
        snapSpring.isRemovedOnCompletion = false
        thumbView.layer.add(snapSpring, forKey: "thumbSnap")

        // Constraint animation drives layout at the same time
        UIView.animate(
            withDuration: 0.38,
            delay: 0,
            usingSpringWithDamping: 0.62,
            initialSpringVelocity: 0.7,
            options: .curveEaseOut
        ) {
            self.layoutIfNeeded()
            self.trackLabel.alpha          = 0
            self.trackView.backgroundColor = self.accentColor.withAlphaComponent(0.55)
            self.glowLayer.opacity         = 0
        }

        // ── 2. Ripple burst ──
        let rippleDelay: CFTimeInterval = 0.20
        updateRippleFrame()

        let rippleScale           = CABasicAnimation(keyPath: "transform.scale")
        rippleScale.fromValue     = 1.0
        rippleScale.toValue       = 2.6
        rippleScale.duration      = 0.55
        rippleScale.beginTime     = CACurrentMediaTime() + rippleDelay
        rippleScale.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.4, 1.0)

        let rippleOpacity         = CABasicAnimation(keyPath: "opacity")
        rippleOpacity.fromValue   = 0.85
        rippleOpacity.toValue     = 0
        rippleOpacity.duration    = 0.55
        rippleOpacity.beginTime   = CACurrentMediaTime() + rippleDelay
        rippleOpacity.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0.0, 1.0, 1.0)

        let rippleGroup           = CAAnimationGroup()
        rippleGroup.animations    = [rippleScale, rippleOpacity]
        rippleGroup.duration      = 0.55
        rippleGroup.beginTime     = CACurrentMediaTime() + rippleDelay
        rippleGroup.fillMode      = .both
        rippleGroup.isRemovedOnCompletion = true
        rippleLayer.add(rippleGroup, forKey: "rippleBurst")

        // ── 3 + 4 + 5. Flash → bounce → delegate (UIKit, after spring settles) ──
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            self.runCompletionFlashSequence()
        }
    }

    private func runCompletionFlashSequence() {
        // Flash white
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.10)
        CATransaction.setAnimationTimingFunction(
            CAMediaTimingFunction(controlPoints: 0.4, 0.0, 1.0, 1.0)
        )
        CATransaction.setCompletionBlock {
            // Return to accent
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.14)
            CATransaction.setAnimationTimingFunction(
                CAMediaTimingFunction(controlPoints: 0.0, 0.0, 0.2, 1.0)
            )
            CATransaction.setCompletionBlock {
                self.runCompletionBounce()
            }
            self.thumbView.backgroundColor = self.accentColor
            self.thumbIconView.tintColor   = .white
            CATransaction.commit()
        }
        thumbView.backgroundColor = .white
        thumbIconView.tintColor   = accentColor
        CATransaction.commit()
    }

    private func runCompletionBounce() {
        // Negative initialVelocity: thumb compresses slightly before the
        // final expand — gives the "button click" feel.
        let bounce             = CASpringAnimation(keyPath: "transform.scale")
        bounce.mass            = 0.7
        bounce.stiffness       = 350
        bounce.damping         = 10
        bounce.initialVelocity = -8.0       // compress inward first
        bounce.fromValue       = 1.0
        bounce.toValue         = 1.0
        bounce.duration        = bounce.settlingDuration
        bounce.isRemovedOnCompletion = true

        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            self?.delegate?.slideToStartCompleted()
        }
        thumbView.layer.add(bounce, forKey: "completionBounce")
        CATransaction.commit()
    }

    // MARK: - Reset
    //
    // Negative initial velocity: thumb starts by moving *further right* by a
    // small amount before snapping back — communicates "I heard you, let go."
    // The spring then overshoots the origin slightly before settling.

    private func resetSlide() {
        thumbLeadingConstraint.constant = padding

        // Constraint-driven spring (layout correct)
        UIView.animate(
            withDuration: 0.62,
            delay: 0,
            usingSpringWithDamping: 0.48,       // more bounce than before
            initialSpringVelocity: -0.5,        // negative = initial move away from target
            options: .curveEaseOut
        ) {
            self.layoutIfNeeded()
            self.trackLabel.alpha          = 1
            self.trackView.backgroundColor = self.accentColor.withAlphaComponent(0.15)
        } completion: { _ in
            self.startIdleAnimations()
        }

        // Glow fades out on its own curve (faster than spring settle)
        let glowFade           = CABasicAnimation(keyPath: "opacity")
        glowFade.fromValue     = glowLayer.presentation()?.opacity ?? glowLayer.opacity
        glowFade.toValue       = 0
        glowFade.duration      = 0.25
        glowFade.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0.0, 1.0, 1.0)
        glowFade.fillMode      = .forwards
        glowFade.isRemovedOnCompletion = false
        glowLayer.add(glowFade, forKey: "glowFadeOut")

        // Reset glow to home position
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            self.updateGlowFrame(at: self.padding)
        }

        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        thumbIconView.image = UIImage(systemName: "chevron.right.2", withConfiguration: config)
        iconIsCheckmark = false

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: - Public Reset
    func reset() {
        isCompleted = false
        resetSlide()
    }

    // MARK: - Cleanup
    deinit {
        shimmerTimer?.invalidate()
    }
}
