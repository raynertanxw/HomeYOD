package download

import (
	"sort"
	"sync"
	"time"
)

type Stage string

const (
	StageQueued      Stage = "queued"
	StageInspecting  Stage = "inspecting"
	StageDownloading Stage = "downloading"
	StageProcessing  Stage = "processing"
	StageCompleted   Stage = "completed"
	StageFailed      Stage = "failed"
	StageCancelled   Stage = "cancelled"
)

type DownloadStatus struct {
	JobID     string    `json:"job_id"`
	SourceURL string    `json:"source_url,omitempty"`
	Title     string    `json:"title,omitempty"`
	Stage     Stage     `json:"stage"`
	Progress  float64   `json:"progress"`
	Message   string    `json:"message,omitempty"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
}

type DownloadStore struct {
	mu   sync.RWMutex
	jobs map[string]DownloadStatus
}

func NewDownloadStore() *DownloadStore {
	store := &DownloadStore{
		jobs: make(map[string]DownloadStatus),
	}
	// Run background cleanup task every 5 minutes
	go store.cleanupLoop()
	return store
}

// Get retrieves a single job status by jobID.
func (s *DownloadStore) Get(jobID string) (DownloadStatus, bool) {
	s.mu.RLock()
	defer s.mu.RUnlock()

	job, exists := s.jobs[jobID]
	return job, exists
}

// AddJobIfUnique checks if the URL is active or already queued, and adds it in a single locked transaction.
func (s *DownloadStore) AddJobIfUnique(jobID, sourceURL, title string) (bool, string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	for _, job := range s.jobs {
		if job.SourceURL == sourceURL {
			switch job.Stage {
			case StageQueued, StageInspecting, StageDownloading, StageProcessing:
				return false, job.JobID
			}
		}
	}

	displayTitle := title
	if displayTitle == "" {
		displayTitle = "New download job"
	}

	s.jobs[jobID] = DownloadStatus{
		JobID:     jobID,
		SourceURL: sourceURL,
		Title:     displayTitle,
		Stage:     StageQueued,
		Progress:  0.0,
		Message:   "Job queued",
		CreatedAt: time.Now(),
		UpdatedAt: time.Now(),
	}

	return true, ""
}

func (s *DownloadStore) UpdateTitle(jobID, title string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if job, exists := s.jobs[jobID]; exists {
		job.Title = title
		job.UpdatedAt = time.Now()
		s.jobs[jobID] = job
	}
}

func (s *DownloadStore) UpdateProgress(jobID string, progress float64) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if job, exists := s.jobs[jobID]; exists {
		job.Progress = progress
		job.UpdatedAt = time.Now()
		s.jobs[jobID] = job
	}
}

func (s *DownloadStore) UpdateProgressWithMessage(jobID string, progress float64, message string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if job, exists := s.jobs[jobID]; exists {
		job.Progress = progress
		job.Message = message
		job.UpdatedAt = time.Now()
		s.jobs[jobID] = job
	}
}

func (s *DownloadStore) UpdateStageAndMessageWithProgress(jobID string, stage Stage, progress float64, message string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if job, exists := s.jobs[jobID]; exists {
		job.Stage = stage
		job.Progress = progress
		job.Message = message
		job.UpdatedAt = time.Now()
		s.jobs[jobID] = job
	}
}

func (s *DownloadStore) UpdateStageAndMessage(jobID string, stage Stage, message string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if job, exists := s.jobs[jobID]; exists {
		job.Stage = stage
		job.Message = message
		job.UpdatedAt = time.Now()
		s.jobs[jobID] = job
	}

}

// GetAllReturns all active/recent jobs modified within the last 24hrs
func (s *DownloadStore) GetAll() []DownloadStatus {
	s.mu.RLock()
	defer s.mu.RUnlock()

	cutoff := time.Now().Add(-24 * time.Hour)
	result := make([]DownloadStatus, 0, len(s.jobs))

	for _, job := range s.jobs {
		if job.UpdatedAt.After(cutoff) {
			result = append(result, job)
		}
	}

	// Sort Newest First (descending by CreatedAt)
	// Swap '>' to '<' if you prefer Oldest First
	sort.Slice(result, func(i, j int) bool {
		return result[i].CreatedAt.After(result[j].CreatedAt)
	})

	return result
}

// Automatic cleanup for jobs older than 24 hours
func (s *DownloadStore) cleanupLoop() {
	ticker := time.NewTicker(5 * time.Minute)
	for range ticker.C {
		s.mu.Lock()
		cutoff := time.Now().Add(-24 * time.Hour)
		for id, job := range s.jobs {
			jobFinished := job.Stage == StageCompleted || job.Stage == StageFailed || job.Stage == StageCancelled
			if jobFinished && job.UpdatedAt.Before(cutoff) {
				delete(s.jobs, id)
			}
		}
		s.mu.Unlock()
	}
}
