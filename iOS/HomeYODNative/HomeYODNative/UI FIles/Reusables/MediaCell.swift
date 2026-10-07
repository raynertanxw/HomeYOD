//
//  MediaCell.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import UIKit

class MediaCell: UICollectionViewCell {
    static let identifier = "MediaCell"
    
    private let thumbnailImageView: UIImageView = {
        let thumb = UIImageView()
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.backgroundColor = .black
        thumb.translatesAutoresizingMaskIntoConstraints = false
        return thumb
    }()
    
    private let durationLabel: UILabel = {
        let duration = UILabel()
        duration.textColor = .white
        duration.font = .systemFont(ofSize: 11, weight: .semibold)
        duration.translatesAutoresizingMaskIntoConstraints = false
        return duration
    }()
    
    private lazy var durationBadge: UIView = {
        let badge = UIView()
        badge.backgroundColor = UIColor.black.withAlphaComponent(0.8)
        badge.layer.cornerRadius = 4
        badge.addSubview(durationLabel)
        badge.translatesAutoresizingMaskIntoConstraints = false
        return badge
    }()
    
    private let titleLabel: UILabel = {
        let title = UILabel()
        title.font = .systemFont(ofSize: 16, weight: .semibold)
        title.numberOfLines = 2
        let twoLineHeight = title.font.lineHeight * 2 + 4
        title.translatesAutoresizingMaskIntoConstraints = false
        title.heightAnchor.constraint(equalToConstant: twoLineHeight).isActive = true
        return title
    }()
    
    private let uploaderLabel: UILabel = {
        let uploader = UILabel()
        uploader.font = .systemFont(ofSize: 12, weight: .regular)
        uploader.textColor = .secondaryLabel
        uploader.lineBreakMode = .byTruncatingTail
        return uploader
    }()
    
    private let sizeLabel: UILabel = {
        let size = UILabel()
        size.font = .systemFont(ofSize: 12, weight: .regular)
        size.textColor = .secondaryLabel
        size.textAlignment = .right
        return size
    }()
    
    private lazy var infoStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [titleLabel, uploaderLabel, sizeLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    private let thumbnailDimmingView = {
        let dim = UIView()
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        dim.translatesAutoresizingMaskIntoConstraints = false
        return dim
    }()
    
    private let activitySpinner = {
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.hidesWhenStopped = true
        spinner.color = .white
        spinner.translatesAutoresizingMaskIntoConstraints = false
        return spinner
    }()
    
    private let offlineBadge: OfflineBadgeView = {
        let badge = OfflineBadgeView()
        badge.translatesAutoresizingMaskIntoConstraints = false
        return badge
    }()
    
    private let progressBar: FlatAnimatedProgressView = {
        let bar = FlatAnimatedProgressView()
        bar.translatesAutoresizingMaskIntoConstraints = false
        return bar
    }()
    
    private var currentItemID: String?
    private var currentImageURL: URL?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        
        NotificationCenter.default.addObserver(self, selector: #selector(handleProgress), name: .offlineProgress, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleCompleted), name: .offlineCompleted, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleCancelled), name: .offlineCancelled, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    private func setupUI() {
        contentView.backgroundColor = .secondarySystemGroupedBackground
        contentView.layer.cornerRadius = 10
        contentView.clipsToBounds = true
        
        offlineBadge.isHidden = true
        progressBar.isHidden = true
        thumbnailDimmingView.isHidden = true
        activitySpinner.isHidden = true
        
        contentView.addSubview(thumbnailImageView)
        contentView.addSubview(thumbnailDimmingView)
        contentView.addSubview(activitySpinner)
        contentView.addSubview(durationBadge)
        contentView.addSubview(infoStack)
        contentView.addSubview(offlineBadge)
        contentView.addSubview(progressBar)
        
        NSLayoutConstraint.activate([
            thumbnailImageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            thumbnailImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            thumbnailImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            thumbnailImageView.heightAnchor.constraint(equalTo: thumbnailImageView.widthAnchor, multiplier: 9.0/16.0),
            
            durationLabel.topAnchor.constraint(equalTo: durationBadge.topAnchor, constant: 2),
            durationLabel.bottomAnchor.constraint(equalTo: durationBadge.bottomAnchor, constant: -2),
            durationLabel.leadingAnchor.constraint(equalTo: durationBadge.leadingAnchor, constant: 6),
            durationLabel.trailingAnchor.constraint(equalTo: durationBadge.trailingAnchor, constant: -6),
            
            durationBadge.bottomAnchor.constraint(equalTo: thumbnailImageView.bottomAnchor, constant: -8),
            durationBadge.trailingAnchor.constraint(equalTo: thumbnailImageView.trailingAnchor, constant: -8),
            
            infoStack.topAnchor.constraint(equalTo: thumbnailImageView.bottomAnchor, constant: 8),
            infoStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            infoStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            infoStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8),
            
            offlineBadge.topAnchor.constraint(equalTo: thumbnailImageView.topAnchor, constant: 8),
            offlineBadge.leadingAnchor.constraint(equalTo: thumbnailImageView.leadingAnchor, constant: 8),
            offlineBadge.widthAnchor.constraint(equalToConstant: 28),
            offlineBadge.heightAnchor.constraint(equalToConstant: 28),
            
            progressBar.bottomAnchor.constraint(equalTo: thumbnailImageView.bottomAnchor),
            progressBar.leadingAnchor.constraint(equalTo: thumbnailImageView.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: thumbnailImageView.trailingAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 12),
            
            thumbnailDimmingView.topAnchor.constraint(equalTo: thumbnailImageView.topAnchor),
            thumbnailDimmingView.bottomAnchor.constraint(equalTo: thumbnailImageView.bottomAnchor),
            thumbnailDimmingView.leadingAnchor.constraint(equalTo: thumbnailImageView.leadingAnchor),
            thumbnailDimmingView.trailingAnchor.constraint(equalTo: thumbnailImageView.trailingAnchor),
            
            activitySpinner.centerXAnchor.constraint(equalTo: thumbnailImageView.centerXAnchor),
            activitySpinner.centerYAnchor.constraint(equalTo: thumbnailImageView.centerYAnchor),
            activitySpinner.widthAnchor.constraint(equalToConstant: 44),
            activitySpinner.heightAnchor.constraint(equalToConstant: 44),
        ])
    }
    
