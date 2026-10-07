//
//  FlatAnimatedProgressView.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 10/9/26.
//

import UIKit

class FlatAnimatedProgressView: UIView {
    
    private let fillView: UIView = {
        let fill = UIView()
        fill.backgroundColor = .systemBlue
        fill.clipsToBounds = true
        return fill
    }()
    
    private let shimmerLayer: CAGradientLayer = {
        let shimmer = CAGradientLayer()
        shimmer.colors = [
            UIColor.white.withAlphaComponent(0.0).cgColor,
            UIColor.white.withAlphaComponent(0.4).cgColor,
            UIColor.white.withAlphaComponent(0.0).cgColor
        ]
        shimmer.locations = [0.0, 0.5, 1.0]
        shimmer.startPoint = CGPoint(x: 0, y: 1)
        shimmer.endPoint = CGPoint(x: 1, y: 0)
        return shimmer
    }()
    
    var progress: Float = 0 {
        didSet {
            progress = min(max(progress, 0), 1)
            setNeedsLayout() // NOTE: Triggers the smooth width animation
        }
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        
        layer.cornerRadius = 0
        clipsToBounds = true
        backgroundColor = .systemGray5
        
        addSubview(fillView)
        fillView.layer.addSublayer(shimmerLayer)
        
        startAnimation()
        
        NotificationCenter.default.addObserver(self, selector: #selector(startAnimation), name: UIApplication.willEnterForegroundNotification, object: nil)
    }
    
    required init?(coder: NSCoder) { fatalError() }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func startAnimation() {
        let animation = CABasicAnimation(keyPath: "locations")
        animation.fromValue = [-1.0, -0.5, 0.0]
        animation.toValue = [1.0, 1.5, 2.0]
        animation.duration = 1.2
        animation.repeatCount = .infinity
        shimmerLayer.add(animation, forKey: "shimmer")
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shimmerLayer.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height)
        CATransaction.commit()
        
        let targetWidth = bounds.width * CGFloat(progress)
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            self.fillView.frame = CGRect(x: 0, y: 0, width: targetWidth, height: self.bounds.height)
        }
    }
}
