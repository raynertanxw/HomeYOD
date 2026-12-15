//
//  LibraryViewController.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import UIKit

class LibraryViewController: UIViewController, UISearchBarDelegate, UICollectionViewDataSource, UICollectionViewDelegate, UIGestureRecognizerDelegate {
    
    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewCompositionalLayout { (sectionIndex, layoutEnvironment) -> NSCollectionLayoutSection? in
            let containerWidth = layoutEnvironment.container.effectiveContentSize.width
            let minimumItemWidth: CGFloat = 200
            let columns = max(1, Int(containerWidth / minimumItemWidth))
            
            let itemSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0 / CGFloat(columns)), heightDimension: .fractionalHeight(1.0))
            let item = NSCollectionLayoutItem(layoutSize: itemSize)
            
            let groupHeight: CGFloat = (containerWidth / CGFloat(columns)) * (9.0/16.0) + 80
            let groupSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0), heightDimension: .absolute(groupHeight))
            
            let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
            group.interItemSpacing = .fixed(16)
            
            let section = NSCollectionLayoutSection(group: group)
            section.interGroupSpacing = 16
            section.contentInsets = NSDirectionalEdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
            
            return section
        }
        
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .systemGroupedBackground
        cv.keyboardDismissMode = .onDrag
        cv.register(MediaCell.self, forCellWithReuseIdentifier: MediaCell.identifier)
        
        return cv
    }()
    
    private let searchBar: UISearchBar = {
        let sb = UISearchBar()
        sb.placeholder = "Search library..."
        sb.searchBarStyle = .minimal
        return sb
    }()
    
    private let filterButton: UIButton = {
        let btn = UIButton(type: .system)
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 26, weight: .regular)
        let image = UIImage(systemName: "arrow.down.circle", withConfiguration: symbolConfig)
        btn.setImage(image, for: .normal)
        btn.contentHorizontalAlignment = .fill
        btn.contentVerticalAlignment = .fill
        btn.imageView?.contentMode = .scaleAspectFit
        return btn
    }()
    
    private let playbackLoadingView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        view.layer.cornerRadius = 12
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.color = .white
        spinner.startAnimating()
        spinner.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            view.widthAnchor.constraint(equalToConstant: 80),
            view.heightAnchor.constraint(equalToConstant: 80)
        ])
        return view
    }()
    
    private var isOfflineOnly = false
    private var mediaItems: [MediaItem] = []
    private let refreshControl = UIRefreshControl()
    private var activeCancelItemID: String?
    private weak var activeCancelAlert: UIAlertController?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadLocalData()
        syncWithServer()
        
        NotificationCenter.default.addObserver(self, selector: #selector(handleOfflineCompleted(_:)), name: .offlineCompleted, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        loadLocalData()
        syncWithServer()
    }
    
    private func setupUI() {
        title = "Library"
        view.backgroundColor = .systemBackground
        
        searchBar.delegate = self
        configureSearchKeyboardToolbar()
        let dismissTap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboardIfNeeded))
        dismissTap.cancelsTouchesInView = false
        dismissTap.delegate = self
        view.addGestureRecognizer(dismissTap)
        
        filterButton.addTarget(self, action: #selector(toggleOfflineFilter), for: .touchUpInside)
        
        collectionView.dataSource = self
        collectionView.delegate = self
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        collectionView.addGestureRecognizer(longPress)
        
        view.addSubview(searchBar)
        view.addSubview(filterButton)
        view.addSubview(collectionView)
        
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        filterButton.translatesAutoresizingMaskIntoConstraints = false
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        
        refreshControl.addTarget(self, action: #selector(handleManualRefresh), for: .valueChanged)
        collectionView.refreshControl = refreshControl
        
        view.addSubview(playbackLoadingView)
        
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: guide.topAnchor, constant: -16),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            
            filterButton.centerYAnchor.constraint(equalTo: searchBar.centerYAnchor),
            filterButton.leadingAnchor.constraint(equalTo: searchBar.trailingAnchor),
            filterButton.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -12),
            filterButton.widthAnchor.constraint(equalToConstant: 36),
            filterButton.heightAnchor.constraint(equalToConstant: 36),
            
            collectionView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            playbackLoadingView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            playbackLoadingView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    private func setPlaybackLoading(_ isLoading: Bool) {
        playbackLoadingView.isHidden = !isLoading
        view.isUserInteractionEnabled = !isLoading
    }
    
    // MARK: - Data Synchronization
    private func loadLocalData(query: String? = nil) {
        let fetchedItems = OfflineManager.shared.fetchMedia(query: query)
        
        let sortedItems = fetchedItems.sorted { item1, item2 in
            guard let date1 = item1.createdAt else { return false }
            guard let date2 = item2.createdAt else { return true }
            return date1 > date2
        }
        
        if isOfflineOnly {
            mediaItems = sortedItems.filter { $0.isOffline }
        } else {
            mediaItems = sortedItems
        }
        
        collectionView.reloadData()
    }
    
    @objc private func handleManualRefresh() {
        syncWithServer(query: searchBar.text ?? "")
    }
    
    private func configureSearchKeyboardToolbar() {
        let toolbar = UIToolbar()
        toolbar.sizeToFit()
        let flexSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        let doneButton = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(dismissSearchKeyboard))
        toolbar.items = [flexSpace, doneButton]
        searchBar.inputAccessoryView = toolbar
    }
    
    @objc private func dismissSearchKeyboard() {
        searchBar.resignFirstResponder()
    }
    
    @objc private func dismissKeyboardIfNeeded(_ gesture: UITapGestureRecognizer) {
        let location = gesture.location(in: view)
        if !searchBar.frame.contains(location) {
            searchBar.resignFirstResponder()
        }
    }
    
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
    
    private func syncWithServer(query: String = "") {
        guard let baseURL = NetworkManager.baseURL else { return }
        
        DispatchQueue.main.async { self.refreshControl.beginRefreshing() }
        
        guard let syncURL = NetworkManager.buildSyncURL(baseURL: baseURL, query: query) else { return }
        
        URLSession.shared.dataTask(with: syncURL) { [weak self] data, response, error in
            defer {
                DispatchQueue.main.async { self?.refreshControl.endRefreshing() }
            }
            
            if let error = error {
                let nsError = error as NSError
                guard nsError.code != NSURLErrorCancelled else { return }
                DispatchQueue.main.async {
                    self?.showToast(message: "Network error: \(error.localizedDescription)", duration: 3.0)
                }
                return
            }
            
            guard let data = data else { return }
            DispatchQueue.main.async {
                guard let self = self else { return }
                do {
                    let response = try JSONDecoder().decode(MediaListResponse.self, from: data)
                    OfflineManager.shared.upsert(networkItems: response.items)
                    
                    if query.isEmpty {
                        let serverIDs = Set(response.items.compactMap { $0.id })
                        let localItems = OfflineManager.shared.fetchMedia(query: nil)
                        
                        for item in localItems {
                            if let id = item.id, !serverIDs.contains(id) {
                                OfflineManager.shared.deleteItem(item)
                            }
                        }
                    }
                    self.loadLocalData(query: self.searchBar.text)
                } catch {
                    print("Failed to sync library: \(error)")
                }
            }
        }.resume()
    }
    
    @objc private func handleOfflineCompleted(_ notification: Notification) {
        guard let id = notification.userInfo?["id"] as? String else { return }
        
        DispatchQueue.main.async { [weak self] in
            if self?.activeCancelItemID == id {
                self?.activeCancelAlert?.dismiss(animated: true) {
                    self?.activeCancelItemID = nil
                    self?.showToast(message: "Download Complete")
                }
            }
        }
    }
    
    // MARK: - Search
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        loadLocalData(query: searchText)
        syncWithServer(query: searchText)
    }
    
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
    
    @objc private func toggleOfflineFilter() {
        searchBar.resignFirstResponder()
        isOfflineOnly.toggle()
        let iconName = isOfflineOnly ? "arrow.down.circle.fill" : "arrow.down.circle"
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 26, weight: .regular)
        filterButton.setImage(UIImage(systemName: iconName, withConfiguration: symbolConfig), for: .normal)
        loadLocalData(query: searchBar.text)
    }
    
    // MARK: - CollectionView DataSource & Delegate
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return mediaItems.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: MediaCell.identifier, for: indexPath) as! MediaCell
        cell.configure(with: mediaItems[indexPath.row])
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = mediaItems[indexPath.row]
        if isItemDownloading(item.id) {
            promptCancelDownload(for: item)
        } else {
            promptSubsAndPlayVideo(for: item)
        }
    }
    
    private func isItemDownloading(_ id: String?) -> Bool {
        guard let id = id else { return false }
        return OfflineManager.shared.activeDownloads[id] != nil
    }
    
    // MARK: - User Actions
    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        
        let point = gesture.location(in: collectionView)
        if let indexPath = collectionView.indexPathForItem(at: point) {
            let item = mediaItems[indexPath.row]
            
            if isItemDownloading(item.id) {
                showToast(message: "Currently downloading. Tap to cancel.")
            } else {
                showOptions(for: item)
            }
        }
    }
    
    private func promptSubsAndPlayVideo(for item: MediaItem) {
        let isLocal = item.isOffline && item.localVideoPath != nil
        
        if isLocal {
            if item.localSubtitlePath != nil {
                let alert = UIAlertController(title: "Play Video", message: nil, preferredStyle: .actionSheet)
                alert.addAction(UIAlertAction(title: "Play with Subtitles", style: .default) { [weak self] _ in
                    self?.playVideo(item: item, subtitleLang: "local")
                })
                alert.addAction(UIAlertAction(title: "Play without Subtitles", style: .default) { [weak self] _ in
                    self?.playVideo(item: item, subtitleLang: nil)
                })
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                
                if let popover = alert.popoverPresentationController {
                    popover.sourceView = self.view
                    popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
                    popover.permittedArrowDirections = []
                }
                present(alert, animated: true)
            } else {
                playVideo(item: item, subtitleLang: nil)
            }
        } else {
            presentSubtitleSelection(for: item) { [weak self] selectedLang in
                self?.playVideo(item: item, subtitleLang: selectedLang)
            }
        }
    }
    
    private func promptCancelDownload(for item: MediaItem) {
        guard let id = item.id else { return }
        
        guard isItemDownloading(id) else {
            promptSubsAndPlayVideo(for: item)
            return
        }
        
        let alert = UIAlertController(title: "Cancel Download", message: "This video is currently downloading for offline use. Do you want to cancel the transfer?", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "No", style: .cancel) { [weak self] _ in
            self?.activeCancelItemID = nil
        })
        alert.addAction(UIAlertAction(title: "Cancel Download", style: .destructive) { [weak self] _ in
            self?.activeCancelItemID = nil
            if self?.isItemDownloading(id) == true {
                OfflineManager.shared.cancelOfflineDownload(for: id)
            }
        })
        
        self.activeCancelItemID = id
        self.activeCancelAlert = alert
        present(alert, animated: true)
    }
    
    private func showOptions(for item: MediaItem) {
        let alert = UIAlertController(title: item.title, message: "Select an action", preferredStyle: .actionSheet)
        
        let playAction = UIAlertAction(title: "Play Video", style: .default) { [weak self] _ in
            self?.promptSubsAndPlayVideo(for: item)
        }
        
        let offlineText = item.isOffline ? "Remove Offline Cache" : "Make Available Offline"
        let offlineAction = UIAlertAction(title: offlineText, style: .default) { [weak self] _ in
            if item.isOffline {
                OfflineManager.shared.removeOfflineCache(for: item)
                self?.collectionView.reloadData()
            } else {
                self?.presentSubtitleSelection(for: item) { selectedLang in
                    OfflineManager.shared.startOfflineDownload(for: item, subtitleLang: selectedLang)
                    self?.showToast(message: "Downloading in background...")
                }
            }
        }
        
        let deleteAction = UIAlertAction(title: "Delete from Server", style: .destructive) { [weak self] _ in
            self?.confirmDelete(item: item)
        }
        
        alert.addAction(playAction)
        alert.addAction(offlineAction)
        
        if item.isOffline, let localVideoURL = OfflineManager.shared.localVideoURL(for: item) {
            let shareFileAction = UIAlertAction(title: "Share Downloaded Video", style: .default) { [weak self] _ in
                self?.setPlaybackLoading(true)
                DispatchQueue.global(qos: .userInitiated).async {
                    let fileManager = FileManager.default
                    
                    let safeTitle = CommonUtils.sanitizeFilename(item.title)
                    let ext = localVideoURL.pathExtension.isEmpty ? "mp4" : localVideoURL.pathExtension
                    let tempURL = fileManager.temporaryDirectory.appendingPathComponent("\(safeTitle).\(ext)")
                    try? fileManager.removeItem(at: tempURL)
                    var finalShareURL = localVideoURL
                    
                    do {
                        try fileManager.linkItem(at: localVideoURL, to: tempURL)
                        finalShareURL = tempURL
                    } catch {
                        print("Failed to create hard link for sharing: \(error)")
                    }
                    
                    DispatchQueue.main.async {
                        let activityVC = UIActivityViewController(activityItems: [finalShareURL], applicationActivities: nil)
                        if let popover = activityVC.popoverPresentationController, let view = self?.view {
                            popover.sourceView = view
                            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
                            popover.permittedArrowDirections = []
                        }
                        self?.present(activityVC, animated: true) {
                            self?.setPlaybackLoading(false)
                        }
                    }
                }
            }
            alert.addAction(shareFileAction)
        }
        
        if let sourceUrlString = item.sourceUrl, !sourceUrlString.isEmpty, let shareUrl = URL(string: sourceUrlString) {
            
            let isYouTube = sourceUrlString.contains("youtube.com") || sourceUrlString.contains("youtu.be")
            let openTitle = isYouTube ? "Open in YouTube" : "Open in Browser"
            
            let openAction = UIAlertAction(title: openTitle, style: .default) { _ in
                UIApplication.shared.open(shareUrl, options: [:], completionHandler: nil)
            }
            alert.addAction(openAction)
            
            let shareAction = UIAlertAction(title: "Share Link", style: .default) { [weak self] _ in
                let activityVC = UIActivityViewController(activityItems: [shareUrl], applicationActivities: nil)
                if let popover = activityVC.popoverPresentationController, let view = self?.view {
                    popover.sourceView = view
                    popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
                    popover.permittedArrowDirections = []
                }
                self?.present(activityVC, animated: true)
            }
            alert.addAction(shareAction)
        }
        
        alert.addAction(deleteAction)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.sourceView = self.view
            popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        present(alert, animated: true)
    }
    
    private func presentSubtitleSelection(for item: MediaItem, action: @escaping (String?) -> Void) {
        let subs = (item.subtitles ?? "").split(separator: ",").map { String($0) }.filter { !$0.isEmpty }
        
        guard !subs.isEmpty else {
            action(nil)
            return
        }
        
        let alert = UIAlertController(title: "Select Subtitles", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "None", style: .default) { _ in action(nil) })
        
        for sub in subs {
            alert.addAction(UIAlertAction(title: sub.uppercased(), style: .default) { _ in action(sub) })
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.sourceView = self.view
            popover.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        present(alert, animated: true)
    }
    
    private func playVideo(item: MediaItem, subtitleLang: String?) {
        PlaybackManager.shared.play(
            item: item,
            subtitleLang: subtitleLang,
            from: self,
            loadingHandler: { [weak self] isLoading in
                self?.setPlaybackLoading(isLoading)
            },
            onFinishedPlaying: { [weak self] finishedItem in
                if ConfigManager.shared.promptDeleteAfterPlayed {
                    self?.confirmDelete(item: finishedItem)
                }
            }
        )
    }
    
    private func confirmDelete(item: MediaItem) {
        let alert = UIAlertController(title: "Delete Video", message: "Are you sure you want to delete '\(item.title ?? "this video")' from the server?", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.executeDelete(item: item)
        })
        present(alert, animated: true)
    }
    
    private func executeDelete(item: MediaItem) {
        guard let id = item.id, let baseURL = NetworkManager.baseURL else { return }
        OfflineManager.shared.deleteItem(item)
        self.loadLocalData(query: self.searchBar.text)
        self.showToast(message: "Deleting video from server")
        
        let deleteRequest = NetworkManager.buildDeleteRequest(baseURL: baseURL, id: id)
        URLSession.shared.dataTask(with: deleteRequest) { [weak self] _, response, error in
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 204 {
                DispatchQueue.main.async {
                    self?.showToast(message: "Video deleted from server")
                }
            } else {
                DispatchQueue.main.async {
                    self?.syncWithServer(query: self?.searchBar.text ?? "") // NOTE: Pull back the video to coredata cache

                    let alert = UIAlertController(title: "Error", message: "Failed to delete video from server.", preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self?.present(alert, animated: true)
                }
            }
        }.resume()
    }
}
