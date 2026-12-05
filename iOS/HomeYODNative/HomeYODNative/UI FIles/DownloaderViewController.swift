//
//  DownloaderViewController.swift
//  HomeYODNative
//
//  Created by Rayner Tan on 7/9/26.
//

import UIKit

private struct DownloadAPIErrorResponse: Decodable {
    let error: String?
}

class DownloaderViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate {
    
    private let urlTextField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Paste YouTube URL..."
        tf.borderStyle = .roundedRect
        tf.backgroundColor = .tertiarySystemFill
        
        tf.autocapitalizationType = .none
        tf.autocorrectionType = .no
        tf.returnKeyType = .go
        tf.clearButtonMode = .whileEditing
        return tf
    }()
    
    private let pasteButton: UIButton = {
        var config = UIButton.Configuration.gray()
        config.image = UIImage(systemName: "doc.on.clipboard")
        config.preferredSymbolConfigurationForImage = .init(pointSize: 14, weight: .regular)
        
        let btn = UIButton(configuration: config)
        btn.layer.cornerRadius = 8
        btn.clipsToBounds = true
        return btn
    }()
    
    private let downloadButton: UIButton = {
        var config = UIButton.Configuration.gray()
        config.image = UIImage(systemName: "arrow.down")
        config.preferredSymbolConfigurationForImage = .init(pointSize: 14, weight: .regular)
        
        let btn = UIButton(configuration: config)
        btn.layer.cornerRadius = 8
        btn.clipsToBounds = true
        return btn
    }()
    
    private let inputStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 8
        stack.distribution = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    private let tableView: UITableView = {
        let table = UITableView(frame: .zero, style: .insetGrouped)
        table.register(DownloadJobCell.self, forCellReuseIdentifier: DownloadJobCell.identifier)
        table.backgroundColor = .systemGroupedBackground
        table.allowsSelection = false
        table.keyboardDismissMode = .onDrag
        table.translatesAutoresizingMaskIntoConstraints = false
        return table
    }()
    
    let columnGuide = UILayoutGuide()
    
    private var jobs: [DownloadJob] = []
    private var pollingTimer: Timer?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConstraints()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startPolling()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPolling()
    }
    
    private func setupUI() {
        title = "Downloader"
        
        urlTextField.delegate = self
        
        pasteButton.addTarget(self, action: #selector(pasteTapped), for: .touchUpInside)
        downloadButton.addTarget(self, action: #selector(quickDownloadTapped), for: .touchUpInside)
        
        tableView.dataSource = self
        tableView.delegate = self
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false // NOTE: Prevents tap from blocking table interactions
        view.addGestureRecognizer(tapGesture)
        
        inputStack.addArrangedSubview(pasteButton)
        inputStack.addArrangedSubview(urlTextField)
        inputStack.addArrangedSubview(downloadButton)
        
        view.addSubview(inputStack)
        view.addSubview(tableView)
        view.addGestureRecognizer(tableView.panGestureRecognizer) // NOTE: passes scroll to table view (iPad sides can still scroll)
    }
    
    @objc private func pasteTapped() {
        if let clipboardString = UIPasteboard.general.string {
            urlTextField.text = CommonUtils.cleanVideoURLString(clipboardString)
            quickDownloadTapped()
        }
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        quickDownloadTapped()
        return true
    }
    
    private func setupConstraints() {
        let guide = view.safeAreaLayoutGuide
        
        view.addLayoutGuide(columnGuide)
        
        let fullWidthConstraint = columnGuide.widthAnchor.constraint(equalTo: guide.widthAnchor)
        fullWidthConstraint.priority = UILayoutPriority(999)
        
        NSLayoutConstraint.activate([
            columnGuide.leadingAnchor.constraint(greaterThanOrEqualTo: guide.leadingAnchor),
            columnGuide.trailingAnchor.constraint(lessThanOrEqualTo: guide.trailingAnchor),
            columnGuide.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
            columnGuide.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
            
            inputStack.topAnchor.constraint(equalTo: guide.topAnchor),
            inputStack.leadingAnchor.constraint(equalTo: columnGuide.leadingAnchor, constant: 12),
            inputStack.trailingAnchor.constraint(equalTo: columnGuide.trailingAnchor, constant: -12),
            inputStack.heightAnchor.constraint(equalToConstant: 36),
            
            pasteButton.widthAnchor.constraint(equalTo: pasteButton.heightAnchor),
            downloadButton.widthAnchor.constraint(equalTo: downloadButton.heightAnchor),
            
            tableView.topAnchor.constraint(equalTo: inputStack.bottomAnchor, constant: 12),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            
            fullWidthConstraint,
        ])
    }
    
    // MARK: - Networking
    @objc private func quickDownloadTapped() {
        guard let urlString = urlTextField.text, !urlString.isEmpty,
              let baseURL = NetworkManager.baseURL else { return }
        
        downloadButton.isEnabled = false
        pasteButton.isEnabled = false
        urlTextField.isEnabled = false
        downloadButton.configuration?.showsActivityIndicator = true
        view.endEditing(true)
        
        let inspectRequest = NetworkManager.buildInspectRequest(baseURL: baseURL, urlString: urlString)
        URLSession.shared.dataTask(with: inspectRequest) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                
                if let error = error {
                    let nsError = error as NSError
                    self.resetButton()
                    if nsError.code != NSURLErrorCancelled {
                        self.showAlert(title: "Download Error", message: error.localizedDescription)
                    }
                    return
                }
                
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                let serverError = data.flatMap { try? JSONDecoder().decode(DownloadAPIErrorResponse.self, from: $0).error }
                
                if statusCode == 409 {
                    let msg = serverError?.isEmpty == false
                    ? serverError!
                    : "This media has already been downloaded and exists in your library."
                    self.showAlert(title: "Already in Library", message: msg)
                    self.resetButton()
                    return
                }
                
                if !(200...299).contains(statusCode) {
                    let msg = serverError?.isEmpty == false
                    ? serverError!
                    : "Server rejected inspection (HTTP \(statusCode))."
                    self.showAlert(title: "Cannot Download", message: msg)
                    self.resetButton()
                    return
                }
                
                guard let data = data else {
                    self.showAlert(title: "Cannot Download", message: "Empty response from server.")
                    self.resetButton()
                    return
                }
                
                do {
                    let inspectData = try JSONDecoder().decode(InspectResponse.self, from: data)
                    if inspectData.already_exists == true {
                        let msg = serverError?.isEmpty == false
                        ? serverError!
                        : "This media has already been downloaded and exists in your library."
                        self.showAlert(title: "Already in Library", message: msg)
                        self.resetButton()
                        return
                    }
                    
                    self.startActualDownload(videoURL: urlString, title: inspectData.title ?? "")
                    
                } catch {
                    self.showAlert(title: "Error", message: serverError ?? "Failed to parse server response.")
                    self.resetButton()
                }
            }
        }.resume()
    }
    
    private func startActualDownload(videoURL: String, title: String) {
        guard let baseURL = NetworkManager.baseURL else {
            resetButton()
            return
        }
        let downloadRequest = NetworkManager.buildDownloadRequest(baseURL: baseURL, videoURL: videoURL, title: title)
        URLSession.shared.dataTask(with: downloadRequest) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.resetButton()
                
                if let error = error {
                    let nsError = error as NSError
                    if nsError.code != NSURLErrorCancelled {
                        self.showAlert(title: "Download Error", message: error.localizedDescription)
                    }
                    return
                }
                
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                let serverError = data.flatMap { try? JSONDecoder().decode(DownloadAPIErrorResponse.self, from: $0).error }
                
                if !(200...299).contains(statusCode) {
                    let msg = serverError?.isEmpty == false
                    ? serverError!
                    : "Server rejected download request (HTTP \(statusCode))."
                    self.showAlert(title: "Cannot Download", message: msg)
                    return
                }
                
                self.urlTextField.text = ""
                self.fetchDownloadStatuses()
            }
        }.resume()
    }
    
    private func resetButton() {
        DispatchQueue.main.async {
            self.downloadButton.isEnabled = true
            self.pasteButton.isEnabled = true
            self.urlTextField.isEnabled = true
            self.downloadButton.configuration?.showsActivityIndicator = false
        }
    }
    
    private func showAlert(title: String, message: String) {
        DispatchQueue.main.async {
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            self.present(alert, animated: true)
        }
    }
    
    // MARK: - Polling
    private func startPolling() {
        fetchDownloadStatuses()
        pollingTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.fetchDownloadStatuses()
        }
    }
    
    private func stopPolling() {
        pollingTimer?.invalidate()
        pollingTimer = nil
    }
    
    private func fetchDownloadStatuses() {
        guard let baseURL = NetworkManager.baseURL else { return }
        let statusURL = NetworkManager.buildStatusURL(baseURL: baseURL)
        URLSession.shared.dataTask(with: statusURL) { [weak self] data, _, _ in
            guard let data = data else { return }
            do {
                let fetchedJobs = try JSONDecoder().decode([DownloadJob].self, from: data)
                DispatchQueue.main.async {
                    self?.jobs = fetchedJobs
                    self?.tableView.reloadData()
                }
            } catch {
                print("Polling decoding error: \(error)")
            }
        }.resume()
    }
    
    private func cancelDownload(jobId: String) {
        guard let baseURL = NetworkManager.baseURL else { return }
        let cancelRequest = NetworkManager.buildCancelRequest(baseURL: baseURL, jobId: jobId)
        URLSession.shared.dataTask(with: cancelRequest) { [weak self] _, _, _ in
            self?.fetchDownloadStatuses()
        }.resume()
    }
    
    // MARK: - TableView DataSource
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return jobs.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: DownloadJobCell.identifier, for: indexPath) as? DownloadJobCell else {
            return UITableViewCell()
        }
        
        let job = jobs[indexPath.row]
        cell.configure(with: job)
        cell.onCancel = { [weak self] in
            self?.cancelDownload(jobId: job.job_id)
        }
        cell.onURLCopied = { [weak self] in
            self?.showToast(message: "Copied URL to clipboard")
        }
        return cell
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return "Active & Recent Downloads"
    }
}
