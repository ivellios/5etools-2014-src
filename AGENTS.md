# Repository Guidance

## Fork and upstream

- This repository is the 2014 fork of `5etools-mirror-3/5etools-2014-src`.
- When syncing upstream, preserve fork-specific commits and behavior. Prefer
  merging `upstream/main` into a separate sync branch rather than rewriting the
  fork's history.
- Resolve conflicts by comparing both implementations; do not blindly take
  either side for files that contain fork-specific behavior.

## Docker and ARM64 compatibility

- The fork publishes multi-platform site images. Keep both `linux/amd64` and
  `linux/arm64` builds and the manifest creation in
  `.github/workflows/main.yml` and `.github/workflows/docker-latest.yml`.
- The image referenced by this fork's workflows is
  `ghcr.io/5etools-mirror-3/5etools-2014-img`. Do not replace it with the
  upstream repository's generic `5etools-img` without verifying that the
  fork's corresponding image exists and is intended for this project.
- In `Dockerfile`, the asset image is an amd64-only build stage. Keep
  `ASSET_PLATFORM=linux/amd64` so Buildx can copy its assets while producing
  the final image for ARM64. The final stage remains Alpine-based and installs
  its own runtime dependencies; do not make the final image inherit the
  amd64-only asset image.
- Keep the Dockerfile's `IMAGE_ID_IMG` and `IMAGE_VERSION` defaults aligned
  with the workflow that builds it. `.github/workflows/main.yml` passes these
  build arguments explicitly; `.github/workflows/docker-latest.yml` currently
  relies on the Dockerfile defaults.
- The latest-image workflow copies image assets into the amd64 build context
  for incremental updates and removes that copied `img` directory before the
  ARM64 build. Preserve this separation to avoid duplicating a large asset
  directory in the ARM64 build context.
- When upstream changes Dockerfiles, base images, image naming, or build
  workflows, inspect all of the above together. Validate both target
  architectures and the published manifest when Docker/Buildx is available.

## Generated files and validation

- For generated CSS conflicts, resolve the source SCSS first and regenerate
  with `npm run build:css` when dependencies are available; avoid choosing a
  generated file side if it would drop fork-specific styles.
- Before finishing an upstream sync, run the relevant tests and
  `git diff --check`. If dependencies or Docker/Buildx are unavailable, state
  which validations could not be run.
