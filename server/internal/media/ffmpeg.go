package media

import (
	"bufio"
	"context"
	"fmt"
	"os/exec"
	"strconv"
	"strings"
)

type FFmpegProcessor struct {
	ffmpegPath  string
	ffprobePath string
}

func NewFFmpegProcessor(ffmpegPath, ffprobePath string) *FFmpegProcessor {
	if ffmpegPath == "" {
		ffmpegPath = "ffmpeg"
	}
	if ffprobePath == "" {
		ffprobePath = "ffprobe"
	}
	return &FFmpegProcessor{
		ffmpegPath:  ffmpegPath,
		ffprobePath: ffprobePath,
	}
}

// EnsureMP4 transcodes incoming media streams to standard H.264/AAC MP4,
// ensuring native compatibility with QuickTime Player, Safari, and iOS devices.
// Emits ratio progress (0.0 to 1.0) via progressCallback if durationSec > 0.
func (f *FFmpegProcessor) EnsureMP4(ctx context.Context, inputPath, outputPath string, durationSec float64, progressCallback func(progress float64)) error {
	args := []string{
		"-y",
		"-progress", "pipe:1",
		"-i", inputPath,
		"-c:v", "libx264",
		"-preset", "fast",
		"-crf", "22",
		"-c:a", "aac",
		"-b:a", "192k",
		"-movflags", "+faststart",
		outputPath,
	}

	cmd := exec.CommandContext(ctx, f.ffmpegPath, args...)

	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return fmt.Errorf("failed to get stdout pipe: %w", err)
	}

	if err := cmd.Start(); err != nil {
		return fmt.Errorf("ffmpeg failed to start: %w", err)
	}

	// Read stdout line by line for -progress key-value pairs
	scanner := bufio.NewScanner(stdout)
	for scanner.Scan() {
		line := scanner.Text()
		parts := strings.SplitN(line, "=", 2)
		if len(parts) == 2 && parts[0] == "out_time_us" && durationSec > 0 && progressCallback != nil {
			if microsecs, err := strconv.ParseFloat(parts[1], 64); err == nil {
				currentSec := microsecs / 1000000.0
				ratio := currentSec / durationSec
				if ratio > 1.0 {
					ratio = 1.0
				}
				progressCallback(ratio)
			}
		}
	}

	if err := cmd.Wait(); err != nil {
		return fmt.Errorf("ffmpeg transcoding failed: %w", err)
	}

	return nil
}

// ExtractPosterFrame extracts a JPEG thumbnail at the 1-second mark if yt-dlp didn't supply one.
func (f *FFmpegProcessor) ExtractPosterFrame(ctx context.Context, inputPath, outputPath string) error {
	args := []string{
		"-y",
		"-ss", "00:00:01",
		"-i", inputPath,
		"-vframes", "1",
		"-q:v", "2",
		outputPath,
	}

	cmd := exec.CommandContext(ctx, f.ffmpegPath, args...)
	if output, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("failed to extract poster frame: %w, output: %s", err, string(output))
	}

	return nil
}
