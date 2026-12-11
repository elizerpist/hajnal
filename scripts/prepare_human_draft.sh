#!/usr/bin/env bash
set -euo pipefail
tag="hajnal-s0-${GITHUB_SHA:0:12}"
if ! gh release view "$tag" --json tagName >/dev/null 2>&1; then
  gh release create "$tag" --target "$GITHUB_SHA" --draft --title "Hajnal S0 ${GITHUB_SHA:0:12}" --notes "Candidate for commit $GITHUB_SHA. Run: $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
fi
test "$(gh release view "$tag" --json isDraft --jq '.isDraft')" = true
target="$(gh release view "$tag" --json targetCommitish --jq '.targetCommitish')"
tag_sha="$(git ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}" | awk '/\^\{\}$/{peeled=$1} !/\^\{\}$/{tag=$1} END {print peeled ? peeled : tag}')"
if [ -n "$tag_sha" ]; then test "$tag_sha" = "$GITHUB_SHA"; else test "$target" = "$GITHUB_SHA"; fi
