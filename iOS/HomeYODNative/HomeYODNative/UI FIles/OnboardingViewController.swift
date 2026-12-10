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
        host.returnKeyType = .next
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
    
    private let scrollView: UIScrollView = {
        let scroll = UIScrollView()
        scroll.keyboardDismissMode = .interactive
        scroll.alwaysBounceVertical = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        return scroll
    }()
    
    private let contentView: UIView = {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()
    
    private var activeField: UIView?
    
    var onComplete: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupKeyboardObservers()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        isModalInPresentation = true // NOTE: Prevent swipe-to-dismiss
        
        hostField.delegate = self
        portField.delegate = self
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(mainStack)
        
        let safe = view.safeAreaLayoutGuide
        let minHeightConstraint = contentView.heightAnchor.constraint(greaterThanOrEqualTo: safe.heightAnchor)
        let centerYConstraint = mainStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        centerYConstraint.priority = .defaultHigh
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            minHeightConstraint,
            
            mainStack.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 24),
            mainStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -24),
            centerYConstraint,
            mainStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 32),
            mainStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -32),
            
            saveButton.heightAnchor.constraint(equalToConstant: 50)
        ])
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
    }
    
    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillChangeFrame(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    @objc private func keyboardWillChangeFrame(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let endFrameValue = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        
        let endFrameInView = view.convert(endFrameValue.cgRectValue, from: nil)
        let intersection = view.bounds.intersection(endFrameInView)
        let bottomInset = intersection.isNull ? 0 : max(0, intersection.height - view.safeAreaInsets.bottom)
        
        let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0.25
        let curveRaw = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? UInt(UIView.AnimationCurve.easeInOut.rawValue)
        let options = UIView.AnimationOptions(rawValue: curveRaw << 16)
        
        UIView.animate(withDuration: duration, delay: 0, options: options) {
            self.scrollView.contentInset.bottom = bottomInset
            self.scrollView.verticalScrollIndicatorInsets.bottom = bottomInset
            self.view.layoutIfNeeded()
        } completion: { _ in
            if let activeField = self.activeField, bottomInset > 0 {
                let rectInScroll = activeField.convert(activeField.bounds.insetBy(dx: 0, dy: -16), to: self.scrollView)
                self.scrollView.scrollRectToVisible(rectInScroll, animated: true)
            }
        }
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

extension OnboardingViewController: UITextFieldDelegate {
    func textFieldDidBeginEditing(_ textField: UITextField) {
        activeField = textField
    }
    
    func textFieldDidEndEditing(_ textField: UITextField) {
        if activeField == textField {
            activeField = nil
        }
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == hostField {
            portField.becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
        }
        return true
    }
}
