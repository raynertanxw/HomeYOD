package download

import (
	"context"
	"time"
)

type FormatInfo struct {
	FormatID   string  `json:"format_id"`
	Extension  string  `json:"ext"`
	Resolution string  `json:"resolution"`
	VideoCodec string  `json:"vcodec"`
	AudioCodec string  `json:"acodec"`
	Filesize   int64   `json:"filesize,omitempty"`
	TBR        float64 `json:"tbr,omitempty"`
}

type SubtitleInfo struct {
	Language string `json:"language"`
	Kind     string `json:"kind"` // "manual" or "auto"
	Ext      string `json:"ext"`
}

type MediaInfo struct {
	SourceURL    string         `json:"source_url"`
	SourceID     string         `json:"source_id"`
	Platform     string         `json:"platform"`
	Title        string         `json:"title"`
	Description  string         `json:"description"`
	Uploader     string         `json:"uploader"`
	Duration     time.Duration  `json:"duration_seconds"`
	ThumbnailURL string         `json:"thumbnail_url"`
	Formats      []FormatInfo   `json:"formats"`
	Subtitles    []SubtitleInfo `json:"subtitles"`
}

type DownloadProgress struct {
	Percent float64
}

type ProgressFunc func(progress DownloadProgress)

type DownloadResult struct {
	MediaFilePath     string
	ThumbnailPath     string
	SubtitleFilePaths map[string]string // lang -> filepath
}

type Downloader interface {
	Inspect(ctx context.Context, url string) (*MediaInfo, error)
	Download(ctx context.Context, url string, outputDir string, progressCb ProgressFunc) (*DownloadResult, error)
}
