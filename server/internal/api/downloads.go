package api

import (
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"

	"media-server/internal/download"

	"github.com/google/uuid"
)

type DownloadHandler struct {
	downloader  download.Downloader
	manager     *download.Manager
	statusStore *download.DownloadStore
	db          *sql.DB
}

func NewDownloadHandler(dl download.Downloader, mgr *download.Manager, statusStore *download.DownloadStore, db *sql.DB) *DownloadHandler {
	return &DownloadHandler{
		downloader:  dl,
		manager:     mgr,
		statusStore: statusStore,
		db:          db,
	}
}

type InspectRequest struct {
	URL string `json:"url"`
}

type CreateDownloadRequest struct {
	URL   string `json:"url"`
	Title string `json:"title"`
}

func (h *DownloadHandler) Inspect(w http.ResponseWriter, r *http.Request) {
	var req InspectRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || req.URL == "" {
		http.Error(w, `{"error":"invalid or missing 'url' parameter"}`, http.StatusBadRequest)
		return
	}

	info, err := h.downloader.Inspect(r.Context(), req.URL)
	if err != nil {
		http.Error(w, jsonError(err.Error()), http.StatusInternalServerError)
		return
	}

	// Check for duplicates
	var existingID string
	checkQuery := `SELECT id FROM media WHERE source_platform = ? AND source_id = ? LIMIT 1`
	err = h.db.QueryRowContext(r.Context(), checkQuery, info.Platform, info.SourceID).Scan(&existingID)

	w.Header().Set("Content-Type", "application/json")

	if err == nil {
		// Media exists: Return HTTP 409 Conflict with details
		w.WriteHeader(http.StatusConflict)
		_ = json.NewEncoder(w).Encode(map[string]any{
			"already_exists": true,
			"existing_id":    existingID,
			"title":          info.Title,
			"uploader":       info.Uploader,
			"thumbnail_url":  info.ThumbnailURL,
			"error":          "This media has already been downloaded and exists in your library.",
		})
		return
	} else if err != sql.ErrNoRows {
		http.Error(w, jsonError(fmt.Sprintf("Database query error: %v", err)), http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(info)
}

func (h *DownloadHandler) Create(w http.ResponseWriter, r *http.Request) {
	var req CreateDownloadRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || req.URL == "" {
		http.Error(w, `{"error":"invalid or missing 'url' parameter"}`, http.StatusBadRequest)
		return
	}

	// 1. Check if video already exists in SQLite DB
	if activeOrExists, reason, err := h.manager.IsURLActiveOrDownloaded(req.URL); err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInternalServerError)
		_ = json.NewEncoder(w).Encode(map[string]string{"error": "Failed to check download status"})
		return
	} else if activeOrExists {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusConflict) // 409 Conflict
		_ = json.NewEncoder(w).Encode(map[string]string{"error": reason})
		return
	}

	// 2. Atomically insert job into store if unique with optional pre-inspected title
	jobID := uuid.New().String()
	added, existingJobID := h.statusStore.AddJobIfUnique(jobID, req.URL, req.Title)
	if !added {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusConflict)
		_ = json.NewEncoder(w).Encode(map[string]string{
			"error": fmt.Sprintf("A download job for this URL is already queued or running (Job ID: %s)", existingJobID),
		})
		return
	}

	// 3. Enqueue job to worker channel
	h.manager.Enqueue(jobID)

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	_ = json.NewEncoder(w).Encode(map[string]string{
		"id":     jobID,
		"status": string(download.StageQueued),
	})
}

// GetStatus handles GET /api/downloads/status
func (h *DownloadHandler) GetStatus(w http.ResponseWriter, r *http.Request) {
	statuses := h.statusStore.GetAll()

	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(statuses)
}

func jsonError(msg string) string {
	b, _ := json.Marshal(map[string]string{"error": msg})
	return string(b)
}

// Cancel handles POST /api/downloads/{id}/cancel
func (h *DownloadHandler) Cancel(w http.ResponseWriter, r *http.Request) {
	jobID := r.PathValue("id")
	if jobID == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		_ = json.NewEncoder(w).Encode(map[string]string{"error": "missing download ID"})
		return
	}

	if err := h.manager.CancelJob(jobID); err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		_ = json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}

	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(map[string]string{
		"message": "download job cancel requested",
		"id":      jobID,
	})
}
