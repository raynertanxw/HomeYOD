package database

import "time"

type Media struct {
	ID             string    `json:"id"`
	SourcePlatform string    `json:"source_platform"`
	SourceID       string    `json:"source_id"`
	SourceURL      string    `json:"source_url"`
	Title          string    `json:"title"`
	Description    string    `json:"description"`
	Uploader       string    `json:"uploader"`
	Duration       int64     `json:"duration"`
	UploadDate     string    `json:"upload_date"`
	MediaPath      string    `json:"media_path"`
	ThumbnailPath  string    `json:"thumbnail_path"`
	Container      string    `json:"container"`
	FileSize       int64     `json:"file_size"`
	Status         string    `json:"status"`
	CreatedAt      time.Time `json:"created_at"`
	UpdatedAt      time.Time `json:"updated_at"`
}

type Subtitle struct {
	ID        string    `json:"id"`
	MediaID   string    `json:"media_id"`
	Language  string    `json:"language"`
	Kind      string    `json:"kind"`
	Format    string    `json:"format"`
	Path      string    `json:"path"`
	CreatedAt time.Time `json:"created_at"`
}
