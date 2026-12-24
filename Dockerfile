# syntax=docker/dockerfile:1

# Build: static binary, no cgo.
FROM golang:1.27.5-bookworm@sha256:d4287285014a0f2664e06158c254c19ac707abbdc2120e66cf6a5b6b6d29ed8f AS build
WORKDIR /src
COPY go.mod ./
COPY cmd ./cmd
COPY internal ./internal
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/ingest ./cmd/ingest

# Runtime: Debian slim rather than distroless, because PDF text extraction
# needs poppler's pdftotext. Runs as an unprivileged user.
FROM debian:bookworm-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c
RUN apt-get update \
 && apt-get install -y --no-install-recommends poppler-utils ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 10001 --create-home --home-dir /app ingest
COPY --from=build /out/ingest /usr/local/bin/ingest
USER 10001
WORKDIR /app
EXPOSE 8080
# The image has no curl; the binary probes its own /healthz. Only meaningful
# for the default serve command.
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 CMD ["ingest", "healthcheck", "-addr", "127.0.0.1:8080"]
ENTRYPOINT ["ingest"]
CMD ["serve", "-addr", "0.0.0.0:8080", "-store", "/app/var"]
