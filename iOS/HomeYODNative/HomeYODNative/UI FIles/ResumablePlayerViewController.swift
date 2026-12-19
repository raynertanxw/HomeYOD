//
//  ResumablePlayerViewController.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 14/9/26.
//

import UIKit
import AVKit

class ResumablePlayerViewController: AVPlayerViewController {
    var mediaItem: MediaItem?
    var isPortraitVideo: Bool = false
    var onFinishedPlaying: ((MediaItem) -> Void)?
    
    private let maxEdgeWidth: CGFloat = 80.0
    private let leftFraction: CGFloat = 1.0 / 5.0
    private let rightFraction: CGFloat = 1.0 / 5.0
    private let heightFraction: CGFloat = 2.0 / 5.0
    
    private var leftZoneWidthConstraint: NSLayoutConstraint?
    private var rightZoneWidthConstraint: NSLayoutConstraint?
    private var leftZoneHeightConstraint: NSLayoutConstraint?
    private var rightZoneHeightConstraint: NSLayoutConstraint?
    
    private let leftSpeedZoneView: UIView = {
        let v = UIView()
        v.backgroundColor = .clear
        v.alpha = 1.0
        v.isUserInteractionEnabled = true
        return v
    }()
    
    private let rightSpeedZoneView: UIView = {
        let v = UIView()
        v.backgroundColor = .clear
        v.alpha = 1.0
        v.isUserInteractionEnabled = true
        return v
    }()
    
    private var didFinishToEnd = false
    private var lastActiveRate: Float = 1.0
    private var pausedRate: Float?
    private var didChangeRateWhilePaused = false
    private var isRestoringPausedRate = false
    private var rateObservation: NSKeyValueObservation?
    private var statusObservation: NSKeyValueObservation?
    
    private var isLocalPlayback: Bool {
        return mediaItem?.isOffline == true && mediaItem?.localVideoPath != nil
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        rateObservation?.invalidate()
        statusObservation?.invalidate()
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(playerDidFinishPlaying(_:)),
            name: .AVPlayerItemDidPlayToEndTime,
            object: nil
        )
        
        setupSpeedZoneOverlays()
        setupPlayerObservers()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
        let width = view.bounds.width
        let height = view.bounds.height
        if width > 0 {
            leftZoneWidthConstraint?.constant = min(width * leftFraction, maxEdgeWidth)
            rightZoneWidthConstraint?.constant = min(width * rightFraction, maxEdgeWidth)
        }
        if height > 0 {
            let zoneHeight = height * heightFraction
            leftZoneHeightConstraint?.constant = zoneHeight
            rightZoneHeightConstraint?.constant = zoneHeight
        }
        
