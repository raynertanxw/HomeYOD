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
    
    static func cleanVideoURLString(_ rawString: String) -> String {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // For youtube.com/watch?v=<id>..., strip only from the first '&' onwards so '?v=<id>' stays intact
        if trimmed.contains("youtube.com/watch") {
            if let ampRange = trimmed.range(of: "&") {
                return String(trimmed[..<ampRange.lowerBound])
            }
            return trimmed
        }
        
        // For youtu.be/<id>?si=... or other links, strip from '?' or '&' onwards
        if let cutIndex = [trimmed.firstIndex(of: "?"), trimmed.firstIndex(of: "&")].compactMap({ $0 }).min() {
            return String(trimmed[..<cutIndex])
        }
        
        return trimmed
    }
    
}
