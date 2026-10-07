//
//  OfflineBadgeView.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 10/9/26.
//

import UIKit

class OfflineBadgeView: UIVisualEffectView {
    
    init() {
        super.init(effect: UIBlurEffect(style: .systemMaterialLight))
        setupView()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }
    
    private func setupView() {
        layer.cornerRadius = 14
        clipsToBounds = true
        translatesAutoresizingMaskIntoConstraints = false
        isHidden = true
        
        let config = UIImage.SymbolConfiguration(pointSize: 12, weight: .black)
        let image = UIImage(systemName: "checkmark", withConfiguration: config)
        let iconView = UIImageView(image: image)
        iconView.tintColor = .systemGreen
        iconView.translatesAutoresizingMaskIntoConstraints = false
        
        contentView.addSubview(iconView)
        
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }
}
