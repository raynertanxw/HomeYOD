package download

import (
	"context"
	"database/sql"
	"fmt"
	"log/slog"
	"os"
	"path/filepath"
	"sync"

	"media-server/internal/media"

	"github.com/google/uuid"
)

type Manager struct {
	db            *sql.DB
	statusStore   *DownloadStore
	store         media.MediaStore
	dl            Downloader
	ffmpeg        *media.FFmpegProcessor
	workQueue     chan string
	concurrency   int
	cancelFuncs   sync.Map
	cancelledJobs sync.Map
	mu            sync.RWMutex // Protects yt-dlp binary during active jobs
}

// LockForUpdate acquires an exclusive Write Lock on the manager.
// It blocks until all currently active jobs finish, and blocks new jobs from starting.
func (m *Manager) LockForUpdate() {
	m.mu.Lock()
}

// UnlockForUpdate releases the Write Lock after updating yt-dlp.
func (m *Manager) UnlockForUpdate() {
	m.mu.Unlock()
}

func NewManager(db *sql.DB, statusStore *DownloadStore, store media.MediaStore, dl Downloader, ffmpeg *media.FFmpegProcessor, concurrency int) *Manager {
	if concurrency < 1 {
		concurrency = 1
	}
	return &Manager{
		db:          db,
		statusStore: statusStore,
		store:       store,
		dl:          dl,
		ffmpeg:      ffmpeg,
		workQueue:   make(chan string, 100),
		concurrency: concurrency,
	}
}

func (m *Manager) Start(ctx context.Context) {
	for i := 0; i < m.concurrency; i++ {
		go m.workerLoop(ctx, i)
	}
}

func (m *Manager) Enqueue(jobID string) {
	m.workQueue <- jobID
}

func (m *Manager) RegisterCancel(jobID string, cancel context.CancelFunc) {
	m.cancelFuncs.Store(jobID, cancel)
}

func (m *Manager) CancelJob(jobID string) error {
	status, exists := m.statusStore.Get(jobID)
	if !exists {
		return fmt.Errorf("job %s not found", jobID)
	}

	// Idempotent: If it's already terminal, just return success
	if status.Stage == StageCompleted || status.Stage == StageFailed || status.Stage == StageCancelled {
		return nil
	}

	// 1. Mark as cancelled so workers skip it if it's still sitting in workQueue
	m.cancelledJobs.Store(jobID, true)

	// 2. Immediately reflect status in statusStore
	m.statusStore.UpdateStageAndMessage(jobID, StageCancelled, "Job cancelled by user")

	// 3. If actively executing inside a worker, cancel its context
	if cancel, ok := m.cancelFuncs.Load(jobID); ok {
		cancel.(context.CancelFunc)()
		m.cancelFuncs.Delete(jobID)
	}

	return nil
}

func (m *Manager) workerLoop(ctx context.Context, workerID int) {
	slog.Info("Download worker started", "worker_id", workerID)
	for {
		select {
		case <-ctx.Done():
			return
		case jobID := <-m.workQueue:
			// Check if job was cancelled while waiting in queue
			if _, cancelled := m.cancelledJobs.LoadAndDelete(jobID); cancelled {
				slog.Info("Skipping job cancelled while queued", "job_id", jobID)
				continue
			}

			m.mu.RLock() // Acquire read lock to ensure yt-dlp binary isn't being updated
			m.processJob(ctx, jobID)
			m.mu.RUnlock()
		}
	}
}

