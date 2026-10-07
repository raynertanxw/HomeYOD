//
//  OfflineManager.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import Foundation
import CoreData

extension Notification.Name {
    static let offlineProgress = Notification.Name("offlineProgress")
    static let offlineCompleted = Notification.Name("offlineCompleted")
    static let offlineCancelled = Notification.Name("offlineCancelled")
}

class OfflineManager: NSObject, URLSessionDownloadDelegate {
    static let shared = OfflineManager()
    
    private var session: URLSession!
    private(set) var activeDownloads: [String: Float] = [:]
    
    override private init() {
        super.init()
        let config = URLSessionConfiguration.background(withIdentifier: "com.homeyod.bgdownload")
        session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }
    
    func wakeUp() {
        session.getAllTasks { [weak self] tasks in
            DispatchQueue.main.async {
                for task in tasks {
                    guard let desc = task.taskDescription, let id = desc.components(separatedBy: "|").first else { continue }
                    if self?.activeDownloads[id] == nil {
                        self?.activeDownloads[id] = 0.0
                    }
                }
            }
        }
    }
    
    // MARK: - Unified Paths & FileManager
    var documentsDirectory: URL {
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }
    
    func localVideoURL(for item: MediaItem) -> URL? {
        guard let path = item.localVideoPath else { return nil }
        return documentsDirectory.appendingPathComponent(path)
    }
    
    func localSubtitleURL(for item: MediaItem) -> URL? {
        guard let path = item.localSubtitlePath else { return nil }
        return documentsDirectory.appendingPathComponent(path)
    }
    
