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
