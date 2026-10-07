package media

import (
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
)

type MediaStore interface {
	CreateTempJobDir(jobID string) (string, error)
	CleanupTempJobDir(jobID string) error
	CreateLibraryDir(mediaID string) (string, error)
	FinalizeMedia(mediaID string, tempJobDir string) (finalDirPath string, err error)
	DeleteMedia(mediaID string) error
	ResolveMediaPath(relativePath string) (string, error)
	MoveFile(srcPath, destPath string) error
}

type LocalMediaStore struct {
	libraryDir string
	tempDir    string
}

func NewLocalMediaStore(libraryDir, tempDir string) (*LocalMediaStore, error) {
	if err := os.MkdirAll(libraryDir, 0755); err != nil {
		return nil, fmt.Errorf("failed to create library dir: %w", err)
	}
	if err := os.MkdirAll(tempDir, 0755); err != nil {
		return nil, fmt.Errorf("failed to create temp dir: %w", err)
	}

	return &LocalMediaStore{
		libraryDir: libraryDir,
		tempDir:    tempDir,
	}, nil
}

func (s *LocalMediaStore) CreateTempJobDir(jobID string) (string, error) {
	jobDir := filepath.Join(s.tempDir, "jobs", jobID)
	if err := os.MkdirAll(jobDir, 0755); err != nil {
		return "", fmt.Errorf("failed to create job temp dir: %w", err)
	}
	return jobDir, nil
}

func (s *LocalMediaStore) CleanupTempJobDir(jobID string) error {
	jobDir := filepath.Join(s.tempDir, "jobs", jobID)
	return os.RemoveAll(jobDir)
}

func (s *LocalMediaStore) CreateLibraryDir(mediaID string) (string, error) {
	targetDir := filepath.Join(s.libraryDir, mediaID)
	if err := os.MkdirAll(targetDir, 0755); err != nil {
		return "", fmt.Errorf("failed to create library dir for media %s: %w", mediaID, err)
	}
	return targetDir, nil
}

func (s *LocalMediaStore) FinalizeMedia(mediaID string, tempJobDir string) (string, error) {
	targetDir := filepath.Join(s.libraryDir, mediaID)

	if err := os.MkdirAll(filepath.Dir(targetDir), 0755); err != nil {
		return "", fmt.Errorf("failed to prepare library destination: %w", err)
	}

	// Try atomic rename first
	if err := os.Rename(tempJobDir, targetDir); err == nil {
		return targetDir, nil
	}

	// Fallback to manual directory copy if cross-device move occurs
	if err := copyDir(tempJobDir, targetDir); err != nil {
		return "", fmt.Errorf("failed to copy media assets: %w", err)
	}
	_ = os.RemoveAll(tempJobDir)

	return targetDir, nil
}

func (s *LocalMediaStore) DeleteMedia(mediaID string) error {
	targetDir := filepath.Join(s.libraryDir, mediaID)
	return os.RemoveAll(targetDir)
}

func (s *LocalMediaStore) ResolveMediaPath(relativePath string) (string, error) {
	cleaned := filepath.Clean(relativePath)
	fullPath := filepath.Join(s.libraryDir, cleaned)

	// Path traversal guard
	if !strings.HasPrefix(fullPath, filepath.Clean(s.libraryDir)) {
		return "", fmt.Errorf("unauthorized media path resolution attempt")
	}

	if _, err := os.Stat(fullPath); os.IsNotExist(err) {
		return "", fmt.Errorf("media file does not exist")
	}

	return fullPath, nil
}

func (s *LocalMediaStore) MoveFile(src, dst string) error {
	if err := os.MkdirAll(filepath.Dir(dst), 0755); err != nil {
		return err
	}
	if err := os.Rename(src, dst); err == nil {
		return nil
	}

	// Fallback copy across mounts
	in, err := os.Open(src)
	if err != nil {
		return err
	}
	defer in.Close()

	out, err := os.Create(dst)
	if err != nil {
		return err
	}
	defer out.Close()

	if _, err = io.Copy(out, in); err != nil {
		return err
	}
	_ = in.Close()
	return os.Remove(src)
}

func copyDir(src, dst string) error {
	return filepath.Walk(src, func(path string, info os.FileInfo, err error) error {
		if err != nil {
			return err
		}

		relPath, err := filepath.Rel(src, path)
		if err != nil {
			return err
		}
		targetPath := filepath.Join(dst, relPath)

		if info.IsDir() {
			return os.MkdirAll(targetPath, info.Mode())
		}

		in, err := os.Open(path)
		if err != nil {
			return err
		}
		defer in.Close()

		out, err := os.OpenFile(targetPath, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, info.Mode())
		if err != nil {
			return err
		}
		defer out.Close()

		_, err = io.Copy(out, in)
		return err
	})
}
