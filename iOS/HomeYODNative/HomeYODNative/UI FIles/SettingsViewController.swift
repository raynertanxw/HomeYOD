import UIKit

class SettingsViewController: UIViewController {
    
    // MARK: - UI Components: Stats Section
    private let statsSectionLabel: UILabel = {
        let label = UILabel()
        label.text = "LIBRARY STATS"
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .secondaryLabel
        return label
    }()
    private let totalVideosValueLabel = UILabel()
    private let offlineVideosValueLabel = UILabel()
    private let storageSizeValueLabel: UILabel = {
        let label = UILabel()
        label.text = "Calculating..."
        return label
    }()
    private lazy var statsContainer: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [
            createStatRow(title: "Total Videos", valueLabel: totalVideosValueLabel),
            createStatRow(title: "Downloaded Offline", valueLabel: offlineVideosValueLabel),
            createStatRow(title: "Storage Used for Offline", valueLabel: storageSizeValueLabel)
        ])
        stack.axis = .vertical
        stack.spacing = 16
        stack.backgroundColor = .secondarySystemGroupedBackground
        stack.layer.cornerRadius = 10
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        return stack
    }()
    
    // MARK: - UI Components: App Preferences
    private let appSectionLabel: UILabel = {
        let label = UILabel()
        label.text = "APP PREFERENCES"
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .secondaryLabel
        return label
    }()
    private let defaultTabLabel: UILabel = {
        let label = UILabel()
        label.text = "Startup Tab"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let defaultTabControl = UISegmentedControl(items: ["Downloader", "Library"])
    private let pastePermissionsLabel: UILabel = {
        let label = UILabel()
        label.text = "Paste Prompt"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let pastePermissionsButton: UIButton = {
        var config = UIButton.Configuration.tinted()
        config.title = "Manage in Settings"
        config.image = UIImage(systemName: "arrow.up.forward.app")
        config.imagePadding = 8
        config.baseForegroundColor = .systemBlue
        config.baseBackgroundColor = .systemBlue
        config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)

        let btn = UIButton(configuration: config)
        btn.setContentHuggingPriority(.required, for: .horizontal)
        return btn
    }()
    
    // MARK: - UI Components: Playback Settings
    private let playbackSectionLabel: UILabel = {
        let label = UILabel()
        label.text = "PLAYBACK SETTINGS"
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .secondaryLabel
        return label
    }()
    private let smartRotateLabel: UILabel = {
        let label = UILabel()
        label.text = "Smart Rotation"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let smartRotateSwitch = UISwitch()
    private let landscapePreferenceLabel: UILabel = {
        let label = UILabel()
        label.text = "Landscape Default"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let landscapePreferenceControl = UISegmentedControl(items: ["Left", "Right"])
    private let autoDismissAfterPlayedLabel: UILabel = {
        let label = UILabel()
        label.text = "Auto Dismiss On Finish"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let autoDismissAfterPlayedSwitch = UISwitch()
    private let promptDeleteAfterPlayedLabel: UILabel = {
        let label = UILabel()
        label.text = "Prompt Delete On Finish"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let promptDeleteAfterPlayedSwitch = UISwitch()
    private let defaultSpeedLabel: UILabel = {
        let label = UILabel()
        label.text = "Default Speed"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let defaultSpeedButton: UIButton = {
        var config = UIButton.Configuration.gray()
        config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        let btn = UIButton(configuration: config)
        btn.showsMenuAsPrimaryAction = true
        btn.changesSelectionAsPrimaryAction = true
        btn.setContentHuggingPriority(.required, for: .horizontal)
        return btn
    }()
    private let defaultStreamSpeedLabel: UILabel = {
        let label = UILabel()
        label.text = "Default Stream Speed"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let defaultStreamSpeedButton: UIButton = {
        var config = UIButton.Configuration.gray()
        config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        let btn = UIButton(configuration: config)
        btn.showsMenuAsPrimaryAction = true
        btn.changesSelectionAsPrimaryAction = true
        btn.setContentHuggingPriority(.required, for: .horizontal)
        return btn
    }()

    
    // MARK: - UI Components: Server Configuration
    private let serverSectionLabel: UILabel = {
        let label = UILabel()
        label.text = "SERVER CONFIGURATION"
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .secondaryLabel
        return label
    }()
    private let schemeControl: UISegmentedControl = {
        let ctrl = UISegmentedControl(items: ["http", "https"])
        ctrl.selectedSegmentIndex = 0
        return ctrl
    }()
    private let hostField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Tailscale Magic DNS (e.g. server.tail-net.ts.net)"
        tf.borderStyle = .roundedRect
        tf.backgroundColor = .secondarySystemGroupedBackground
        tf.autocapitalizationType = .none
        tf.autocorrectionType = .no
        return tf
    }()
    private let portField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Port (e.g. 8080)"
        tf.borderStyle = .roundedRect
        tf.backgroundColor = .secondarySystemGroupedBackground
        tf.keyboardType = .numberPad
        return tf
    }()
    private let saveButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle("Save Server & Clear Cache", for: .normal)
        btn.backgroundColor = .systemRed
        btn.setTitleColor(.white, for: .normal)
        btn.layer.cornerRadius = 8
        btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
        return btn
    }()
    
    // MARK: - UI Components: Wrapper
    private let mainStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 32
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    private let scrollView: UIScrollView = {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.keyboardDismissMode = .onDrag
        scroll.backgroundColor = .systemGroupedBackground
        return scroll
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadCurrentConfig()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshStats()
    }
    
    private func setupUI() {
        title = "Settings"
        view.backgroundColor = .systemGroupedBackground
        
        
        // --- 1. Stats Section UI ---
        let statsStack = createStackView([statsSectionLabel, statsContainer], axis: .vertical, alignment: .fill)
        
        
        // --- 2. App Preferences UI ---
        let defaultTabRow = createStackView([defaultTabLabel, defaultTabControl], axis: .horizontal)
        defaultTabControl.addTarget(self, action: #selector(defaultTabChanged), for: .valueChanged)
        pastePermissionsButton.addTarget(self, action: #selector(pastePermissionsTapped), for: .touchUpInside)
        let pastePermissionsRow = createStackView([pastePermissionsLabel, pastePermissionsButton], axis: .horizontal)
        let appPrefStack = createStackView([appSectionLabel, defaultTabRow, pastePermissionsRow],
                                           axis: .vertical, alignment: .fill)
        
        
        // --- 3. Playback Settings UI ---
        let smartRotateRow = createStackView([smartRotateLabel, smartRotateSwitch], axis: .horizontal)
        smartRotateSwitch.addTarget(self, action: #selector(smartRotateToggled), for: .valueChanged)
        let landscapePrefRow = createStackView([landscapePreferenceLabel, landscapePreferenceControl], axis: .horizontal)
        landscapePreferenceControl.addTarget(self, action: #selector(landscapePreferenceChanged), for: .valueChanged)
        let autoDismissAfterPlayedRow = createStackView([autoDismissAfterPlayedLabel, autoDismissAfterPlayedSwitch], axis: .horizontal)
        autoDismissAfterPlayedSwitch.addTarget(self, action: #selector(autoDismissAfterPlayedToggled), for: .valueChanged)
        let promptDeleteAfterPlayedRow = createStackView([promptDeleteAfterPlayedLabel, promptDeleteAfterPlayedSwitch], axis: .horizontal)
        promptDeleteAfterPlayedSwitch.addTarget(self, action: #selector(promptDeleteAfterPlayedToggled), for: .valueChanged)
        let defaultSpeedRow = createStackView([defaultSpeedLabel, defaultSpeedButton], axis: .horizontal)
        let defaultStreamSpeedRow = createStackView([defaultStreamSpeedLabel, defaultStreamSpeedButton], axis: .horizontal)
        let playbackStack = createStackView([
            playbackSectionLabel,
            smartRotateRow,
            landscapePrefRow,
            autoDismissAfterPlayedRow,
            promptDeleteAfterPlayedRow,
            defaultSpeedRow,
            defaultStreamSpeedRow,
        ], axis: .vertical, alignment: .fill)
        
        
        // --- 4. Server Configuration UI ---
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        let serverStack = createStackView([serverSectionLabel, schemeControl, hostField, portField, saveButton],
                                          axis: .vertical, alignment: .fill)
        
        // --- 5. Main Layout ---
        mainStack.addArrangedSubview(statsStack)
        mainStack.addArrangedSubview(appPrefStack)
        mainStack.addArrangedSubview(playbackStack)
        mainStack.addArrangedSubview(serverStack)
        
        view.addSubview(scrollView)
        scrollView.addSubview(mainStack)
        
        let guide = view.safeAreaLayoutGuide
        let fullWidthConstraint = mainStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor)
        fullWidthConstraint.priority = UILayoutPriority(999)
        
        NSLayoutConstraint.activate([
            saveButton.heightAnchor.constraint(equalToConstant: 50),
            
            scrollView.topAnchor.constraint(equalTo: guide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            mainStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            mainStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -32),
            mainStack.leadingAnchor.constraint(greaterThanOrEqualTo: guide.leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(lessThanOrEqualTo: guide.trailingAnchor, constant: -16),
            mainStack.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
            mainStack.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
            
            fullWidthConstraint,
        ])
    }
    
    // MARK: - Helper Methods
    private func createStatRow(title: String, valueLabel: UILabel) -> UIStackView {
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 16)
        
        valueLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        valueLabel.textColor = .secondaryLabel
        valueLabel.textAlignment = .right
        
        let stack = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        stack.axis = .horizontal
        stack.distribution = .fill
        return stack
    }
    
    private func createStackView(_ arrangedSubviews: [UIView], axis: NSLayoutConstraint.Axis, alignment: UIStackView.Alignment = .center) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: arrangedSubviews)
        stack.axis = axis
        stack.alignment = alignment
        stack.spacing = 16
        return stack
    }
    
    private func refreshStats() {
        let allItems = OfflineManager.shared.fetchMedia(query: nil)
        let offlineItems = allItems.filter { $0.isOffline }
        
        totalVideosValueLabel.text = "\(allItems.count)"
        offlineVideosValueLabel.text = "\(offlineItems.count)"
        
        Task {
            var totalBytes: Int64 = 0
            let fileManager = FileManager.default
            
            for item in offlineItems {
                if let videoURL = OfflineManager.shared.localVideoURL(for: item),
                   let attributes = try? fileManager.attributesOfItem(atPath: videoURL.path),
                   let size = attributes[.size] as? NSNumber {
                    totalBytes += size.int64Value
                }
                if let subURL = OfflineManager.shared.localSubtitleURL(for: item),
                   let attributes = try? fileManager.attributesOfItem(atPath: subURL.path),
                   let size = attributes[.size] as? NSNumber {
                    totalBytes += size.int64Value
                }
            }
            
            let formatter = ByteCountFormatter()
            formatter.allowedUnits = [.useMB, .useGB]
            formatter.countStyle = .file
            let sizeString = formatter.string(fromByteCount: totalBytes)
            
            DispatchQueue.main.async {
                self.storageSizeValueLabel.text = sizeString
            }
        }
    }
    
    private func configureSpeedMenus() {
        let speeds: [(title: String, value: Float)] = [
            ("0.5x", 0.5),
            ("1.0x", 1.0),
            ("1.25x", 1.25),
            ("1.5x", 1.5),
            ("2.0x", 2.0),
        ]
        let currentSpeed = ConfigManager.shared.defaultPlaybackSpeed
        let actions = speeds.map { speed in
            UIAction(
                title: speed.title,
                state: abs(speed.value - currentSpeed) < 0.01 ? .on : .off
            ) { _ in
                ConfigManager.shared.defaultPlaybackSpeed = speed.value
            }
        }
        defaultSpeedButton.menu = UIMenu(children: actions)
        
        let streamSpeeds: [(title: String, value: Float)] = [
            ("0.5x", 0.5),
            ("1.0x", 1.0),
            ("1.25x", 1.25),
            ("1.5x", 1.5),
            ("2.0x", 2.0),
        ]
        let currentStreamSpeed = ConfigManager.shared.defaultStreamPlaybackSpeed
        let streamActions = streamSpeeds.map { streamSpeed in
            UIAction(
                title: streamSpeed.title,
                state: abs(streamSpeed.value - currentStreamSpeed) < 0.01 ? .on : .off
            ) { _ in
                ConfigManager.shared.defaultStreamPlaybackSpeed = streamSpeed.value
            }
        }
        defaultStreamSpeedButton.menu = UIMenu(children: streamActions)

    }
    
    private func loadCurrentConfig() {
        let config = ConfigManager.shared
        schemeControl.selectedSegmentIndex = config.scheme == "https" ? 1 : 0
        hostField.text = config.host
        portField.text = config.port
        
        defaultTabControl.selectedSegmentIndex = config.defaultTabIndex
        
        smartRotateSwitch.isOn = config.smartRotateEnabled
        landscapePreferenceControl.selectedSegmentIndex = config.preferLandscapeRight ? 1 : 0
        autoDismissAfterPlayedSwitch.isOn = config.autoDismissAfterPlayed
        promptDeleteAfterPlayedSwitch.isOn = config.promptDeleteAfterPlayed
        updateLandscapePreferenceUI()
        updatePromptDeleteAfterPlayedUI()
        configureSpeedMenus()
    }
    
    // MARK: - Auto-Saving Actions
    @objc private func defaultTabChanged() {
        // NOTE: Just nice the tab index corresponds to the segment index.
        ConfigManager.shared.defaultTabIndex = defaultTabControl.selectedSegmentIndex
    }
    
    @objc private func pastePermissionsTapped() {
        let alert = UIAlertController(
            title: "Fix Paste Prompt",
            message: "Apple requires permission to paste clipboard text. To permanently turn off the prompt:\n\n1. Tap 'Go to Settings'\n2. Tap 'Paste from Other Apps'\n3. Select 'Allow'",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Go to Settings", style: .default) { _ in
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(settingsURL, options: [:], completionHandler: nil)
            }
        })
        
        present(alert, animated: true)
    }
    
    @objc private func smartRotateToggled() {
        ConfigManager.shared.smartRotateEnabled = smartRotateSwitch.isOn
        updateLandscapePreferenceUI()
    }
    
    @objc private func landscapePreferenceChanged() {
        ConfigManager.shared.preferLandscapeRight = (landscapePreferenceControl.selectedSegmentIndex == 1)
    }
    
    @objc private func autoDismissAfterPlayedToggled() {
        ConfigManager.shared.autoDismissAfterPlayed = autoDismissAfterPlayedSwitch.isOn
        updatePromptDeleteAfterPlayedUI()
    }
    
    @objc private func promptDeleteAfterPlayedToggled() {
        ConfigManager.shared.promptDeleteAfterPlayed = promptDeleteAfterPlayedSwitch.isOn
    }
    
    private func updateLandscapePreferenceUI() {
        landscapePreferenceControl.isEnabled = smartRotateSwitch.isOn
        landscapePreferenceLabel.alpha = smartRotateSwitch.isOn ? 1.0 : 0.5
    }
    
    private func updatePromptDeleteAfterPlayedUI() {
        promptDeleteAfterPlayedSwitch.isEnabled = autoDismissAfterPlayedSwitch.isOn
        promptDeleteAfterPlayedLabel.alpha = autoDismissAfterPlayedSwitch.isOn ? 1.0 : 0.5
    }
    
    // MARK: - Server Configuration Actions
    @objc private func saveTapped() {
        view.endEditing(true)
        
        guard let host = hostField.text, !host.isEmpty,
              let port = portField.text, !port.isEmpty else {
            let alert = UIAlertController(title: "Invalid", message: "Please enter both host and port.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        let newScheme = schemeControl.titleForSegment(at: schemeControl.selectedSegmentIndex) ?? "http"
        let config = ConfigManager.shared
        
        if config.scheme == newScheme && config.host == host && config.port == port {
            showToast(message: "Server configuration is already up to date.")
            return
        }
        
        let warningAlert = UIAlertController(
            title: "Change Server?",
            message: "Changing the server configuration will wipe your current media library cache and delete all offline downloads from this device.\n\nDo you want to proceed?",
            preferredStyle: .alert
        )
        
        warningAlert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        warningAlert.addAction(UIAlertAction(title: "Wipe & Save", style: .destructive) { [weak self] _ in
            self?.executeSaveAndWipe(scheme: newScheme, host: host, port: port)
        })
        
        present(warningAlert, animated: true)
    }
    
    private func executeSaveAndWipe(scheme: String, host: String, port: String) {
        let config = ConfigManager.shared
        config.scheme = scheme
        config.host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        config.port = port.trimmingCharacters(in: .whitespacesAndNewlines)
        
        OfflineManager.shared.wipeDatabase()
        refreshStats()
        
        let successAlert = UIAlertController(title: "Updated", message: "Server configuration saved and local cache cleared.", preferredStyle: .alert)
        successAlert.addAction(UIAlertAction(title: "OK", style: .default))
        present(successAlert, animated: true)
    }
}
