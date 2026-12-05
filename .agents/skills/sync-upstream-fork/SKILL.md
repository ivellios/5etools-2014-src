---
name: Sync Upstream Fork
description: Safely merge upstream 5etools-2014-src/main into this fork while preserving fork-specific behavior, especially ARM64 Docker support.
---

# Sync the 5etools 2014 Fork

Use this skill when asked to update this fork from the original
`5etools-mirror-3/5etools-2014-src` repository.

## Preparation

1. Read the repository `AGENTS.md` and inspect `git status`, branches, and
   remotes. Never overwrite or clean user changes to make the sync script run.
2. Confirm `origin` is the user's fork and `upstream` is
   `https://github.com/5etools-mirror-3/5etools-2014-src.git`.
3. If the user has asked to sync, use the guarded script:

   ```sh
   .opencode/skills/sync-upstream-fork/scripts/sync-upstream-main.sh
   ```

   It requires a clean working tree, fetches both `main` branches, creates a
   dated branch from `origin/main`, and merges `upstream/main`. It does not push
   or create a pull request.
4. If the script stops because the working tree is dirty, stop and explain
   what it found. Do not stash, delete, or move those changes without asking.

## Conflict and compatibility review

- Never resolve conflicts by blindly choosing ours or theirs. Review the
  relevant fork and upstream changes, and preserve the fork's intended
  behavior.
- For Docker conflicts, read `AGENTS.md`, `Dockerfile`,
  `.github/workflows/main.yml`, and `.github/workflows/docker-latest.yml`
  together. Preserve the amd64-only asset build stage, Alpine final stage,
  ARM64 build, and multi-platform manifest. Keep image names and build args
  consistent across the Dockerfile and both workflows.
- Generated CSS is derived from SCSS. Resolve SCSS first; when dependencies
  are available, run `npm run build:css` instead of selecting a generated CSS
  side blindly.
- If a conflict needs a product or deployment decision, stop and ask the user.
  Do not silently drop fork-only commits or behavior.

## Validation and delivery

1. Resolve all conflicts and confirm there are no unmerged paths.
2. Run `git diff --check`, then relevant project tests. If available, validate
   both Docker target architectures and the multi-platform manifest.
3. Report any checks that could not be run. Do not claim ARM64 compatibility
   was verified without a successful ARM64 build.
4. Summarize the upstream/fork commit counts, conflict resolutions, and
   validation results. Push the branch or open a PR only when the user asks.