        view.bringSubviewToFront(leftSpeedZoneView)
        view.bringSubviewToFront(rightSpeedZoneView)
    }
    
    func initialiseSpeed(_ speed: Float) { lastActiveRate = speed }
    
    private func setupSpeedZoneOverlays() {
        leftSpeedZoneView.translatesAutoresizingMaskIntoConstraints = false
        rightSpeedZoneView.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(leftSpeedZoneView)
        view.addSubview(rightSpeedZoneView)
        
        let initialWidth = view.bounds.width > 0 ? view.bounds.width : 390
        let initialHeight = view.bounds.height > 0 ? view.bounds.height : 844
        let initialZoneHeight = initialHeight * heightFraction
        
        let leftW = leftSpeedZoneView.widthAnchor.constraint(equalToConstant: min(initialWidth * leftFraction, maxEdgeWidth))
        let rightW = rightSpeedZoneView.widthAnchor.constraint(equalToConstant: min(initialWidth * rightFraction, maxEdgeWidth))
        let leftH = leftSpeedZoneView.heightAnchor.constraint(equalToConstant: initialZoneHeight)
        let rightH = rightSpeedZoneView.heightAnchor.constraint(equalToConstant: initialZoneHeight)
        
        leftZoneWidthConstraint = leftW
        rightZoneWidthConstraint = rightW
        leftZoneHeightConstraint = leftH
        rightZoneHeightConstraint = rightH
        
        NSLayoutConstraint.activate([
            leftSpeedZoneView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            leftSpeedZoneView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            leftW,
            leftH,
            
            rightSpeedZoneView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            rightSpeedZoneView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            rightW,
            rightH
        ])
        
        let leftDoubleTap = UITapGestureRecognizer(target: self, action: #selector(handleLeftDoubleTap(_:)))
        leftDoubleTap.numberOfTapsRequired = 2
        leftDoubleTap.cancelsTouchesInView = true
        leftSpeedZoneView.addGestureRecognizer(leftDoubleTap)
        
        let rightDoubleTap = UITapGestureRecognizer(target: self, action: #selector(handleRightDoubleTap(_:)))
        rightDoubleTap.numberOfTapsRequired = 2
        rightDoubleTap.cancelsTouchesInView = true
        rightSpeedZoneView.addGestureRecognizer(rightDoubleTap)
    }
    
    override var player: AVPlayer? {
        didSet {
            setupPlayerObservers()
        }
    }
    
    private func setupPlayerObservers() {
        rateObservation?.invalidate()
        statusObservation?.invalidate()
        
        guard let player = player else { return }
        
        let maxAllowed: Float = isLocalPlayback ? 5.0 : 2.0
        if player.rate > 0 {
            lastActiveRate = min(player.rate, maxAllowed)
        }
        
        statusObservation = player.observe(\.timeControlStatus, options: [.initial, .old, .new]) { [weak self] player, _ in
            guard let self = self else { return }
            switch player.timeControlStatus {
            case .paused:
                if self.lastActiveRate > 0 {
                    self.pausedRate = self.lastActiveRate
                    self.didChangeRateWhilePaused = false
                }
            case .playing:
                let cap: Float = self.isLocalPlayback ? 5.0 : 2.0
                if let cached = self.pausedRate, !self.didChangeRateWhilePaused {
                    let targetRate = min(cached, cap)
                    if abs(player.rate - targetRate) > 0.01 {
                        self.isRestoringPausedRate = true
                        player.rate = targetRate
                        self.isRestoringPausedRate = false
                    }
                    self.lastActiveRate = targetRate
                } else if !self.isLocalPlayback && player.rate > 2.0 {
                    self.isRestoringPausedRate = true
                    player.rate = 2.0
                    self.isRestoringPausedRate = false
                    self.lastActiveRate = 2.0
                } else if player.rate > 0 {
                    self.lastActiveRate = min(player.rate, cap)
                }
                self.pausedRate = nil
                self.didChangeRateWhilePaused = false
            case .waitingToPlayAtSpecifiedRate:
                break
            @unknown default:
                break
            }
        }
        
        rateObservation = player.observe(\.rate, options: [.old, .new]) { [weak self] player, change in
            guard let self = self, !self.isRestoringPausedRate else { return }
            let newRate = change.newValue ?? player.rate
            
            if player.timeControlStatus == .paused {
                if newRate == 0, let oldRate = change.oldValue, oldRate > 0 {
                    self.pausedRate = oldRate
                } else if newRate > 0 {
                    let clampedRate = self.isLocalPlayback ? min(newRate, 5.0) : min(newRate, 2.0)
                    self.pausedRate = clampedRate
                    self.didChangeRateWhilePaused = true
                    self.lastActiveRate = clampedRate
                }
            } else if newRate > 0 {
                if !self.isLocalPlayback && newRate > 2.0 {
                    self.isRestoringPausedRate = true
                    player.rate = 2.0
                    self.isRestoringPausedRate = false
                    self.lastActiveRate = 2.0
                } else {
                    self.lastActiveRate = newRate
                }
            }
        }
    }
    
    @objc private func handleLeftDoubleTap(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended,
              let player = player else { return }
        decreaseSpeed(for: player)
    }
    
    @objc private func handleRightDoubleTap(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended,
              let player = player else { return }
        increaseSpeed(for: player)
    }
    
    private func increaseSpeed(for player: AVPlayer) {
        let isLocal = isLocalPlayback
        let maxRate: Float = isLocal ? 5.0 : 2.0
        let baseRate = player.rate > 0 ? player.rate : (pausedRate ?? lastActiveRate)
        
        let nextRate = min(baseRate + 0.25, maxRate)
        if baseRate < nextRate {
            if player.timeControlStatus == .paused {
                pausedRate = nextRate
                didChangeRateWhilePaused = true
            } else {
                player.rate = nextRate
            }
            lastActiveRate = nextRate
            showToast(message: String(format: "Speed: %.3gx", nextRate))
        } else {
            let reportedRate = player.rate > 0 ? player.rate : baseRate
            if isLocal {
                showToast(message: String(format: "Speed: %.3gx (MAX)", reportedRate), duration: 1.5)
            } else {
                showToast(message: String(format: "Speed: %.3gx (STREAM MAX)", reportedRate), duration: 1.5)
            }
        }
    }
    
    private func decreaseSpeed(for player: AVPlayer) {
        let minRate: Float = 0.25
        let baseRate = player.rate > 0 ? player.rate : (pausedRate ?? lastActiveRate)
        
        let nextRate = max(baseRate - 0.25, minRate)
        if baseRate > nextRate {
            if player.timeControlStatus == .paused {
                pausedRate = nextRate
                didChangeRateWhilePaused = true
            } else {
                player.rate = nextRate
            }
            lastActiveRate = nextRate
            showToast(message: String(format: "Speed: %.3gx", nextRate))
        } else {
            let reportedRate = player.rate > 0 ? player.rate : baseRate
            showToast(message: String(format: "Speed: %.3gx (MIN)", reportedRate), duration: 1.5)
        }
    }
    
    @objc private func playerDidFinishPlaying(_ notification: Notification) {
        guard ConfigManager.shared.autoDismissAfterPlayed,
              let endedItem = notification.object as? AVPlayerItem,
              endedItem == player?.currentItem else { return }
        
        didFinishToEnd = true
        
        if let item = mediaItem {
            item.lastPlaybackTime = 0
            CoreDataHelper.shared.saveContext()
        }
        
        dismiss(animated: true) { [weak self] in
            guard let item = self?.mediaItem else { return }
            self?.onFinishedPlaying?(item)
        }
    }
    
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        guard ConfigManager.shared.smartRotateEnabled else {
            return .allButUpsideDown
        }
        
        return isPortraitVideo ? .portrait : .landscape
    }
    
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation {
        guard ConfigManager.shared.smartRotateEnabled else {
            if let windowScene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                return windowScene.interfaceOrientation
            }
            return super.preferredInterfaceOrientationForPresentation
        }
        
        if isPortraitVideo {
            return .portrait
        } else {
            return ConfigManager.shared.preferLandscapeRight ? .landscapeRight : .landscapeLeft
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        guard !didFinishToEnd, let item = mediaItem, let player = player else { return }
        
        let currentTime = player.currentTime().seconds
        let duration = player.currentItem?.duration.seconds ?? 0
        
        if !currentTime.isNaN {
            if duration > 0 && (duration - currentTime) < 5.0 {
                item.lastPlaybackTime = 0
            } else {
                item.lastPlaybackTime = currentTime
            }
            CoreDataHelper.shared.saveContext()
        }
    }
}
