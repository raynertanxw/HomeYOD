//
//  ResumablePlayerViewController.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 14/9/26.
//

import UIKit
import AVKit

class ResumablePlayerViewController: AVPlayerViewController, UIGestureRecognizerDelegate {
    var mediaItem: MediaItem?
    var isPortraitVideo: Bool = false
    var onFinishedPlaying: ((MediaItem) -> Void)?
    
    private var didFinishToEnd = false
    private var lastActiveRate: Float = ConfigManager.shared.defaultPlaybackSpeed
    private var pausedRate: Float?
    private var didChangeRateWhilePaused = false
    private var isRestoringPausedRate = false
    private var rateObservation: NSKeyValueObservation?
    private var statusObservation: NSKeyValueObservation?
    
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
        
        let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeRight))
        swipeRight.direction = .right
        swipeRight.cancelsTouchesInView = false
        swipeRight.delegate = self
        view.addGestureRecognizer(swipeRight)
        
        let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeLeft))
        swipeLeft.direction = .left
        swipeLeft.cancelsTouchesInView = false
        swipeLeft.delegate = self
        view.addGestureRecognizer(swipeLeft)
        
        setupPlayerObservers()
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
        
        if player.rate > 0 {
            lastActiveRate = player.rate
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
                if let cached = self.pausedRate,
                   !self.didChangeRateWhilePaused,
                   cached > 2.0,
                   abs(player.rate - cached) > 0.01 {
                    self.isRestoringPausedRate = true
                    player.rate = cached
                    self.lastActiveRate = cached
                    self.isRestoringPausedRate = false
                } else if player.rate > 0 {
                    self.lastActiveRate = player.rate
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
                    // User explicitly picked a speed while paused; resume at that new rate
                    self.pausedRate = newRate
                    self.didChangeRateWhilePaused = true
                    self.lastActiveRate = newRate
                }
            } else if newRate > 0 {
                self.lastActiveRate = newRate
            }
        }
    }
    
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }

    @objc private func handleSwipeRight(_ gesture: UISwipeGestureRecognizer) {
        guard gesture.state == .ended,
              let player = player,
              player.rate > 0 else { return }

        let isLocal = mediaItem?.isOffline == true && mediaItem?.localVideoPath != nil
        let maxRate: Float = isLocal ? 5.0 : 2.0
        
        let nextRate = min(player.rate + 0.25, maxRate)
        if player.rate < nextRate {
            player.rate = nextRate
            lastActiveRate = nextRate
            showToast(message: String(format: "Speed: %.3gx", nextRate))
        } else {
            if isLocal {
                showToast(message: String(format: "Speed: %.3gx (MAX)", player.rate), duration: 1.5)
            } else {
                showToast(message: String(format: "Speed: %.3gx (STREAM MAX)", player.rate), duration: 1.5)
            }
        }
    }
    
    @objc private func handleSwipeLeft(_ gesture: UISwipeGestureRecognizer) {
        guard gesture.state == .ended,
              let player = player,
              player.rate > 0 else { return }

        let minRate: Float = 0.25
        
        let nextRate = max(player.rate - 0.25, minRate)
        if player.rate > nextRate {
            player.rate = nextRate
            lastActiveRate = nextRate
            showToast(message: String(format: "Speed: %.3gx", nextRate))
        } else {
            showToast(message: String(format: "Speed: %.3gx (MIN)", player.rate), duration: 1.5)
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
