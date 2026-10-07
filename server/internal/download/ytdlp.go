package download

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

type YtDlpDownloader struct {
	binaryPath string
}

func NewYtDlpDownloader(binaryPath string) *YtDlpDownloader {
	if binaryPath == "" {
		binaryPath = "yt-dlp"
	}
	return &YtDlpDownloader{binaryPath: binaryPath}
}

// yt-dlp raw JSON schema mapping (partial)
type ytdlpDumpOutput struct {
	ID          string  `json:"id"`
	Extractor   string  `json:"extractor_key"`
	Title       string  `json:"title"`
	Description string  `json:"description"`
	Uploader    string  `json:"uploader"`
	Duration    float64 `json:"duration"`
	Thumbnail   string  `json:"thumbnail"`
	WebpageURL  string  `json:"webpage_url"`
	Formats     []struct {
		FormatID   string  `json:"format_id"`
		Ext        string  `json:"ext"`
		Resolution string  `json:"resolution"`
		VCodec     string  `json:"vcodec"`
		ACodec     string  `json:"acodec"`
		Filesize   int64   `json:"filesize"`
		TBR        float64 `json:"tbr"`
	} `json:"formats"`
	Subtitles map[string][]struct {
		Ext string `json:"ext"`
	} `json:"subtitles"`
	AutoSubtitles map[string][]struct {
		Ext string `json:"ext"`
	} `json:"automatic_captions"`
}

func (y *YtDlpDownloader) Inspect(ctx context.Context, rawURL string) (*MediaInfo, error) {
	cmd := exec.CommandContext(ctx, y.binaryPath,
		"--dump-single-json",
		"--skip-download",
		"--no-warnings",
		"--no-playlist",
		rawURL,
	)

	var stdout, stderr bytes.Buffer
	cmd.Stdout = &stdout
	cmd.Stderr = &stderr

	if err := cmd.Run(); err != nil {
		return nil, fmt.Errorf("yt-dlp inspection failed: %w (stderr: %s)", err, strings.TrimSpace(stderr.String()))
	}

	var raw ytdlpDumpOutput
	if err := json.Unmarshal(stdout.Bytes(), &raw); err != nil {
		return nil, fmt.Errorf("failed to parse yt-dlp JSON response: %w", err)
	}

	info := &MediaInfo{
		SourceURL:    raw.WebpageURL,
		SourceID:     raw.ID,
		Platform:     raw.Extractor,
		Title:        raw.Title,
		Description:  raw.Description,
		Uploader:     raw.Uploader,
		Duration:     time.Duration(raw.Duration) * time.Second,
		ThumbnailURL: raw.Thumbnail,
		Formats:      make([]FormatInfo, 0, len(raw.Formats)),
		Subtitles:    make([]SubtitleInfo, 0),
	}

	if info.SourceURL == "" {
		info.SourceURL = rawURL
	}

	for _, f := range raw.Formats {
		info.Formats = append(info.Formats, FormatInfo{
			FormatID:   f.FormatID,
			Extension:  f.Ext,
			Resolution: f.Resolution,
			VideoCodec: f.VCodec,
			AudioCodec: f.ACodec,
			Filesize:   f.Filesize,
			TBR:        f.TBR,
		})
	}

	for lang, items := range raw.Subtitles {
		ext := "vtt"
		if len(items) > 0 && items[0].Ext != "" {
			ext = items[0].Ext
		}
		info.Subtitles = append(info.Subtitles, SubtitleInfo{
			Language: lang,
			Kind:     "manual",
			Ext:      ext,
		})
	}

	for lang, items := range raw.AutoSubtitles {
		ext := "vtt"
		if len(items) > 0 && items[0].Ext != "" {
			ext = items[0].Ext
		}
		info.Subtitles = append(info.Subtitles, SubtitleInfo{
			Language: lang,
			Kind:     "auto",
			Ext:      ext,
		})
	}

	return info, nil
}

// Check if video has manual English subtitles
func (y *YtDlpDownloader) hasManualEnglishSubs(ctx context.Context, url string) (bool, error) {
	cmd := exec.CommandContext(ctx, y.binaryPath, "--dump-json", "--no-playlist", url)
	output, err := cmd.Output()
	if err != nil {
		return false, err
	}

	var meta struct {
		Subtitles map[string]interface{} `json:"subtitles"`
	}
	if err := json.Unmarshal(output, &meta); err != nil {
		return false, err
	}

	// Look for manual English tracks (en, en-US, en-GB, etc.)
	for lang := range meta.Subtitles {
		if strings.HasPrefix(strings.ToLower(lang), "en") {
			return true, nil
		}
	}
	return false, nil
}

// Regex to capture yt-dlp progress output: [download] 42.1% of ~10.50MiB at 1.20MiB/s ETA 00:05
var progressRegex = regexp.MustCompile(`\[download\]\s+([\d\.]+)%\s+of\s+~?([\d\.]+)(\w+)\s+at\s+([\d\.]+)(\w+/s|\w+)\s+ETA\s+([\d:]+)`)