func (m *Manager) processJob(ctx context.Context, jobID string) {
	// Early check in case of race conditions
	if status, ok := m.statusStore.Get(jobID); ok && status.Stage == StageCancelled {
		slog.Info("Job already cancelled before processing", "job_id", jobID)
		return
	}

	jobCtx, cancel := context.WithCancel(ctx)
	m.RegisterCancel(jobID, cancel)
	defer m.cancelFuncs.Delete(jobID)
	defer func() {
		_ = m.store.CleanupTempJobDir(jobID)
	}()

	slog.Info("Processing job started", "job_id", jobID)

	jobStatus, ok := m.statusStore.Get(jobID)
	if !ok || jobStatus.SourceURL == "" {
		slog.Error("Failed to fetch job record from in-memory store", "job_id", jobID)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, "Job metadata not found in memory store")
		return
	}
	sourceURL := jobStatus.SourceURL

	// Guard function: Returns true if context was cancelled.
	isCancelled := func() bool {
		return jobCtx.Err() != nil
	}

	// Early check: Ensure media isn't already ingested in SQLite by another completed job
	var existsInDB bool
	_ = m.db.QueryRowContext(jobCtx, `SELECT EXISTS(SELECT 1 FROM media WHERE source_url = ?)`, sourceURL).Scan(&existsInDB)
	if existsInDB {
		slog.Warn("Skipping job execution because URL already exists in database", "job_id", jobID, "url", sourceURL)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, "Media already exists in library")
		return
	}

	// 1. Inspecting (0% -> 5%)
	slog.Info("Step 1/5: Inspecting URL", "job_id", jobID, "url", sourceURL)
	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageInspecting, 2.0, "Inspecting remote media metadata")

	info, err := m.dl.Inspect(jobCtx, sourceURL)
	if err != nil {
		if isCancelled() {
			slog.Info("Job cancelled during inspection", "job_id", jobID)
			return
		}
		slog.Error("Inspection failed", "job_id", jobID, "error", err)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, fmt.Sprintf("Inspection failed: %v", err))
		return
	}

	if isCancelled() {
		return
	}

	slog.Info("Inspection complete", "job_id", jobID, "title", info.Title)
	m.statusStore.UpdateTitle(jobID, info.Title)

	// 2. Prepare Temp Staging (5%)
	slog.Info("Step 2/5: Creating temp directory", "job_id", jobID)
	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageInspecting, 5.0, "Creating temp directory")

	tempDir, err := m.store.CreateTempJobDir(jobID)
	if err != nil {
		if isCancelled() {
			return
		}
		slog.Error("Failed to create temp job directory", "job_id", jobID, "error", err)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, fmt.Sprintf("Failed to create temp job directory: %v", err))
		return
	}

	if isCancelled() {
		return
	}

	// 3. Downloading (5% -> 35%)
	slog.Info("Step 3/5: Downloading media stream", "job_id", jobID, "temp_dir", tempDir)
	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageDownloading, 5.0, "Downloading media stream")

	res, err := m.dl.Download(jobCtx, sourceURL, tempDir, func(prog DownloadProgress) {
		// Scale raw 0..100% download progress to 5%..35% of overall pipeline progress
		// Guard: Do not report progress if cancellation has been triggered
		if isCancelled() {
			return
		}
		weightedProgress := 5.0 + (prog.Percent * 0.30)
		m.statusStore.UpdateProgress(jobID, weightedProgress)
	})

	if err != nil {
		if isCancelled() {
			slog.Info("Job cancelled during download", "job_id", jobID)
			return
		}
		slog.Error("Download failed", "job_id", jobID, "error", err)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, fmt.Sprintf("Download failed: %v", err))
		return
	}

	if isCancelled() {
		return
	}
	slog.Info("Download complete", "job_id", jobID, "media_file", res.MediaFilePath)

	// 4. Processing / Remuxing via FFmpeg (35% -> 98%)
	slog.Info("Step 4/5: Remuxing with FFmpeg", "job_id", jobID)
	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageProcessing, 35.0, "Preparing media container...")

	mediaID := uuid.New().String()
	targetLibDir, err := m.store.CreateLibraryDir(mediaID)
	if err != nil {
		if isCancelled() {
			return
		}
		slog.Error("Failed to create library folder", "job_id", jobID, "error", err)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, fmt.Sprintf("Failed to create library folder: %v", err))
		return
	}

	targetMediaFile := filepath.Join(targetLibDir, "media.mp4")
	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageProcessing, 35.0, "Transcoding media stream to MP4 (0%)...")

	durationSec := info.Duration.Seconds()
	onRemuxProgress := func(ratio float64) {
		// Map 0.0 -> 1.0 ratio to overall pipeline progress between 35.0% and 95.0% (60% total weight)
		// Guard: Do not report progress if cancellation has been triggered
		if isCancelled() {
			return
		}
		scaledProgress := 35.0 + (ratio * 60.0)
		pctText := int(ratio * 100)
		m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageProcessing, scaledProgress, fmt.Sprintf("Transcoding media stream to MP4 (%d%%)...", pctText))
	}

	if err := m.ffmpeg.EnsureMP4(jobCtx, res.MediaFilePath, targetMediaFile, durationSec, onRemuxProgress); err != nil {
		if isCancelled() {
			slog.Info("Job cancelled during FFmpeg remuxing", "job_id", jobID)
			_ = os.RemoveAll(targetLibDir)
			return
		}
		slog.Error("FFmpeg remux failed", "job_id", jobID, "error", err)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, fmt.Sprintf("FFmpeg processing failed: %v", err))
		return
	}

	if isCancelled() {
		_ = os.RemoveAll(targetLibDir)
		return
	}

	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageProcessing, 95.0, "Extracting poster and thumbnails...")
	targetThumbnailFile := filepath.Join(targetLibDir, "poster.jpg")
	if res.ThumbnailPath != "" {
		_ = m.store.MoveFile(res.ThumbnailPath, targetThumbnailFile)
	} else {
		_ = m.ffmpeg.ExtractPosterFrame(jobCtx, targetMediaFile, targetThumbnailFile)
	}

	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageProcessing, 97.0, "Processing subtitle tracks...")

	subDestFolder := filepath.Join(targetLibDir, "subtitles")
	_ = os.MkdirAll(subDestFolder, 0755)

	for lang, path := range res.SubtitleFilePaths {
		destSub := filepath.Join(subDestFolder, fmt.Sprintf("%s.vtt", lang))
		_ = m.store.MoveFile(path, destSub)
		res.SubtitleFilePaths[lang] = destSub
	}

	if isCancelled() {
		_ = os.RemoveAll(targetLibDir)
		return
	}

	// 5. Ingestion into SQLite (98% -> 100%)
	slog.Info("Step 5/5: Ingesting into SQLite", "job_id", jobID, "media_id", mediaID)
	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageProcessing, 98.0, "Indexing media record into database...")

	query := `
		INSERT INTO media (
			id, source_platform, source_id, source_url, title, description,
			uploader, duration, upload_date, media_path, thumbnail_path,
			container, file_size, status
		) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
	`
	durationSec = float64(info.Duration.Seconds())
	fileSize := int64(0)
	if fi, err := os.Stat(targetMediaFile); err == nil {
		fileSize = fi.Size()
	}

	_, err = m.db.Exec(query,
		mediaID,
		info.Platform,
		info.SourceID,
		info.SourceURL,
		info.Title,
		info.Description,
		info.Uploader,
		durationSec,
		"",
		targetMediaFile,
		targetThumbnailFile,
		"mp4",
		fileSize,
		"ready",
	)
	if err != nil {
		slog.Error("Failed to index media record into database", "job_id", jobID, "error", err)
		m.statusStore.UpdateStageAndMessage(jobID, StageFailed, fmt.Sprintf("Failed to index media record: %v", err))
		return
	}

	for lang, subPath := range res.SubtitleFilePaths {
		subID := uuid.New().String()
		subQuery := `INSERT INTO subtitles (id, media_id, language, kind, format, path) VALUES (?, ?, ?, ?, ?, ?)`
		_, _ = m.db.Exec(subQuery, subID, mediaID, lang, "auto", "vtt", subPath)
	}

	slog.Info("Job completed successfully!", "job_id", jobID, "media_id", mediaID)
	m.statusStore.UpdateStageAndMessageWithProgress(jobID, StageCompleted, 100.0, "Media successfully processed and ingested into library")
}

// IsURLActiveOrDownloaded checks if a URL is currently processing/queued in memory or already exists in SQLite.
func (m *Manager) IsURLActiveOrDownloaded(sourceURL string) (bool, string, error) {
	// 1. Check in-memory status store for active or queued jobs with the same URL
	activeJobs := m.statusStore.GetAll()
	for _, status := range activeJobs {
		if status.SourceURL == sourceURL {
			switch status.Stage {
			case StageQueued, StageInspecting, StageDownloading, StageProcessing:
				return true, fmt.Sprintf("A download job for this URL is already queued or running (Job ID: %s)", status.JobID), nil
			}
		}
	}

	// 2. Check SQLite database for existing downloaded media
	var exists bool
	err := m.db.QueryRow(`SELECT EXISTS(SELECT 1 FROM media WHERE source_url = ?)`, sourceURL).Scan(&exists)
	if err != nil {
		return false, "", fmt.Errorf("database query error: %w", err)
	}
	if exists {
		return true, "This video has already been downloaded into your library", nil
	}

	return false, "", nil
}
