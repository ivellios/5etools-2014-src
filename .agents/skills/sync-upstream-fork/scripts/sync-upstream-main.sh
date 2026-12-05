#!/usr/bin/env bash
set -Eeuo pipefail

readonly UPSTREAM_URL="https://github.com/5etools-mirror-3/5etools-2014-src.git"

usage() {
	cat <<'EOF'
Usage: sync-upstream-main.sh [branch-name]
       sync-upstream-main.sh --publish [branch-name]

Default mode fetches origin/main and upstream/main, creates a branch from
origin/main, then merges upstream/main. After validation, --publish pushes the
branch and creates or updates a pull request against origin/main.

If no branch name is provided in default mode, updates the existing open sync
PR if there is exactly one; otherwise creates sync/upstream-YYYYMMDD-HHMMSS.
In --publish mode, the current branch is used if no name is provided.
EOF
}

mode="sync"
if [[ "${1:-}" == "--publish" ]]; then
	mode="publish"
	shift
fi

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
	usage
	exit 0
fi

if [[ "$#" -gt 1 ]]; then
	usage >&2
	exit 2
fi

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || {
	echo "Error: run this script from inside the fork's Git repository." >&2
	exit 2
}
cd "$repo_root"

if [[ -n "$(git status --porcelain --untracked-files=all)" ]]; then
	echo "Error: working tree is not clean. No files were changed." >&2
	git status --short >&2
	echo "Preserve or commit these changes before retrying; this script will not stash or delete them." >&2
	exit 2
fi

if ! git remote get-url origin >/dev/null 2>&1; then
	echo "Error: expected the fork remote to be named 'origin'." >&2
	exit 2
fi

origin_url=$(git remote get-url origin)
case "${origin_url%.git}" in
	https://github.com/5etools-mirror-3/5etools-2014-src|git@github.com:5etools-mirror-3/5etools-2014-src)
		echo "Error: origin points to upstream, not the user's fork: $origin_url" >&2
		exit 2
		;;
esac

if git remote get-url upstream >/dev/null 2>&1; then
	upstream_url=$(git remote get-url upstream)
	case "${upstream_url%.git}" in
		https://github.com/5etools-mirror-3/5etools-2014-src|git@github.com:5etools-mirror-3/5etools-2014-src)
			;;
		*)
			echo "Error: upstream remote points to an unexpected repository: $upstream_url" >&2
			echo "Expected $UPSTREAM_URL" >&2
			exit 2
			;;
	esac
else
	echo "Adding upstream remote: $UPSTREAM_URL"
	git remote add upstream "$UPSTREAM_URL"
fi

case "$origin_url" in
	https://github.com/*) origin_repo="${origin_url#https://github.com/}" ;;
	ssh://git@github.com/*) origin_repo="${origin_url#ssh://git@github.com/}" ;;
	git@github.com:*) origin_repo="${origin_url#git@github.com:}" ;;
	*)
		echo "Error: cannot determine the GitHub repository from origin: $origin_url" >&2
		exit 2
		;;