    func configure(with item: MediaItem) {
        currentItemID = item.id
        
        titleLabel.text = item.title
        uploaderLabel.text = item.uploader
        
        let mbSize = Double(item.fileSize) / (1024 * 1024)
        sizeLabel.text = String(format: "%.1f MB", mbSize)
        
        let mins = Int(item.duration) / 60
        let secs = Int(item.duration) % 60
        durationLabel.text = String(format: "%d:%02d", mins, secs)
        
        offlineBadge.isHidden = !item.isOffline
        
        if let id = item.id, let activeProgress = OfflineManager.shared.activeDownloads[id] {
            progressBar.isHidden = false
            progressBar.progress = activeProgress
            thumbnailDimmingView.isHidden = false
            activitySpinner.startAnimating()
        } else {
            progressBar.isHidden = true
            thumbnailDimmingView.isHidden = true
            activitySpinner.stopAnimating()
        }
        
        thumbnailImageView.image = nil
        if let id = item.id, let baseURL = NetworkManager.baseURL {
            let thumbURL = NetworkManager.buildThumbnailURL(baseURL: baseURL, id: id)
            loadImage(from: thumbURL, id: id)
        }
    }
    
    @objc private func handleProgress(_ notification: Notification) {
        guard let id = notification.userInfo?["id"] as? String,
              id == currentItemID,
              let progress = notification.userInfo?["progress"] as? Float else { return }
        
        progressBar.isHidden = false
        progressBar.progress = progress
        thumbnailDimmingView.isHidden = false
        if !activitySpinner.isAnimating {
            activitySpinner.startAnimating()
        }
    }
    
    @objc private func handleCompleted(_ notification: Notification) {
        guard let id = notification.userInfo?["id"] as? String, id == currentItemID else { return }
        progressBar.isHidden = true
        thumbnailDimmingView.isHidden = true
        activitySpinner.stopAnimating()
        offlineBadge.isHidden = false
    }
    
    @objc private func handleCancelled(_ notification: Notification) {
        guard let id = notification.userInfo?["id"] as? String, id == currentItemID else { return }
        progressBar.isHidden = true
        thumbnailDimmingView.isHidden = true
        activitySpinner.stopAnimating()
        offlineBadge.isHidden = true
    }
    
    private func loadImage(from url: URL, id: String) {
        currentImageURL = url
        let localFileURL = OfflineManager.shared.localThumbnailURL(for: id)
        
        if let data = try? Data(contentsOf: localFileURL), let image = UIImage(data: data) {
            self.thumbnailImageView.image = image
            return
        }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self, let data = data, let image = UIImage(data: data) else { return }
            
            try? data.write(to: localFileURL)
            
            DispatchQueue.main.async {
                if self.currentImageURL == url {
                    self.thumbnailImageView.image = image
                }
            }
        }.resume()
    }
}
