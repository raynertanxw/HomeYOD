FROM golang:1.25-alpine AS builder

WORKDIR /app

RUN apk add --no-cache git

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-w -s" -o media-server ./cmd/server

# Fetch statically compiled ffmpeg to bypass Alpine/Deno C-library conflicts
FROM mwader/static-ffmpeg:latest AS ffmpeg-bin

# Use the official Deno Alpine image as the base. yt-dlp requires deno >= 2.3.0
FROM denoland/deno:alpine-2.3.0

WORKDIR /app

# Install runtime dependencies (NOTE: ffmpeg is removed from apk to prevent conflicts)
RUN apk add --no-cache \
    python3 \
    py3-pip \
    ca-certificates \
    curl

COPY --from=ffmpeg-bin /ffmpeg /usr/local/bin/ffmpeg
COPY --from=ffmpeg-bin /ffprobe /usr/local/bin/ffprobe

RUN curl -L https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp -o /usr/local/bin/yt-dlp \
    && chmod a+rxw /usr/local/bin/yt-dlp

# Install impersonation support, see https://github.com/yt-dlp/yt-dlp#impersonation
RUN pip install --break-system-packages "yt-dlp[default,curl-cffi]"

COPY --from=builder /app/media-server .

ARG MEDIA_SERVER_PORT=10800
EXPOSE ${MEDIA_SERVER_PORT}

CMD ["./media-server"]