//
//  BloomaSlider.swift
//  Blooma
//
//  Created by ANOOP on 02/06/26.
//
//  Drop-in replacement for UISlider.
//  • Fully custom track (pink gradient fill + muted unfilled track)
//  • Custom thumb: white circle with pink border + subtle shadow — no system blue tint
//  • Correct hit-testing on the custom thumb
//  • IBDesignable — previews live in Interface Builder
//  • Usage: change the class of your ageSlider outlet to BloomaSlider in the Storyboard
//

import UIKit

@IBDesignable
final class BloomaSlider: UISlider {

    // MARK: - Configurable design tokens (all editable in IB)

    /// Left (filled) track colour — start of gradient
    @IBInspectable var trackFillStart: UIColor = UIColor(red: 0.957, green: 0.561, blue: 0.694, alpha: 1) // #F48FB1

    /// Left (filled) track colour — end of gradient
    @IBInspectable var trackFillEnd: UIColor = UIColor(red: 0.788, green: 0.416, blue: 0.525, alpha: 1)   // #C96A86

    /// Right (empty) track colour
    @IBInspectable var trackEmptyColor: UIColor = UIColor(red: 0.957, green: 0.561, blue: 0.694, alpha: 0.18)

    /// Track height in points
    @IBInspectable var trackHeight: CGFloat = 6

    /// Thumb diameter in points
    @IBInspectable var thumbDiameter: CGFloat = 28

    /// Thumb border colour
    @IBInspectable var thumbBorderColor: UIColor = UIColor(red: 0.788, green: 0.416, blue: 0.525, alpha: 1) // #C96A86

    /// Thumb fill colour
    @IBInspectable var thumbFillColor: UIColor = .white

    /// Thumb border width
    @IBInspectable var thumbBorderWidth: CGFloat = 3

    // MARK: - Private layers

    private let filledLayer   = CAGradientLayer()
    private let emptyLayer    = CALayer()
    private let thumbLayer    = CALayer()
    private let thumbShadowLayer = CALayer()

    // MARK: - Init

    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        // Hide the system track and thumb completely
        minimumTrackTintColor = .clear
        maximumTrackTintColor = .clear
        setThumbImage(UIImage(), for: .normal)
        setThumbImage(UIImage(), for: .highlighted)

        // Empty (right) track
        emptyLayer.backgroundColor = trackEmptyColor.cgColor
        emptyLayer.cornerRadius    = trackHeight / 2
        layer.addSublayer(emptyLayer)

        // Filled (left) gradient track
        filledLayer.colors     = [trackFillStart.cgColor, trackFillEnd.cgColor]
        filledLayer.startPoint = CGPoint(x: 0, y: 0.5)
        filledLayer.endPoint   = CGPoint(x: 1, y: 0.5)
        filledLayer.cornerRadius = trackHeight / 2
        layer.addSublayer(filledLayer)

        // Thumb shadow (rendered below thumb so it shows outside the thumb clip)
        thumbShadowLayer.shadowColor   = UIColor(red: 0.788, green: 0.416, blue: 0.525, alpha: 0.35).cgColor
        thumbShadowLayer.shadowOpacity = 1
        thumbShadowLayer.shadowRadius  = 8
        thumbShadowLayer.shadowOffset  = CGSize(width: 0, height: 2)
        thumbShadowLayer.backgroundColor = UIColor.clear.cgColor
        layer.addSublayer(thumbShadowLayer)

