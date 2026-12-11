#!/usr/bin/env bash
set -euo pipefail
test "$GITHUB_EVENT_NAME" = workflow_dispatch
test "$GITHUB_REF" = refs/heads/feat/osveny-hotpaths-holdsteg
test "$GITHUB_RUN_ATTEMPT" = 1
[[ "$HAJNAL_SOURCE_SHA" =~ ^[0-9a-f]{40}$ ]]
test "$HAJNAL_SOURCE_SHA" = "$GITHUB_SHA"
test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
[[ "$HAJNAL_HUMAN_VERSION_CODE" =~ ^[1-9][0-9]{0,9}$ ]]
test "$HAJNAL_HUMAN_VERSION_CODE" -gt 129
test "$HAJNAL_HUMAN_VERSION_CODE" -le 2100000000
