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
   .agents/skills/sync-upstream-fork/scripts/sync-upstream-main.sh
   ```

   It requires a clean working tree, fetches both `main` branches, creates a
   dated branch from `origin/main` and merges `upstream/main` when there is no
   existing sync PR. If exactly one open sync PR exists, it updates that PR's
   branch instead of creating a duplicate.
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
- If conflicts are resolved, finish the merge commit and continue with
  validation and publication; do not restart the merge script.
- If more than one open sync PR exists, the script stops without changing
  branches. Inspect the reported PRs and resolve duplicates before retrying;
  never close a PR automatically because it may contain review context.

## Validation and delivery

1. Resolve all conflicts and confirm there are no unmerged paths.
2. Run `git diff --check`, then relevant project tests. If available, validate
   both Docker target architectures and the multi-platform manifest.
3. Report any checks that could not be run. Do not claim ARM64 compatibility
   was verified without a successful ARM64 build.
4. Summarize the upstream/fork commit counts, conflict resolutions, and
   validation results.
5. After checks finish, publish automatically with:

   ```sh
   .agents/skills/sync-upstream-fork/scripts/sync-upstream-main.sh --publish <branch-name>
   ```

   This pushes the branch to `origin` and creates a PR targeting `origin/main`
   using `gh`. If a PR already exists, it updates the branch and reports the
   existing PR. If `gh` is unavailable or unauthenticated, stop and explain
   what the user needs to configure; do not silently skip publication.
