package api

import (
	"net/http"
)

func NewRouter(sysHandler *SystemHandler, dlHandler *DownloadHandler, streamHandler *StreamHandler, mediaHandler *MediaHandler) http.Handler {
	mux := http.NewServeMux()

	// API Routes
	mux.HandleFunc("GET /api/system/status", sysHandler.Status)
	mux.HandleFunc("POST /api/inspect", dlHandler.Inspect)
	mux.HandleFunc("POST /api/downloads", dlHandler.Create)
	mux.HandleFunc("GET /api/downloads/status", dlHandler.GetStatus)
	mux.HandleFunc("POST /api/downloads/{id}/cancel", dlHandler.Cancel)

	mux.HandleFunc("GET /api/media/{id}/stream", streamHandler.ServeMediaStream)
	mux.HandleFunc("GET /api/media/{id}/download-subtitled/{lang}", streamHandler.ServeSubtitledStream)
	mux.HandleFunc("GET /api/media/{id}/thumbnail", streamHandler.ServeThumbnail)
	mux.HandleFunc("GET /api/media/{id}/subtitles/{lang}", streamHandler.ServeSubtitle)

	mux.HandleFunc("GET /api/media", mediaHandler.List)
	mux.HandleFunc("GET /api/media/{id}", mediaHandler.Get)
	mux.HandleFunc("DELETE /api/media/{id}", mediaHandler.Delete)

	return mux
}
