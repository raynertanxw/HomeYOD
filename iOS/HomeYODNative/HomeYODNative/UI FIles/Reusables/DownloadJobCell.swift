//
//  DownloadJobCell.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import UIKit

class DownloadJobCell: UITableViewCell {
    static let identifier = "DownloadJobCell"
    
    private let titleLabel: UILabel = {
        let title = UILabel()
        title.font = .systemFont(ofSize: 16, weight: .semibold)
        title.lineBreakMode = .byTruncatingTail
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return title
    }()
    
    private let urlLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 10, weight: .regular)
        label.textColor = .systemBlue
        label.lineBreakMode = .byTruncatingMiddle
        label.isUserInteractionEnabled = true
        return label
    }()
    
    private let statusLabel: UILabel = {
        let status = UILabel()
        status.font = .systemFont(ofSize: 12, weight: .medium)
        status.textColor = .secondaryLabel
        return status
    }()
    
    private let descriptionLabel: UILabel = {
        let speed = UILabel()
        speed.font = .systemFont(ofSize: 12, weight: .regular)
        speed.textColor = .secondaryLabel
        speed.textAlignment = .right
        return speed
    }()
    
    private let progressBar: UIProgressView = {
        let bar = UIProgressView(progressViewStyle: .default)
        bar.trackTintColor = .systemGray5
        bar.progressTintColor = .systemIndigo
        return bar
    }()
    
    private let cancelButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle("Cancel", for: .normal)
        btn.setTitleColor(.systemRed, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        btn.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        btn.setContentCompressionResistancePriority(.required, for: .horizontal)
        return btn
    }()
    
    var onCancel: (() -> Void)?
    @objc private func cancelTapped() {
        onCancel?()
    }
    
    var onURLCopied: (() -> Void)?
    @objc private func urlTapped() {
        guard let urlText = urlLabel.text, !urlText.isEmpty, urlText.starts(with: "http") else { return }
        UIPasteboard.general.string = urlText
        onURLCopied?() // NOTE: For DownloaderVC to show toast
    }
    
    private lazy var mainStack: UIStackView = {
        let headerStack = UIStackView(arrangedSubviews: [titleLabel, cancelButton])
        headerStack.spacing = 8
        
        let metaStack = UIStackView(arrangedSubviews: [statusLabel, descriptionLabel])
        metaStack.spacing = 8
        
        let stack = UIStackView(arrangedSubviews: [headerStack, urlLabel, metaStack, progressBar])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    private func setupUI() {
        backgroundColor = .secondarySystemGroupedBackground
        selectionStyle = .none
        
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(urlTapped))
        urlLabel.addGestureRecognizer(tapGesture)
        
        contentView.addSubview(mainStack)
        
        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            mainStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            mainStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        ])
    }
    
    func configure(with job: DownloadJob) {
        titleLabel.text = job.title ?? "Initializing..."
        progressBar.progress = Float((job.progress ?? 0) / 100.0)
        urlLabel.text = job.source_url ?? "URL not available"
        
        let stage = (job.stage ?? "queued").lowercased()
        let pct = String(format: "%.1f", job.progress ?? 0)
        
        cancelButton.isHidden = !["queued", "inspecting", "downloading", "processing"].contains(stage)
        
        switch stage {
        case "cancelled":
            statusLabel.text = "CANCELLED (\(pct)%)"
            progressBar.progressTintColor = .systemRed.withAlphaComponent(0.5)
            descriptionLabel.text = job.message ?? "User cancelled"
        case "failed":
            statusLabel.text = "FAILED (\(pct)%)"
            progressBar.progressTintColor = .systemRed
            descriptionLabel.text = job.message ?? "Error"
        case "downloading":
            statusLabel.text = "DOWNLOADING: \(pct)%"
            progressBar.progressTintColor = .systemIndigo
            descriptionLabel.text = "Extracting streams..."
        case "processing":
            statusLabel.text = "PROCESSING: \(pct)%"
            progressBar.progressTintColor = .systemIndigo
            descriptionLabel.text = job.message ?? "Remuxing..."
        case "completed":
            statusLabel.text = "COMPLETED"
            progressBar.progressTintColor = .systemGreen
            descriptionLabel.text = ""
            progressBar.progress = 1.0
        default:
            statusLabel.text = "\(stage.uppercased())..."
            descriptionLabel.text = ""
            progressBar.progressTintColor = .systemIndigo
        }
    }

}
