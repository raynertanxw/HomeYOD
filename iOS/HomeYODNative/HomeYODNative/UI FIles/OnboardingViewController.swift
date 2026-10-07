//
//  OnboardingViewController.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import UIKit

class OnboardingViewController: UIViewController {
    
    private let titleLabel: UILabel = {
        let title = UILabel()
        title.text = "HomeYOD Setup"
        title.font = .systemFont(ofSize: 24, weight: .bold)
        title.textAlignment = .center
        return title
    }()
    
    private let subtitleLabel: UILabel = {
        let subtitle = UILabel()
        subtitle.text = "This requires your own self hosted HomeYOD server"
        subtitle.font = .systemFont(ofSize: 14, weight: .regular)
        subtitle.textColor = .secondaryLabel
        subtitle.textAlignment = .center
        subtitle.numberOfLines = 0
        return subtitle
    }()
    
    private let schemeControl: UISegmentedControl = {
        let scheme = UISegmentedControl(items: ["http", "https"])
        scheme.selectedSegmentIndex = 0
        return scheme
    }()
    
    private let hostField: UITextField = {
        let host = UITextField()
        host.placeholder = "Tailscale Magic DNS (e.g. server.tail-net.ts.net)"
        host.borderStyle = .roundedRect
        host.autocapitalizationType = .none
        host.autocorrectionType = .no
        return host
    }()
    
    private let portField: UITextField = {
        let port = UITextField()
        port.placeholder = "Port (e.g. 8080)"
        port.borderStyle = .roundedRect
        port.keyboardType = .numberPad
        return port
    }()
    
    private let saveButton: UIButton = {
        let save = UIButton(type: .system)
        save.setTitle("Save & Connect", for: .normal)
        save.backgroundColor = .systemBlue
        save.setTitleColor(.white, for: .normal)
        save.layer.cornerRadius = 8
        return save
    }()
    
    private lazy var mainStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, schemeControl, hostField, portField, saveButton])
        stack.axis = .vertical
        stack.spacing = 16
        stack.setCustomSpacing(8, after: titleLabel)
        stack.setCustomSpacing(32, after: subtitleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    var onComplete: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        isModalInPresentation = true // NOTE: Prevent swipe-to-dismiss
        
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

        view.addSubview(mainStack)
        
        NSLayoutConstraint.activate([
            mainStack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            mainStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            mainStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            
            saveButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    @objc private func saveTapped() {
        guard let host = hostField.text, !host.isEmpty,
              let port = portField.text, !port.isEmpty else {
            
            let alert = UIAlertController(title: "Error", message: "Please enter both host and port.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        let config = ConfigManager.shared
        config.scheme = schemeControl.titleForSegment(at: schemeControl.selectedSegmentIndex) ?? "http"
        config.host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        config.port = port.trimmingCharacters(in: .whitespacesAndNewlines)
        
        onComplete?()
    }
}
