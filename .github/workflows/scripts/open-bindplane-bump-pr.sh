#!/usr/bin/env bash
#
# Commit the Bindplane version bump, open a PR for it, and start CI.
#
# Called by the Bump Bindplane workflow (.github/workflows/bump-bindplane.yml)
# after update-bindplane-version.sh has changed the working tree.
#
# PRs opened with GITHUB_TOKEN do not start workflows, but GITHUB_TOKEN is
# allowed to dispatch them, so CI is dispatched on the branch explicitly.
#
# Environment:
#   GH_TOKEN  – token for the GitHub CLI. Needs write access to contents, pull
#               requests and actions.
#   NEW       – the version that the working tree was updated to.
#   BRANCH    – the branch to push and open the PR from.

set -euo pipefail

: "${NEW:?NEW is not set}"
: "${BRANCH:?BRANCH is not set}"

TITLE="[TEST, do not merge] feat: bump default Bindplane version to ${NEW}"

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git switch -c "${BRANCH}"
git commit -am "${TITLE}"
# Force, so that a branch left by an earlier run that failed before opening its
# PR does not block this one.
git push --force origin "${BRANCH}"

gh pr create --base test/bump-bindplane-workflow --head "${BRANCH}" \
  --title "${TITLE}" \
  --body "Sync default version using daily cron."

gh workflow run ci.yml --ref "${BRANCH}"
gh workflow run e2e-bindplane.yml --ref "${BRANCH}"
