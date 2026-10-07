//
//  NetworkManager.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import Foundation

class NetworkManager {
    
    static var baseURL: URL? {
        let config = ConfigManager.shared
        guard let host = config.host, let port = config.port else { return nil }
        let urlString = "\(config.scheme)://\(host):\(port)"
        return URL(string: urlString)
    }
    
    static func buildStreamURL(baseURL: URL, id: String) -> URL {
        return baseURL.appendingPathComponent("/api/media/\(id)/stream")
    }
    
    static func buildSubtitleURL(baseURL: URL, id: String, lang: String) -> URL {
        return baseURL.appendingPathComponent("/api/media/\(id)/subtitles/\(lang)")
    }
    
    static func buildThumbnailURL(baseURL: URL, id: String) -> URL {
        return baseURL.appendingPathComponent("/api/media/\(id)/thumbnail")
    }
    
    static func buildInspectRequest(baseURL: URL, urlString: String) -> URLRequest {
        let inspectURL = baseURL.appendingPathComponent("/api/inspect")
        var request = URLRequest(url: inspectURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["url": urlString])
        return request
    }
    
    static func buildDownloadRequest(baseURL: URL, videoURL: String, title: String) -> URLRequest {
        let downloadURL = baseURL.appendingPathComponent("/api/downloads")
        var request = URLRequest(url: downloadURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["url": videoURL, "title": title])
        return request
    }
    
    static func buildStatusURL(baseURL: URL) -> URL {
        return baseURL.appendingPathComponent("/api/downloads/status")
    }
    
    static func buildCancelRequest(baseURL: URL, jobId: String) -> URLRequest {
        let cancelURL = baseURL.appendingPathComponent("/api/downloads/\(jobId)/cancel")
        var request = URLRequest(url: cancelURL)
        request.httpMethod = "POST"
        return request
    }
    
    static func buildSyncURL(baseURL: URL, query: String) -> URL? {
        var urlComponents = URLComponents(url: baseURL.appendingPathComponent("/api/media"), resolvingAgainstBaseURL: false)
        if !query.isEmpty {
            urlComponents?.queryItems = [URLQueryItem(name: "query", value: query)]
        }
        return urlComponents?.url
    }
    
    static func buildDeleteRequest(baseURL: URL, id: String) -> URLRequest {
        let deleteURL = baseURL.appendingPathComponent("/api/media/\(id)")
        var request = URLRequest(url: deleteURL)
        request.httpMethod = "DELETE"
        return request
    }
    
}
