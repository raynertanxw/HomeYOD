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
    
    deinit {
        NotificationCenter.default.removeObserver(self)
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
    }
    
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }

    @objc private func handleSwipeRight(_ gesture: UISwipeGestureRecognizer) {
        guard gesture.state == .ended,
              let player = player,
              player.rate > 0 else { return }

        let isLocal = mediaItem?.isOffline == true && mediaItem?.localVideoPath != nil
        let maxRate: Float = isLocal ? 10.0 : 2.0
        
        let nextRate = min(player.rate + 0.25, maxRate)
        if player.rate < nextRate {
            player.rate = nextRate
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

        let isLocal = mediaItem?.isOffline == true && mediaItem?.localVideoPath != nil
        let minRate: Float = 0.25
        
        let nextRate = max(player.rate - 0.25, minRate)
        if player.rate > nextRate {
            player.rate = nextRate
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
