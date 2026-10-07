package config

import (
	"os"
	"path/filepath"
	"strconv"
)

type Config struct {
	ServerHost          string
	ServerPort          int
	DataDir             string
	YtdlpPath           string
	FfmpegPath          string
	FfprobePath         string
	DownloadConcurrency int
	LogLevel            string
}

func Load() *Config {
	dataDir := getEnv("DATA_DIR", "./data")
	absDataDir, err := filepath.Abs(dataDir)
	if err != nil {
		absDataDir = dataDir
	}

	return &Config{
		ServerHost:          getEnv("SERVER_HOST", "0.0.0.0"),
		ServerPort:          getEnvAsInt("SERVER_PORT", 10800),
		DataDir:             absDataDir,
		YtdlpPath:           getEnv("YTDLP_PATH", "yt-dlp"),
		FfmpegPath:          getEnv("FFMPEG_PATH", "ffmpeg"),
		FfprobePath:         getEnv("FFPROBE_PATH", "ffprobe"),
		DownloadConcurrency: getEnvAsInt("DOWNLOAD_CONCURRENCY", 1),
		LogLevel:            getEnv("LOG_LEVEL", "info"),
	}
}

func (c *Config) DatabasePath() string {
	return filepath.Join(c.DataDir, "database", "library.sqlite")
}

func (c *Config) LibraryDir() string {
	return filepath.Join(c.DataDir, "library")
}

func (c *Config) TempDir() string {
	return filepath.Join(c.DataDir, "temp")
}

func getEnv(key, fallback string) string {
	if val, ok := os.LookupEnv(key); ok && val != "" {
		return val
	}
	return fallback
}

func getEnvAsInt(key string, fallback int) int {
	if valStr, ok := os.LookupEnv(key); ok {
		if val, err := strconv.Atoi(valStr); err == nil {
			return val
		}
	}
	return fallback
}
