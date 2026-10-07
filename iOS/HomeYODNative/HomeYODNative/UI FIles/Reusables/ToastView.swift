//
//  ToastView.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 14/9/26.
//

import UIKit

class ToastView: UIView {
    
    static func show(message: String, in view: UIView, bottomAnchor: NSLayoutYAxisAnchor) {
        let toastView = ToastView(message: message)
        toastView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toastView)
        
        NSLayoutConstraint.activate([
            toastView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toastView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            toastView.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -40)
        ])
        
        toastView.animateIn()
    }
    
    private init(message: String) {
        super.init(frame: .zero)
        
        backgroundColor = UIColor.secondarySystemGroupedBackground.withAlphaComponent(0.95)
        layer.cornerRadius = 20
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.15
        layer.shadowOffset = CGSize(width: 0, height: 4)
        layer.shadowRadius = 8
        
        let label = UILabel()
        label.text = message
        label.textColor = .label
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        
        addSubview(label)
        
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20)
        ])
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        addGestureRecognizer(tap)
        isUserInteractionEnabled = true
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func animateIn() {
        alpha = 0
        transform = CGAffineTransform(translationX: 0, y: 20)
        
        UIView.animate(withDuration: 0.3, delay: 0, options: .curveEaseOut) {
            self.alpha = 1
            self.transform = .identity
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.animateOut()
        }
    }
    
    @objc private func handleTap() {
        animateOut(fast: true)
    }
    
    private func animateOut(fast: Bool = false) {
        let duration = fast ? 0.15 : 0.3
        let targetTransform = fast ? CGAffineTransform(scaleX: 0.9, y: 0.9) : CGAffineTransform(translationX: 0, y: 20)
        
        UIView.animate(withDuration: duration, delay: 0, options: .curveEaseIn, animations: {
            self.alpha = 0
            self.transform = targetTransform
        }) { _ in
            self.removeFromSuperview()
        }
    }
}

extension UIViewController {
    func showToast(message: String) {
        ToastView.show(message: message, in: self.view, bottomAnchor: self.view.safeAreaLayoutGuide.bottomAnchor)
    }
}
