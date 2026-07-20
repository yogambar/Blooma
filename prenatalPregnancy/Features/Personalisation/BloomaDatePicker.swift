//
//  BloomaDatePicker.swift
//  Blooma
//
//  Created by ANOOP on 03/06/26.
//

import UIKit

final class BloomaDatePicker: UIPickerView {

    // MARK: - Design tokens
    var accentColor: UIColor = UIColor(hex: "#C96A86")
    var highlightColor: UIColor = UIColor(hex: "#F9EEF3") {
        didSet { highlightView.backgroundColor = highlightColor }
    }

    // MARK: - Private
    private let highlightView = UIView()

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
        print("[BloomaDatePicker] commonInit")
        backgroundColor = .clear

        // Hide native selection indicator
        subviews.forEach { $0.isHidden = $0.frame.height < 2 }

        // Pink highlight band
        highlightView.backgroundColor = highlightColor
        highlightView.layer.cornerRadius = 12
        highlightView.isUserInteractionEnabled = false
        addSubview(highlightView)
        sendSubviewToBack(highlightView)
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        // Hide native lines
        subviews.forEach { v in
            if v.frame.height < 2 { v.isHidden = true }
        }

        // Position highlight band over middle row
        let rowH: CGFloat = 44
        let bandY = (bounds.height - rowH) / 2
        highlightView.frame = CGRect(
            x: 12,
            y: bandY,
            width: bounds.width - 24,
            height: rowH
        )
    }
}