esac
origin_repo="${origin_repo%.git}"
if [[ ! "$origin_repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
	echo "Error: unexpected GitHub origin repository path: $origin_repo" >&2
	exit 2
fi

if [[ "$mode" == "publish" ]]; then
	current_branch=$(git branch --show-current)
	branch_name="${1:-$current_branch}"
	if [[ -z "$branch_name" || "$branch_name" != "$current_branch" ]]; then
		echo "Error: publish must run on the target branch (currently: ${current_branch:-detached HEAD})." >&2
		exit 2
	fi

	if ! command -v gh >/dev/null 2>&1 || ! gh auth status --hostname github.com >/dev/null 2>&1; then
		echo "Error: GitHub CLI (gh) must be installed and authenticated to publish." >&2
		exit 2
	fi

	echo "Refreshing origin/main..."
	git fetch origin main:refs/remotes/origin/main
	ahead_count=$(git rev-list --count "origin/main..$branch_name")
	if [[ "$ahead_count" -eq 0 ]]; then
		echo "Error: $branch_name has no commits to propose against origin/main." >&2
		exit 2
	fi

	git diff --check origin/main...HEAD
	echo "Pushing $branch_name to origin..."
	git push --set-upstream origin "$branch_name"

	if pull_request_url=$(gh pr view "$branch_name" --repo "$origin_repo" --json url --jq .url 2>/dev/null); then
		echo "Pull request already exists: $pull_request_url"
		exit 0
	fi

	echo "Creating pull request in $origin_repo..."
	gh pr create \
		--repo "$origin_repo" \
		--base main \
		--head "$branch_name" \
		--title "Merge upstream main into fork" \
		--body "## Summary
- Merge upstream/main into this fork.
- Preserve fork-specific functionality, including ARM64 Docker support.

## Validation
- git diff --check passes.
- Review CI results for project and Docker validation."
	exit 0
fi

if ! command -v gh >/dev/null 2>&1 || ! gh auth status --hostname github.com >/dev/null 2>&1; then
	echo "Error: GitHub CLI (gh) must be installed and authenticated to find or create the sync PR." >&2
	exit 2
fi

echo "Fetching origin/main and upstream/main..."
git fetch origin main:refs/remotes/origin/main
git fetch upstream main:refs/remotes/upstream/main

read -r fork_only upstream_only < <(git rev-list --left-right --count origin/main...upstream/main)
echo "Ahead/behind before merge: $fork_only fork-only, $upstream_only upstream-only commit(s)."
if [[ "$upstream_only" -eq 0 ]]; then
	echo "Fork is already up to date with upstream/main; no branch or PR created."
	exit 0
fi

origin_owner="${origin_repo%%/*}"
open_sync_prs_raw=$(gh pr list \
	--repo "$origin_repo" \
	--state open \
	--base main \
	--json headRefName,headRepositoryOwner,url \
	--jq ".[] | select((.headRefName | startswith(\"sync/upstream-\")) or (.headRefName | startswith(\"sync-upstream-\"))) | select(.headRepositoryOwner.login == \"$origin_owner\") | [.headRefName, .url] | @tsv")
open_sync_prs=()
while IFS= read -r open_sync_pr; do
	if [[ -n "$open_sync_pr" ]]; then
		open_sync_prs+=("$open_sync_pr")
	fi
done <<< "$open_sync_prs_raw"

if [[ "${#open_sync_prs[@]}" -gt 1 ]]; then
	echo "Error: found multiple open upstream sync PRs. No branch was changed." >&2
	printf '  %s\n' "${open_sync_prs[@]}" >&2
	echo "Review or close the duplicates manually, then retry." >&2
	exit 2
fi

if [[ "${#open_sync_prs[@]}" -eq 1 ]]; then
	IFS=$'\t' read -r existing_branch existing_pr_url <<< "${open_sync_prs[0]}"
	if [[ -n "${1:-}" && "$1" != "$existing_branch" ]]; then
		echo "Error: open sync PR already exists on $existing_branch: $existing_pr_url" >&2
		echo "Omit the branch name to update that PR, or close it before starting a separate sync." >&2
		exit 2
	fi
	branch_name="$existing_branch"
	echo "Updating existing sync PR branch $branch_name: $existing_pr_url"
	git fetch origin "$branch_name:refs/remotes/origin/$branch_name"
	if git show-ref --verify --quiet "refs/heads/$branch_name"; then
		local_sha=$(git rev-parse "$branch_name")
		remote_sha=$(git rev-parse "refs/remotes/origin/$branch_name")
		if [[ "$local_sha" != "$remote_sha" ]]; then
			if git merge-base --is-ancestor "$local_sha" "$remote_sha"; then
				git switch "$branch_name"
				git merge --ff-only "refs/remotes/origin/$branch_name"
			else
				echo "Error: local branch $branch_name differs from its PR branch on origin." >&2
				echo "No local commits were changed; inspect the branch before retrying." >&2
				exit 2
			fi
		else
			git switch "$branch_name"
		fi
	else
		git switch --create "$branch_name" --track "refs/remotes/origin/$branch_name"
	fi
else
	branch_name="${1:-sync/upstream-$(date +%Y%m%d-%H%M%S)}"
	if ! git check-ref-format --branch "$branch_name" >/dev/null 2>&1; then
		echo "Error: invalid branch name: $branch_name" >&2
		exit 2
	fi
	if git show-ref --verify --quiet "refs/heads/$branch_name"; then
		echo "Error: local branch already exists: $branch_name" >&2
		exit 2
	fi
	echo "Creating $branch_name from origin/main..."
	git switch --create "$branch_name" origin/main
fi

echo "Merging upstream/main..."
if ! git merge --no-edit upstream/main; then
	echo
	echo "Merge stopped with conflicts. The branch and merge state are preserved."
	echo "Review each conflict, preserving fork behavior; do not blindly choose a side."
	git status --short
	exit 1
fi

git diff --check origin/main...HEAD
echo
echo "Sync merge completed on $branch_name."
echo "Run relevant project/Docker validation, then push and open a PR with:"
echo "  $0 --publish $branch_name"
