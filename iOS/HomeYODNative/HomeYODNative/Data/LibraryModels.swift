//
//  LibraryModels.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import Foundation

struct MediaListResponse: Codable {
    let items: [MediaItemNetwork]
}

struct MediaItemNetwork: Codable {
    let id: String
    let title: String
    let source_url: String?
    let uploader: String?
    let duration: Int32
    let file_size: Int64
    let has_thumbnail: Bool?
    let subtitles: [String]?
    // NOTE: date is iso8601 from server. Need to pass to decoder if want date objects
    let created_at: String?
}
