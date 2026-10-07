//
//  Models.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import Foundation

struct InspectResponse: Codable {
    let title: String?
    let uploader: String?
    let thumbnail_url: String?
    let already_exists: Bool?
    let error: String?
}

struct DownloadResponse: Codable {
    let already_exists: Bool?
    let error: String?
    let title: String?
}

struct DownloadJob: Codable {
    let job_id: String
    let source_url: String?
    let title: String?
    let stage: String?
    let progress: Double?
    let message: String?
    // NOTE: dates are iso8601 from server. Need to pass to decoder if want date objects
    let created_at: String?
    let updated_at: String?
}
