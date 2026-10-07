package main

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"media-server/internal/api"
	"media-server/internal/config"
	"media-server/internal/database"
	"media-server/internal/download"
	"media-server/internal/media"
	"media-server/internal/updater"
	"media-server/migrations"
)

const (
	certPath = "/etc/certs/server.crt"
	keyPath  = "/etc/certs/server.key"
)

func fileExists(filename string) bool {
	info, err := os.Stat(filename)
	if os.IsNotExist(err) {
		return false
	}
	return !info.IsDir()
}

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	slog.SetDefault(logger)

	cfg := config.Load()
	slog.Info("Starting Media Server", "host", cfg.ServerHost, "port", cfg.ServerPort, "data_dir", cfg.DataDir)

	db, err := database.Open(cfg.DatabasePath())
	if err != nil {
		slog.Error("Database initialization failed", "error", err)
		os.Exit(1)
	}
	defer db.Close()

	if err := database.Migrate(db, migrations.InitialMigration); err != nil {
		slog.Error("Database migration failed", "error", err)
		os.Exit(1)
	}

	store, err := media.NewLocalMediaStore(cfg.LibraryDir(), cfg.TempDir())
	if err != nil {
		slog.Error("Media store initialization failed", "error", err)
		os.Exit(1)
	}

	appCtx, appCancel := context.WithCancel(context.Background())
	defer appCancel()

	ffmpeg := media.NewFFmpegProcessor(cfg.FfmpegPath, cfg.FfprobePath)
	statusStore := download.NewDownloadStore()
	ytdlp := download.NewYtDlpDownloader(cfg.YtdlpPath)
	dlManager := download.NewManager(db, statusStore, store, ytdlp, ffmpeg, cfg.DownloadConcurrency)
	dlManager.Start(appCtx)

	// Start daily yt-dlp auto-update (every 24 hours)
	updater.StartAutoUpdate(cfg.YtdlpPath, 24*time.Hour, dlManager)

	dlHandler := api.NewDownloadHandler(ytdlp, dlManager, statusStore, db)
	sysHandler := api.NewSystemHandler()
	streamHandler := api.NewStreamHandler(db)
	mediaHandler := api.NewMediaHandler(db)
	router := api.NewRouter(sysHandler, dlHandler, streamHandler, mediaHandler)

	addr := fmt.Sprintf("%s:%d", cfg.ServerHost, cfg.ServerPort)
	srv := &http.Server{
		Addr:         addr,
		Handler:      router,
		ReadTimeout:  15 * time.Second,
		WriteTimeout: 15 * time.Second,
		IdleTimeout:  60 * time.Second,
	}

	shutdownComplete := make(chan struct{})
	go func() {
		sigChan := make(chan os.Signal, 1)
		signal.Notify(sigChan, os.Interrupt, syscall.SIGTERM)
		<-sigChan

		slog.Info("Shutting down HTTP server and download workers...")
		appCancel() // Cancel running workers & subprocesses

		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()

		if err := srv.Shutdown(ctx); err != nil {
			slog.Error("HTTP shutdown error", "error", err)
		}
		close(shutdownComplete)
	}()

	isDev := os.Getenv("APP_ENV") == "dev"
	hasCerts := fileExists(certPath) && fileExists(keyPath)

	if hasCerts && !isDev {
		slog.Info("SSL certificates found. Starting HTTPS server", "address", net.JoinHostPort(cfg.ServerHost, fmt.Sprintf("%d", cfg.ServerPort)))
		if err := srv.ListenAndServeTLS(certPath, keyPath); err != nil && !errors.Is(err, http.ErrServerClosed) {
			slog.Error("HTTPS server encountered error", "error", err)
			os.Exit(1)
		}
	} else {
		if isDev {
			slog.Info("APP_ENV=dev set. Forcing HTTP mode for local development", "address", net.JoinHostPort(cfg.ServerHost, fmt.Sprintf("%d", cfg.ServerPort)))
		} else {
			slog.Info("No SSL certificates found. Starting HTTP server", "address", net.JoinHostPort(cfg.ServerHost, fmt.Sprintf("%d", cfg.ServerPort)))
		}

		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			slog.Error("HTTP server encountered error", "error", err)
			os.Exit(1)
		}
	}

	<-shutdownComplete
	slog.Info("Server shutdown clean")
}
