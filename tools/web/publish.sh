#!/bin/bash
# bash tools/web/publish.sh   puts build/web on the gh-pages branch (one commit, history is replaced so the repo stays small)
set -e; cd "$(dirname "$0")/../.."; [ -f build/web/index.html ] || { echo "build it first: tools/webbuild.py"; exit 1; }
if grep -q -- '--dev' build/web/index.html; then echo "this is a test build"; exit 1; fi
export GIT_INDEX_FILE="$(pwd)/.git/pages-index"; rm -f "$GIT_INDEX_FILE"; touch build/web/.nojekyll
git --work-tree=build/web add -A -f .; t=$(git write-tree); rm -f "$GIT_INDEX_FILE"
c=$(git commit-tree "$t" -m "${1:-Publish browser build}"); git push -f origin "$c:refs/heads/gh-pages"
