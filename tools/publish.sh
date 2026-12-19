#!/usr/bin/env bash
# Copies the committed game to the shared repository as one new commit on top
# of what is there. The add-on in addons/ziva_agent and this clone's own
# history stay here; files that exist only there (COORDINATION.md) are kept.
#   bash tools/publish.sh "what changed"
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=https://github.com/No-uhhh23/The-Wall
git fetch -q "$REPO" main
BASE=$(git rev-parse FETCH_HEAD)
# Somebody else may have pushed: stop instead of writing over their work.
LAST=$(git rev-parse -q --verify refs/published || true)
if [ -n "$LAST" ] && [ "$LAST" != "$BASE" ]; then
	echo "The repository has commits this clone has not seen ($BASE). Merge them first."; exit 1
fi
export GIT_INDEX_FILE; GIT_INDEX_FILE="$(git rev-parse --git-dir)/publish.index"
rm -f "$GIT_INDEX_FILE"
git read-tree HEAD
git rm -rq --cached addons/ziva_agent 2>/dev/null || true
for f in .gitignore COORDINATION.md; do
	git update-index --add --cacheinfo "100644,$(git rev-parse "$BASE:$f"),$f"
done
TREE=$(git write-tree)
rm -f "$GIT_INDEX_FILE"
[ "$TREE" = "$(git rev-parse "$BASE^{tree}")" ] && { echo "Nothing new."; exit 0; }
export GIT_AUTHOR_NAME=No-uhhh23 GIT_AUTHOR_EMAIL=236493526+No-uhhh23@users.noreply.github.com
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
NEW=$(printf '%s\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>\n' "${1:-$(git log -1 --format=%s)}" | git commit-tree "$TREE" -p "$BASE")
[ "${DRY:-}" ] && { echo "$NEW"; exit 0; }
git push "$REPO" "$NEW:refs/heads/main"
git update-ref refs/published "$NEW"
