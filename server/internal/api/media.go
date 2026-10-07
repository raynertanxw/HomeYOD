package api

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"
)

type MediaHandler struct {
	db *sql.DB
}

func NewMediaHandler(db *sql.DB) *MediaHandler {
	return &MediaHandler{db: db}
}

type MediaItemResponse struct {
	ID           string    `json:"id"`
	Title        string    `json:"title"`
	SourceURL    string    `json:"source_url"`
	Uploader     string    `json:"uploader,omitempty"`
	Duration     float64   `json:"duration"`
	FileSize     int64     `json:"file_size"`
	HasThumbnail bool      `json:"has_thumbnail"`
	Subtitles    []string  `json:"subtitles"`
	CreatedAt    time.Time `json:"created_at"`
}

type MediaListResponse struct {
	Items      []MediaItemResponse `json:"items"`
	TotalCount int                 `json:"total_count"`
}

// List handles GET /api/media (returns all matching items sorted)
func (h *MediaHandler) List(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()

	search := strings.TrimSpace(q.Get("query"))
	sortBy := q.Get("sort_by")
	order := strings.ToUpper(q.Get("order"))

	validSorts := map[string]string{
		"created_at": "created_at",
		"title":      "title",
		"duration":   "duration",
		"file_size":  "file_size",
	}
	sortColumn, ok := validSorts[sortBy]
	if !ok {
		sortColumn = "created_at"
	}

	if order != "ASC" && order != "DESC" {
		order = "DESC"
	}

	whereClause := ""
	var args []interface{}
	if search != "" {
		whereClause = " WHERE title LIKE ? OR uploader LIKE ?"
		args = append(args, "%"+search+"%", "%"+search+"%")
	}

	dataQuery := fmt.Sprintf(`
		SELECT id, title, source_url, uploader, duration, file_size, thumbnail_path, created_at
		FROM media
		%s
		ORDER BY %s %s`, whereClause, sortColumn, order)

	rows, err := h.db.Query(dataQuery, args...)
	if err != nil {
		log.Printf("[MediaHandler] Query error: %v", err)
		http.Error(w, "Failed to query media items", http.StatusInternalServerError)
		return
	}
	defer rows.Close()

	items := make([]MediaItemResponse, 0)
	for rows.Next() {
		var item MediaItemResponse
		var uploader, thumbnailPath sql.NullString

		err := rows.Scan(
			&item.ID,
			&item.Title,
			&item.SourceURL,
			&uploader,
			&item.Duration,
			&item.FileSize,
			&thumbnailPath,
			&item.CreatedAt,
		)
		if err != nil {
			log.Printf("[MediaHandler] Scan error: %v", err)
			http.Error(w, "Error scanning media row", http.StatusInternalServerError)
			return
		}

		if uploader.Valid {
			item.Uploader = uploader.String
		}
		item.HasThumbnail = thumbnailPath.Valid && thumbnailPath.String != ""
		item.Subtitles = h.fetchSubtitleLangs(item.ID)

		items = append(items, item)
	}

	// Check if iteration stopped due to a database error
	if err := rows.Err(); err != nil {
		log.Printf("[MediaHandler] Rows iteration error: %v", err)
		http.Error(w, "Database iteration error", http.StatusInternalServerError)
		return
	}

	totalCount := len(items)

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(MediaListResponse{
		Items:      items,
		TotalCount: totalCount,
	})
}

// Get handles GET /api/media/{id}
func (h *MediaHandler) Get(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")

	var item MediaItemResponse
	var uploader, thumbnailPath sql.NullString

	query := `
		SELECT id, title, source_url, uploader, duration, file_size, thumbnail_path, created_at
		FROM media WHERE id = ?`

	err := h.db.QueryRow(query, id).Scan(
		&item.ID,
		&item.Title,
		&item.SourceURL,
		&uploader,
		&item.Duration,
		&item.FileSize,
		&thumbnailPath,
		&item.CreatedAt,
	)
	if errors.Is(err, sql.ErrNoRows) {
		http.Error(w, "Media item not found", http.StatusNotFound)
		return
	} else if err != nil {
		log.Printf("[MediaHandler] Get error: %v", err)
		http.Error(w, "Database error", http.StatusInternalServerError)
		return
	}

	if uploader.Valid {
		item.Uploader = uploader.String
	}
	item.HasThumbnail = thumbnailPath.Valid && thumbnailPath.String != ""
	item.Subtitles = h.fetchSubtitleLangs(item.ID)

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(item)
}

// Delete handles DELETE /api/media/{id}
func (h *MediaHandler) Delete(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")

	// 1. Get media_path so we know which directory to delete on disk
	var mediaPath string
	query := `SELECT media_path FROM media WHERE id = ?`
	err := h.db.QueryRow(query, id).Scan(&mediaPath)
	if errors.Is(err, sql.ErrNoRows) {
		http.Error(w, "Media item not found", http.StatusNotFound)
		return
	} else if err != nil {
		log.Printf("[MediaHandler] Delete fetch error: %v", err)
		http.Error(w, "Database error", http.StatusInternalServerError)
		return
	}

	// 2. Derive the item directory (e.g., data/library/<id>/)
	itemDir := filepath.Dir(mediaPath)

	// 3. Delete from DB (subtitles cascade automatically)
	result, err := h.db.Exec(`DELETE FROM media WHERE id = ?`, id)
	if err != nil {
		log.Printf("[MediaHandler] Delete media record error: %v", err)
		http.Error(w, "Failed to delete media record", http.StatusInternalServerError)
		return
	}

	rowsAffected, _ := result.RowsAffected()
	if rowsAffected == 0 {
		http.Error(w, "Media item not found", http.StatusNotFound)
		return
	}

	// 4. Purge media folder from disk
	if itemDir != "" && itemDir != "." {
		if err := os.RemoveAll(itemDir); err != nil {
			log.Printf("[MediaHandler] Failed to remove storage directory %s: %v", itemDir, err)
		}
	}

	w.WriteHeader(http.StatusNoContent)
}

func (h *MediaHandler) fetchSubtitleLangs(mediaID string) []string {
	langs := make([]string, 0)
	rows, err := h.db.Query(`SELECT language FROM subtitles WHERE media_id = ?`, mediaID)
	if err != nil {
		log.Printf("[MediaHandler] fetchSubtitleLangs query error: %v", err)
		return langs
	}
	defer rows.Close()

	for rows.Next() {
		var lang string
		if err := rows.Scan(&lang); err != nil {
			log.Printf("[MediaHandler] fetchSubtitleLangs scan error: %v", err)
			continue
		}
		langs = append(langs, lang)
	}

	if err := rows.Err(); err != nil {
		log.Printf("[MediaHandler] fetchSubtitleLangs iteration error: %v", err)
	}

	return langs
}