    func localThumbnailURL(for id: String) -> URL {
        let folder = documentsDirectory.appendingPathComponent("Thumbnails")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: nil)
        return folder.appendingPathComponent("\(id).jpg")
    }
    
    // MARK: - CoreData & File Orchestration
    func upsert(networkItems: [MediaItemNetwork]) {
        let context = CoreDataHelper.shared.context
        let request: NSFetchRequest<MediaItem> = MediaItem.fetchRequest()
        
        do {
            let existingItems = try context.fetch(request)
            let existingDict = Dictionary(uniqueKeysWithValues: existingItems.compactMap { ($0.id, $0) })
            
            for netItem in networkItems {
                let item = existingDict[netItem.id] ?? MediaItem(context: context)
                
                item.id = netItem.id
                item.title = netItem.title
                item.uploader = netItem.uploader ?? "Unknown"
                item.duration = netItem.duration
                item.fileSize = netItem.file_size
                item.sourceUrl = netItem.source_url ?? ""
                item.subtitles = netItem.subtitles?.joined(separator: ",") ?? ""
                item.hasThumbnail = netItem.has_thumbnail ?? false
                item.createdAt = netItem.created_at
            }
            CoreDataHelper.shared.saveContext()
        } catch {
            print("Failed to upsert library: \(error)")
        }
    }
    
    func fetchMedia(query: String? = nil) -> [MediaItem] {
        let context = CoreDataHelper.shared.context
        let request: NSFetchRequest<MediaItem> = MediaItem.fetchRequest()
        if let query = query, !query.isEmpty {
            request.predicate = NSPredicate(format: "title CONTAINS[cd] %@", query)
        }
        request.sortDescriptors = [NSSortDescriptor(key: "title", ascending: true)]
        
        do {
            return try context.fetch(request)
        } catch {
            print("Failed to fetch local media: \(error)")
            return []
        }
    }
    
    func removeOfflineCache(for item: MediaItem) {
        let fm = FileManager.default
        if let vPath = localVideoURL(for: item) { try? fm.removeItem(at: vPath) }
        if let sPath = localSubtitleURL(for: item) { try? fm.removeItem(at: sPath) }
        
        item.localVideoPath = nil
        item.localSubtitlePath = nil
        item.isOffline = false
        CoreDataHelper.shared.saveContext()
    }
    
    func deleteItem(_ item: MediaItem) {
        removeOfflineCache(for: item)
        if let id = item.id {
            try? FileManager.default.removeItem(at: localThumbnailURL(for: id))
        }
        CoreDataHelper.shared.delete(item)
        CoreDataHelper.shared.saveContext()
    }
    
    func wipeDatabase() {
        let fm = FileManager.default
        if let fileURLs = try? fm.contentsOfDirectory(at: documentsDirectory, includingPropertiesForKeys: nil) {
            for file in fileURLs where file.pathExtension == "mp4" || file.pathExtension == "vtt" {
                try? fm.removeItem(at: file)
            }
        }
        try? fm.removeItem(at: documentsDirectory.appendingPathComponent("Thumbnails"))
        
        let context = CoreDataHelper.shared.context
        let fetchRequest: NSFetchRequest<NSFetchRequestResult> = NSFetchRequest(entityName: "MediaItem")
        let batchDeleteRequest = NSBatchDeleteRequest(fetchRequest: fetchRequest)
        
        do {
            try context.execute(batchDeleteRequest)
            context.reset()
        } catch {
            print("Failed to wipe database: \(error)")
        }
    }
    
    // MARK: - Network Downloads
    func startOfflineDownload(for item: MediaItem, subtitleLang: String?) {
        guard let id = item.id, let baseURL = NetworkManager.baseURL else { return }
        
        activeDownloads[id] = 0.0
        
        let videoURL = NetworkManager.buildStreamURL(baseURL: baseURL, id: id)
        let videoTask = session.downloadTask(with: videoURL)
        videoTask.taskDescription = "\(id)|video"
        videoTask.resume()
        
        if let lang = subtitleLang {
            let subURL = NetworkManager.buildSubtitleURL(baseURL: baseURL, id: id, lang: lang)
            let subTask = session.downloadTask(with: subURL)
            subTask.taskDescription = "\(id)|sub"
            subTask.resume()
        }
        
        NotificationCenter.default.post(name: .offlineProgress, object: nil, userInfo: ["id": id, "progress": 0.0])
    }
    
    func cancelOfflineDownload(for id: String) {
        session.getAllTasks { [weak self] tasks in
            for task in tasks {
                if let desc = task.taskDescription, desc.hasPrefix("\(id)|") {
                    task.cancel()
                }
            }
            DispatchQueue.main.async {
                self?.activeDownloads.removeValue(forKey: id)
                NotificationCenter.default.post(name: .offlineCancelled, object: nil, userInfo: ["id": id])
            }
        }
    }
    
    // MARK: - URLSessionDownloadDelegate
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let desc = downloadTask.taskDescription,
              let id = desc.components(separatedBy: "|").first,
              desc.hasSuffix("|video") else { return }
        
        let progress = Float(totalBytesWritten) / Float(totalBytesExpectedToWrite)
        DispatchQueue.main.async { [weak self] in
            self?.activeDownloads[id] = progress
            NotificationCenter.default.post(name: .offlineProgress, object: nil, userInfo: ["id": id, "progress": progress])
        }
    }
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let desc = downloadTask.taskDescription else { return }
        let parts = desc.components(separatedBy: "|")
        guard parts.count == 2 else { return }
        
        let id = parts[0]
        let type = parts[1]
        
        let ext = (type == "video") ? "mp4" : "vtt"
        let filename = "\(id)_\(type).\(ext)"
        let destinationURL = documentsDirectory.appendingPathComponent(filename)
        
        do {
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.copyItem(at: location, to: destinationURL)
            
            DispatchQueue.main.async { [weak self] in
                let context = CoreDataHelper.shared.context
                let request: NSFetchRequest<MediaItem> = MediaItem.fetchRequest()
                request.predicate = NSPredicate(format: "id == %@", id)
                
                if let item = try? context.fetch(request).first {
                    if type == "video" {
                        item.localVideoPath = filename
                        item.isOffline = true
                        self?.activeDownloads.removeValue(forKey: id)
                        NotificationCenter.default.post(name: .offlineCompleted, object: nil, userInfo: ["id": id])
                    } else if type == "sub" {
                        item.localSubtitlePath = filename
                    }
                    CoreDataHelper.shared.saveContext()
                }
            }
        } catch {
            print("Failed to save downloaded file: \(error)")
        }
    }
    
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            print("Background download error: \(error.localizedDescription)")
        }
    }
}
