//
//  CommonUtils.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 21/9/26.
//

import Foundation

struct CommonUtils {
    
    static func sanitizeFilename(_ title: String?) -> String {
        guard let title = title, !title.isEmpty else { return "Shared_Video" }
        let invalidCharacters = CharacterSet(charactersIn: "\\/:*?\"<>|")
        let cleanName = title.components(separatedBy: invalidCharacters).joined(separator: "_")
        return cleanName.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    static func formatBytes(_ bytes: Double) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
    
    static func formatETA(_ seconds: Double) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return m > 0 ? "\(m)m \(s)s" : "\(s)s"
    }
    
}