// Allowed video/audio container extensions
var validMediaExts = map[string]bool{
	".mp4":  true,
	".webm": true,
	".mkv":  true,
	".m4a":  true,
	".mp3":  true,
	".mov":  true,
	".avi":  true,
	".flv":  true,
}

func (y *YtDlpDownloader) Download(ctx context.Context, url string, outputDir string, progressCb ProgressFunc) (*DownloadResult, error) {
	outputTemplate := filepath.Join(outputDir, "media.%(ext)s")
	subDir := filepath.Join(outputDir, "subtitles")
	if err := os.MkdirAll(subDir, 0755); err != nil {
		return nil, fmt.Errorf("failed to create subtitles dir: %w", err)
	}
	subOutputTemplate := filepath.Join(subDir, "%(lang)s.%(ext)s")

	args := []string{
		"--no-playlist",
		// Prioritize H.264 (avc1) + AAC (m4a) for fast remuxing and QuickTime compatibility, fallback to best overall if missing
		"--format", "bestvideo[ext=mp4][vcodec^=avc1]+bestaudio[ext=m4a]/bestvideo+bestaudio/best",
		"--merge-output-format", "mp4",

		"--write-sub",           // Download official/manual subtitles
		"--sub-lang", "en.*,en", // Fetch all English regional variants (en-US, en-GB, etc.)
		"--sub-format", "vtt",

		"--write-thumbnail",
		"--convert-thumbnails", "jpg",
		"--ignore-errors", // Don't abort video download if subtitles fail (e.g. 429)
		"-o", outputTemplate,
		"-o", "subtitle:" + subOutputTemplate,
		"-o", "thumbnail:" + filepath.Join(outputDir, "thumbnail.%(ext)s"),
		"--newline",
		url,
	}

	hasManual, _ := y.hasManualEnglishSubs(ctx, url)
	if !hasManual {
		args = append(args, "--write-auto-subs") // Download YouTube auto-generated captions fallback
	}

	cmd := exec.CommandContext(ctx, y.binaryPath, args...)

	var stderrBuf bytes.Buffer
	cmd.Stderr = &stderrBuf

	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return nil, fmt.Errorf("failed to open stdout pipe: %w", err)
	}

	if err := cmd.Start(); err != nil {
		return nil, fmt.Errorf("failed to start yt-dlp: %w", err)
	}

	scanner := bufio.NewScanner(stdout)
	for scanner.Scan() {
		line := scanner.Text()
		if progressCb != nil {
			if prog, ok := parseProgressLine(line); ok {
				progressCb(prog)
			}
		}
	}

	cmdErr := cmd.Wait()

	// Inspect output directory strictly for media vs thumbnail files
	res := &DownloadResult{
		SubtitleFilePaths: make(map[string]string),
	}

	entries, err := os.ReadDir(outputDir)
	if err != nil {
		return nil, fmt.Errorf("failed to read output dir: %w", err)
	}

	for _, entry := range entries {
		if entry.IsDir() {
			continue
		}
		name := entry.Name()
		full := filepath.Join(outputDir, name)
		ext := strings.ToLower(filepath.Ext(name))

		// Check if file is a valid video/audio media file
		if validMediaExts[ext] && strings.HasPrefix(name, "media.") {
			res.MediaFilePath = full
		} else if ext == ".jpg" || ext == ".png" || ext == ".webp" {
			if strings.HasPrefix(name, "thumbnail.") {
				res.ThumbnailPath = full
			}
		}
	}

	// Parse downloaded subtitle files dynamically preserving exact language variants
	if subEntries, err := os.ReadDir(subDir); err == nil {
		for _, entry := range subEntries {
			if !entry.IsDir() && strings.HasSuffix(entry.Name(), ".vtt") {
				rawName := entry.Name()
				ext := filepath.Ext(rawName) // ".vtt"

				// baseName will be e.g. "en", "en-US", "en-GB", "media.en-GB" depending on template
				baseName := strings.TrimSuffix(rawName, ext)
				parts := strings.Split(baseName, ".")

				// Extract exact lang tag (e.g. "en-US", "en-GB", "en")
				lang := parts[len(parts)-1]
				if lang == "" || lang == "media" {
					lang = "en"
				}

				res.SubtitleFilePaths[lang] = filepath.Join(subDir, rawName)
			}
		}
	}

	// If the media file exists, treat as success even if yt-dlp exited with minor warnings
	if res.MediaFilePath == "" {
		return nil, fmt.Errorf("yt-dlp download failed and no valid video/audio file produced: %v (stderr: %s)", cmdErr, strings.TrimSpace(stderrBuf.String()))
	}

	return res, nil
}

func parseProgressLine(line string) (DownloadProgress, bool) {
	matches := progressRegex.FindStringSubmatch(line)
	if len(matches) < 7 {
		return DownloadProgress{}, false
	}

	percent, _ := strconv.ParseFloat(matches[1], 64)
	return DownloadProgress{
		Percent: percent,
	}, true
}
