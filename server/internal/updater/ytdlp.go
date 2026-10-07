package updater

import (
	"context"
	"errors"
	"log"
	"log/slog"
	"os/exec"
	"time"
)

type UpdateLocker interface {
	LockForUpdate()
	UnlockForUpdate()
}

// UpdateYtDlp runs `yt-dlp -U` to update the binary in-place.
func UpdateYtDlp(ytdlpPath string, locker UpdateLocker) error {
	if locker == nil {
		return errors.New("UpdateLocker is nil")
	}

	slog.Info("[Updater] Checking and if needed, waiting for active downloads to finish before updating yt-dlp...")
	locker.LockForUpdate()
	defer locker.UnlockForUpdate()

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()

	cmd := exec.CommandContext(ctx, ytdlpPath, "-U")
	output, err := cmd.CombinedOutput()
	if err != nil {
		log.Printf("[Updater] yt-dlp update failed: %v | Output: %s", err, string(output))
		return err
	}

	log.Printf("[Updater] yt-dlp update check: %s", string(output))
	return nil
}

// StartAutoUpdate starts a daily ticker to run `yt-dlp -U`.
func StartAutoUpdate(ytdlpPath string, interval time.Duration, locker UpdateLocker) {
	ticker := time.NewTicker(interval)
	go func() {
		// Run once on startup
		log.Println("[Updater] Running initial yt-dlp update check...")
		_ = UpdateYtDlp(ytdlpPath, locker)

		for range ticker.C {
			log.Println("[Updater] Running scheduled yt-dlp update check...")
			_ = UpdateYtDlp(ytdlpPath, locker)
		}
	}()
}
