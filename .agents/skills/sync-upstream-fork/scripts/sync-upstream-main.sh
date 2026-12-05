#!/usr/bin/env bash
set -Eeuo pipefail

readonly UPSTREAM_URL="https://github.com/5etools-mirror-3/5etools-2014-src.git"

usage() {
	cat <<'EOF'
Usage: sync-upstream-main.sh [branch-name]

Fetches origin/main and upstream/main, creates a new sync branch from
origin/main, then merges upstream/main. Requires a clean working tree.
Does not push or create a pull request.

If no branch name is provided, uses sync/upstream-YYYYMMDD.
EOF
}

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

branch_name="${1:-sync/upstream-$(date +%Y%m%d)}"
if ! git check-ref-format --branch "$branch_name" >/dev/null 2>&1; then
	echo "Error: invalid branch name: $branch_name" >&2
	exit 2
fi
if git show-ref --verify --quiet "refs/heads/$branch_name"; then
	echo "Error: local branch already exists: $branch_name" >&2
	exit 2
fi

echo "Fetching origin/main and upstream/main..."
git fetch origin main:refs/remotes/origin/main
git fetch upstream main:refs/remotes/upstream/main

read -r fork_only upstream_only < <(git rev-list --left-right --count origin/main...upstream/main)
echo "Ahead/behind before merge: $fork_only fork-only, $upstream_only upstream-only commit(s)."

echo "Creating $branch_name from origin/main..."
git switch --create "$branch_name" origin/main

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
echo "Review conflicts and run project/Docker validation before pushing or opening a PR."
