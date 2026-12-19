//
//  PlaybackManager.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 14/9/26.
//

import UIKit
import AVKit
import CoreMedia

class PlaybackManager {
    static let shared = PlaybackManager()
    
    func play(
        item: MediaItem,
        subtitleLang: String?,
        from viewController: UIViewController,
        loadingHandler: @escaping (Bool) -> Void,
        onFinishedPlaying: ((MediaItem) -> Void)? = nil
    ) {
        let isLocal = item.isOffline && item.localVideoPath != nil
        
        if isLocal {
            guard let localVideoURL = OfflineManager.shared.localVideoURL(for: item) else { return }
            
            if subtitleLang != nil, let localSubURL = OfflineManager.shared.localSubtitleURL(for: item) {
                prepareComposedPlayback(
                    for: item,
                    videoURL: localVideoURL,
                    subtitleURL: localSubURL,
                    isLocal: true,
                    from: viewController,
                    loadingHandler: loadingHandler,
                    onFinishedPlaying: onFinishedPlaying
                )
            } else {
                presentResumablePlayer(
                    for: item,
                    playerItem: AVPlayerItem(url: localVideoURL),
                    isLocal: true,
                    from: viewController,
                    onFinishedPlaying: onFinishedPlaying
                )
            }
        } else {
            guard let id = item.id, let baseURL = NetworkManager.baseURL else { return }
            let streamURL = NetworkManager.buildStreamURL(baseURL: baseURL, id: id)
            
            if let lang = subtitleLang {
                let subURL = NetworkManager.buildSubtitleURL(baseURL: baseURL, id: id, lang: lang)
                prepareComposedPlayback(
                    for: item,
                    videoURL: streamURL,
                    subtitleURL: subURL,
                    isLocal: false,
                    from: viewController,
                    loadingHandler: loadingHandler,
                    onFinishedPlaying: onFinishedPlaying
                )
            } else {
                loadingHandler(true)
                
                let asset = AVURLAsset(url: streamURL)
                Task {
                    _ = try? await asset.load(.isPlayable)
                    DispatchQueue.main.async {
                        loadingHandler(false)
                        self.presentResumablePlayer(
                            for: item,
                            playerItem: AVPlayerItem(asset: asset),
                            isLocal: false,
                            from: viewController,
                            onFinishedPlaying: onFinishedPlaying
                        )
                    }
                }
            }
        }
    }
    
    private func prepareComposedPlayback(
        for item: MediaItem,
        videoURL: URL,
        subtitleURL: URL,
        isLocal: Bool,
        from viewController: UIViewController,
        loadingHandler: @escaping (Bool) -> Void,
        onFinishedPlaying: ((MediaItem) -> Void)?
    ) {
        loadingHandler(true)
        
        Task {
            do {
                let localVTT: URL
                
                if isLocal {
                    localVTT = subtitleURL
                    
                    if !FileManager.default.fileExists(atPath: localVTT.path) {
                        print("Warning: Local subtitle file not found at path: \(localVTT.path)")
                    }
                } else {
                    let (tempFile, _) = try await URLSession.shared.download(from: subtitleURL)
                    localVTT = FileManager.default.temporaryDirectory.appendingPathComponent(subtitleURL.lastPathComponent + ".vtt")
                    try? FileManager.default.removeItem(at: localVTT)
                    try FileManager.default.copyItem(at: tempFile, to: localVTT)
                }
                
                let videoAsset = AVURLAsset(url: videoURL)
                let subtitleAsset = AVURLAsset(url: localVTT)
                
                let composition = AVMutableComposition()
                let duration = try await videoAsset.load(.duration)
                let timeRange = CMTimeRange(start: .zero, duration: duration)
                
                if let vTrack = try await videoAsset.loadTracks(withMediaType: .video).first {
                    let compVTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
                    try compVTrack?.insertTimeRange(timeRange, of: vTrack, at: .zero)
                }
                
                for audioTrack in try await videoAsset.loadTracks(withMediaType: .audio) {
                    let compATrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
                    try compATrack?.insertTimeRange(timeRange, of: audioTrack, at: .zero)
                }
                
                if let sTrack = try await subtitleAsset.loadTracks(withMediaType: .text).first {
                    let compSTrack = composition.addMutableTrack(withMediaType: .text, preferredTrackID: kCMPersistentTrackID_Invalid)
                    try compSTrack?.insertTimeRange(timeRange, of: sTrack, at: .zero)
                }
                
                let playerItem = AVPlayerItem(asset: composition)
                
                DispatchQueue.main.async {
                    loadingHandler(false)
                    self.presentResumablePlayer(
                        for: item,
                        playerItem: playerItem,
                        isLocal: isLocal,
                        from: viewController,
                        onFinishedPlaying: onFinishedPlaying
                    )
                }
                
            } catch {
                DispatchQueue.main.async {
                    loadingHandler(false)
                    let errorAlert = UIAlertController(title: "Playback Error", message: "Failed to compose media streams: \(error.localizedDescription)", preferredStyle: .alert)
                    errorAlert.addAction(UIAlertAction(title: "OK", style: .default))
                    viewController.present(errorAlert, animated: true)
                }
            }
        }
    }
    
    private func presentResumablePlayer(
        for item: MediaItem,
        playerItem: AVPlayerItem,
        isLocal: Bool,
        from viewController: UIViewController,
        onFinishedPlaying: ((MediaItem) -> Void)?
    ) {
        let titleMetadata = AVMutableMetadataItem()
        titleMetadata.identifier = .commonIdentifierTitle
        titleMetadata.value = (item.title ?? "Unknown Video Title") as NSString
        titleMetadata.extendedLanguageTag = "und"
        
        playerItem.externalMetadata = [titleMetadata]
        
        let player = AVPlayer(playerItem: playerItem)
        let speed = isLocal ? ConfigManager.shared.defaultPlaybackSpeed : ConfigManager.shared.defaultStreamPlaybackSpeed
        player.defaultRate = speed
        
        let vc = ResumablePlayerViewController()
        vc.initialiseSpeed(speed)
        vc.player = player
        vc.mediaItem = item
        vc.onFinishedPlaying = onFinishedPlaying
        
        if item.lastPlaybackTime > 0 {
            let targetTime = CMTime(seconds: item.lastPlaybackTime, preferredTimescale: 600)
            player.seek(to: targetTime)
        }
        
        Task {
            let isPortraitVideo = await determineIfPortrait(asset: playerItem.asset)
            DispatchQueue.main.async {
                vc.isPortraitVideo = isPortraitVideo
                viewController.present(vc, animated: true) {
                    player.play()
                    player.rate = speed
                }
            }
        }
    }
    
    private func determineIfPortrait(asset: AVAsset) async -> Bool {
        do {
            guard let track = try await asset.loadTracks(withMediaType: .video).first else { return false }
            
            let size = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            
            // NOTE: A transform where 'a' and 'd' are 0 means the video is rotated 90 or 270 degrees
            let isRotated = (transform.a == 0 && transform.d == 0)
            let actualWidth = isRotated ? size.height : size.width
            let actualHeight = isRotated ? size.width : size.height
            
            return actualHeight > actualWidth
        } catch {
            return false
        }
    }
}
