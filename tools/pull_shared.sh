#!/usr/bin/env bash
# Brings what others pushed to the shared repository into this clone, as one
# commit (the two histories are separate, see publish.sh). Commit first.
#   bash tools/pull_shared.sh
set -euo pipefail
cd "$(dirname "$0")/.."
git fetch -q https://github.com/No-uhhh23/The-Wall main
NEW=$(git rev-parse FETCH_HEAD); LAST=$(git rev-parse refs/published)
[ "$NEW" = "$LAST" ] && { echo "Nothing new."; exit 0; }
git merge-base --is-ancestor "$LAST" "$NEW" || { echo "Published history was rewritten: look first."; exit 1; }
git log --format='  %h %s' "$LAST..$NEW"
git diff --binary "$LAST" "$NEW" -- . ':!.gitignore' ':!COORDINATION.md' | git apply --3way --index --whitespace=nowarn
git commit -qm "From the shared repository: $(git log --format=%s "$LAST..$NEW" | paste -sd ';' | cut -c1-160)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
git update-ref refs/published "$NEW"
