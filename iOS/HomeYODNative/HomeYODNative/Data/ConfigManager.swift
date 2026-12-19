//
//  ConfigManager.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import Foundation

class ConfigManager {
    static let shared = ConfigManager()
    private let defaults = UserDefaults.standard
    
    // MARK: - Server Settings
    private let schemeKey = "server_scheme"
    private let hostKey = "server_host"
    private let portKey = "server_port"
    
    var scheme: String {
        get { defaults.string(forKey: schemeKey) ?? "http" }
        set { defaults.set(newValue, forKey: schemeKey) }
    }
    
    var host: String? {
        get { defaults.string(forKey: hostKey) }
        set { defaults.set(newValue, forKey: hostKey) }
    }
    
    var port: String? {
        get { defaults.string(forKey: portKey) }
        set { defaults.set(newValue, forKey: portKey) }
    }
    
    var isConfigured: Bool {
        return host != nil && !host!.isEmpty && port != nil && !port!.isEmpty
    }
    
    // MARK: - Playback Settings
    private let smartRotateKey = "usage_smart_rotate"
    private let smartRotatePrefLandscapeRightKey = "usage_smart_rotate_pref_landscape_right"
    private let autoDismissAfterPlayedKey = "auto_dimiss_after_played"
    private let promptDeleteAfterPlayedKey = "prompt_delete_after_played"
    private let defaultPlaybackSpeedKey = "default_playback_speed"
    private let defaultStreamPlaybackSpeedKey = "default_stream_playback_speed"

    var smartRotateEnabled: Bool {
        get { UserDefaults.standard.object(forKey: smartRotateKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: smartRotateKey) }
    }
    
    var preferLandscapeRight: Bool {
        get { UserDefaults.standard.object(forKey: smartRotatePrefLandscapeRightKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: smartRotatePrefLandscapeRightKey) }
    }
    
    var autoDismissAfterPlayed: Bool {
        get { UserDefaults.standard.object(forKey: autoDismissAfterPlayedKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: autoDismissAfterPlayedKey) }
    }
    
    var promptDeleteAfterPlayed: Bool {
        get { UserDefaults.standard.object(forKey: promptDeleteAfterPlayedKey) as? Bool ?? false }
        set { UserDefaults.standard.set(newValue, forKey: promptDeleteAfterPlayedKey) }
    }
    
    var defaultPlaybackSpeed: Float {
        get {
            guard let stored = UserDefaults.standard.object(forKey: defaultPlaybackSpeedKey) as? Float else { return 1.0 }
            return stored > 0 ? stored : 1.0
        }
        set { UserDefaults.standard.set(newValue, forKey: defaultPlaybackSpeedKey) }
    }
    
    var defaultStreamPlaybackSpeed: Float {
        get {
            guard let stored = UserDefaults.standard.object(forKey: defaultStreamPlaybackSpeedKey) as? Float else { return 1.0 }
            return stored > 0 ? stored : 1.0
        }
        set { UserDefaults.standard.set(newValue, forKey: defaultStreamPlaybackSpeedKey) }
    }
    
    // MARK: - App Settings
    private let defaultTabIndexKey = "default_tab_index"
    var defaultTabIndex: Int {
        get { UserDefaults.standard.integer(forKey: defaultTabIndexKey) } // Defaults to 0 (Downloader Tab)
        set { UserDefaults.standard.set(newValue, forKey: defaultTabIndexKey) }
    }
}