        // Thumb
        thumbLayer.backgroundColor = thumbFillColor.cgColor
        thumbLayer.borderColor     = thumbBorderColor.cgColor
        thumbLayer.borderWidth     = thumbBorderWidth
        thumbLayer.cornerRadius    = thumbDiameter / 2
        layer.addSublayer(thumbLayer)
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        updateLayers()
    }

    private func updateLayers() {
        let trackY      = (bounds.height - trackHeight) / 2
        let trackRect   = CGRect(x: 0, y: trackY, width: bounds.width, height: trackHeight)
        let fraction    = CGFloat((value - minimumValue) / (maximumValue - minimumValue))
        let fillWidth   = trackRect.width * fraction

        // Animate-free update
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        emptyLayer.frame  = trackRect
        emptyLayer.cornerRadius = trackHeight / 2

        filledLayer.frame = CGRect(x: trackRect.minX,
                                   y: trackRect.minY,
                                   width: max(fillWidth, trackHeight),   // never negative
                                   height: trackHeight)
        filledLayer.cornerRadius = trackHeight / 2

        // Thumb centre X aligns with the fill's right edge
        let thumbX     = trackRect.minX + fillWidth - thumbDiameter / 2
        let thumbY     = (bounds.height - thumbDiameter) / 2
        let thumbFrame = CGRect(x: thumbX, y: thumbY, width: thumbDiameter, height: thumbDiameter)

        thumbLayer.frame        = thumbFrame
        thumbLayer.backgroundColor = thumbFillColor.cgColor
        thumbLayer.borderColor = thumbBorderColor.cgColor
        thumbLayer.cornerRadius = thumbDiameter / 2

        // Shadow layer is a clear rect underneath the thumb so the shadow falls outside
        thumbShadowLayer.frame        = thumbFrame
        thumbShadowLayer.cornerRadius = thumbDiameter / 2
        thumbShadowLayer.shadowPath   = UIBezierPath(ovalIn: thumbShadowLayer.bounds).cgPath

        CATransaction.commit()
    }

    // MARK: - Value change hook
    // UISlider calls setNeedsLayout automatically on value change when using
    // the default tracking — but we trigger layout explicitly here too so
    // programmatic changes (e.g. from stepper buttons) update immediately.

    override var value: Float {
        didSet { updateLayers() }
    }
    
    override func setValue(_ value: Float, animated: Bool) {
        super.setValue(value, animated: animated)
        updateLayers()
    }

    // MARK: - Hit testing
    // Expand the touch target to cover the full thumb diameter + 10pt padding
    // so the custom thumb (which replaced the system one) is easy to grab.

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let expandedBounds = bounds.insetBy(dx: 0, dy: -(thumbDiameter / 2 + 10))
        return expandedBounds.contains(point)
    }
    
    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        let pt = touch.location(in: self)
        
        // Expand the custom thumb frame by 10pt on all sides for easy grabbing
        let expandedThumb = thumbLayer.frame.insetBy(dx: -10, dy: -10)
        
        if expandedThumb.contains(pt) {
            print("[BloomaSlider] ✅ beginTracking — hit custom thumb at \(pt)")
            return true
        }
        
        // Also allow tapping anywhere on the track to jump
        let trackY      = (bounds.height - trackHeight) / 2
        let trackRect   = CGRect(x: 0, y: trackY - 10, width: bounds.width, height: trackHeight + 20)
        if trackRect.contains(pt) {
            // Update value immediately on track tap
            let newValue = minimumValue + Float(pt.x / bounds.width) * (maximumValue - minimumValue)
            value = min(maximumValue, max(minimumValue, newValue))
            sendActions(for: .valueChanged)
            print("[BloomaSlider] ✅ beginTracking — track tap, jumped to \(value)")
            return true
        }
        
        print("[BloomaSlider] ❌ beginTracking — missed at \(pt)")
        return false
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        let pt      = touch.location(in: self)
        let newValue = minimumValue + Float(pt.x / bounds.width) * (maximumValue - minimumValue)
        value = min(maximumValue, max(minimumValue, newValue))
        sendActions(for: .valueChanged)
        updateLayers()   // keep custom thumb in sync while dragging
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        super.endTracking(touch, with: event)
        sendActions(for: .valueChanged)
        print("[BloomaSlider] 🟢 endTracking — final value: \(value)")
    }

    // MARK: - Accessibility

    override func accessibilityActivate() -> Bool {
        return true
    }

    // MARK: - IBDesignable preview support

    override func prepareForInterfaceBuilder() {
        super.prepareForInterfaceBuilder()
        commonInit()
        updateLayers()
    }
}
