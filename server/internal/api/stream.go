package api

import (
	"database/sql"
	"fmt"
	"log"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

type StreamHandler struct {
	db *sql.DB
}

func NewStreamHandler(db *sql.DB) *StreamHandler {
	return &StreamHandler{db: db}
}

func (h *StreamHandler) ServeMediaStream(w http.ResponseWriter, r *http.Request) {
	mediaID := r.PathValue("id")

	var mediaPath, title string
	query := `SELECT media_path, title FROM media WHERE id = ?`
	err := h.db.QueryRow(query, mediaID).Scan(&mediaPath, &title)
	if err == sql.ErrNoRows {
		http.Error(w, "Media item not found", http.StatusNotFound)
		return
	} else if err != nil {
		http.Error(w, "Database error", http.StatusInternalServerError)
		return
	}

	if _, err := os.Stat(mediaPath); os.IsNotExist(err) {
		http.Error(w, "Media file missing from disk", http.StatusNotFound)
		return
	}

	// 1. Sanitize filename & sanitize illegal path characters
	ext := filepath.Ext(mediaPath)
	if ext == "" {
		ext = ".mp4"
	}

	if title == "" {
		title = "media"
	}

	// Remove path delimiters to avoid header injection or path safety issues
	cleanTitle := strings.Map(func(r rune) rune {
		if r == '/' || r == '\\' || r == '"' {
			return '_'
		}
		return r
	}, title)

	filename := cleanTitle + ext

	// 2. Determine disposition mode (inline for video streaming vs attachment for direct downloads)
	// Pass ?download=true from frontend if you want to force download dialog
	dispositionType := "inline"
	if r.URL.Query().Get("download") == "true" {
		dispositionType = "attachment"
	}

	// 3. Format header according to RFC 5987 (handles UTF-8, Japanese, spaces, and non-ASCII chars cleanly)
	encodedFilename := url.PathEscape(filename)
	disposition := fmt.Sprintf(`%s; filename="%s"; filename*=UTF-8''%s`, dispositionType, filename, encodedFilename)

	w.Header().Set("Content-Type", "video/mp4")
	w.Header().Set("Accept-Ranges", "bytes")
	w.Header().Set("Content-Disposition", disposition)

	// http.ServeFile handles 206 Partial Content, Range Requests, and Byte Seeking natively
	http.ServeFile(w, r, mediaPath)
}

func (h *StreamHandler) ServeThumbnail(w http.ResponseWriter, r *http.Request) {
	mediaID := r.PathValue("id")

	var thumbnailPath sql.NullString
	query := `SELECT thumbnail_path FROM media WHERE id = ?`
	err := h.db.QueryRow(query, mediaID).Scan(&thumbnailPath)
	if err == sql.ErrNoRows || !thumbnailPath.Valid || thumbnailPath.String == "" {
		http.Error(w, "Thumbnail not found", http.StatusNotFound)
		return
	} else if err != nil {
		http.Error(w, "Database error", http.StatusInternalServerError)
		return
	}

	if _, err := os.Stat(thumbnailPath.String); os.IsNotExist(err) {
		http.Error(w, "Thumbnail file missing on disk", http.StatusNotFound)
		return
	}

	w.Header().Set("Content-Type", "image/jpeg")
	http.ServeFile(w, r, thumbnailPath.String)
}

func (h *StreamHandler) ServeSubtitle(w http.ResponseWriter, r *http.Request) {
	mediaID := r.PathValue("id")
	lang := r.PathValue("lang")

	var subPath string
	query := `SELECT path FROM subtitles WHERE media_id = ? AND language = ?`
	err := h.db.QueryRow(query, mediaID, lang).Scan(&subPath)
	if err == sql.ErrNoRows {
		http.Error(w, "Subtitle not found", http.StatusNotFound)
		return
	} else if err != nil {
		http.Error(w, "Database error", http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "text/vtt")
	http.ServeFile(w, r, subPath)
}

// ServeSubtitledStream handles GET /api/media/{id}/download-subtitled/{lang}
func (h *StreamHandler) ServeSubtitledStream(w http.ResponseWriter, r *http.Request) {
	mediaID := r.PathValue("id")
	lang := r.PathValue("lang")

	// 1. Retrieve media path & title
	var mediaPath, title string
	mediaQuery := `SELECT media_path, title FROM media WHERE id = ?`
	err := h.db.QueryRow(mediaQuery, mediaID).Scan(&mediaPath, &title)
	if err == sql.ErrNoRows {
		http.Error(w, "Media item not found", http.StatusNotFound)
		return
	} else if err != nil {
		http.Error(w, "Database error", http.StatusInternalServerError)
		return
	}

	// 2. Retrieve subtitle path
	var subPath string
	subQuery := `SELECT path FROM subtitles WHERE media_id = ? AND language = ?`
	err = h.db.QueryRow(subQuery, mediaID, lang).Scan(&subPath)
	if err == sql.ErrNoRows {
		http.Error(w, "Subtitle track not found for specified language", http.StatusNotFound)
		return
	} else if err != nil {
		http.Error(w, "Database error", http.StatusInternalServerError)
		return
	}

	// 3. Verify files exist on disk
	if _, err := os.Stat(mediaPath); os.IsNotExist(err) {
		http.Error(w, "Media file missing from disk", http.StatusNotFound)
		return
	}
	if _, err := os.Stat(subPath); os.IsNotExist(err) {
		http.Error(w, "Subtitle file missing from disk", http.StatusNotFound)
		return
	}

	// 4. Sanitize title for file download header
	if title == "" {
		title = "media"
	}
	cleanTitle := strings.Map(func(r rune) rune {
		if r == '/' || r == '\\' || r == '"' {
			return '_'
		}
		return r
	}, title)

	filename := fmt.Sprintf("%s_%s.mp4", cleanTitle, lang)
	encodedFilename := url.PathEscape(filename)
	disposition := fmt.Sprintf(`attachment; filename="%s"; filename*=UTF-8''%s`, filename, encodedFilename)

	// 5. Create a temporary file to mux into
	tempFile, err := os.CreateTemp(os.TempDir(), "subtitled-*.mp4")
	if err != nil {
		http.Error(w, "Failed to create temp file", http.StatusInternalServerError)
		return
	}
	tempPath := tempFile.Name()
	tempFile.Close() // Close immediately so FFmpeg can write to it

	// Clean up automatically when this handler exits (after the download finishes)
	defer os.Remove(tempPath)

	// 6. Spawn FFmpeg process to write directly to the temp file
	cmd := exec.CommandContext(r.Context(), "ffmpeg",
		"-i", mediaPath,
		"-i", subPath,
		"-map", "0:v",
		"-map", "0:a?",
		"-map", "1:s:0",
		"-c:v", "copy",
		"-c:a", "copy",
		"-c:s", "mov_text",
		"-metadata:s:s:0", "language=eng", // NOTE: Hardcoded for apple, only accepts ISO 639-2 code for language.
		"-metadata:s:s:0", fmt.Sprintf("title=%s", strings.ToUpper(lang)),
		"-metadata:s:s:0", fmt.Sprintf("handler_name=%s Subtitles", strings.ToUpper(lang)),
		"-y", // Overwrite output file
		tempPath,
	)

	// Suppress logging unless there's a real failure
	if err := cmd.Run(); err != nil {
		if r.Context().Err() == nil {
			log.Printf("[StreamHandler] FFmpeg muxing error: %v", err)
			http.Error(w, "Failed to process subtitle muxing", http.StatusInternalServerError)
		}
		return
	}

	// 7. Serve the completed file natively
	// http.ServeFile automatically handles Content-Length and byte ranges!
	w.Header().Set("Content-Type", "video/mp4")
	w.Header().Set("Content-Disposition", disposition)
	http.ServeFile(w, r, tempPath)
}
