#!/usr/bin/env bash
#
# Find out whether the default Bindplane version (spec.version) is out of date.
#
# Called by the Bump Bindplane workflow (.github/workflows/bump-bindplane.yml).
# Compares the default version in the CRD types with the newest release on GHCR.
# When a bump is needed, writes these step outputs:
#   old     – the current default version (e.g. "1.105.2").
#   new     – the newest released version (e.g. "1.105.3").
#   branch  – the branch to open the PR from.
# Writes no outputs when the default is up to date, or when a PR for the new
# version already exists in any state. Closing a PR therefore skips its version.
#
# Run from the repository root.
#
# Environment:
#   GH_TOKEN       – token for the GitHub CLI.
#   GITHUB_OUTPUT  – step output file, set by GitHub Actions.

set -euo pipefail

: "${GITHUB_OUTPUT:?GITHUB_OUTPUT is not set}"

TYPES_FILE="api/v1alpha1/bindplane_types.go"
REGISTRY="ghcr.io"
# bindplane-ee has tens of thousands of commit tags, so look up the version in
# bindplane-prometheus, which is published by the same release.
LOOKUP_REPO="observiq/bindplane-prometheus"

# current_version
# Prints the default version from the kubebuilder marker.
current_version() {
  sed -nE 's/.*kubebuilder:default="([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' "${TYPES_FILE}"
}

# latest_version
# Prints the highest X.Y.Z tag on GHCR. Backports of older versions are ignored
# because they sort lower.
latest_version() {
  local token
  token=$(curl -fsS "https://${REGISTRY}/token?scope=repository:${LOOKUP_REPO}:pull" | jq -r .token)
  curl -fsS -H "Authorization: Bearer ${token}" \
    "https://${REGISTRY}/v2/${LOOKUP_REPO}/tags/list?n=1000" |
    jq -r '.tags[]' | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1
}

OLD=$(current_version)
if [[ ! "${OLD}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "::error::Expected one default version in ${TYPES_FILE}, got '${OLD}'"
  exit 1
fi

NEW=$(latest_version)
if [ "$(printf '%s\n' "${OLD}" "${NEW}" | sort -V | tail -n 1)" = "${OLD}" ]; then
  echo "The default version ${OLD} is up to date (latest: ${NEW})."
  exit 0
fi

BRANCH="bot-test/bindplane-${NEW}"
PR_COUNT=$(gh pr list --head "${BRANCH}" --state all --json number --jq length)
if [ "${PR_COUNT}" -ne 0 ]; then
  echo "A PR for ${NEW} already exists."
  exit 0
fi

echo "Checking that the other ${NEW} images are published"
docker manifest inspect "${REGISTRY}/observiq/bindplane-ee:${NEW}" >/dev/null
docker manifest inspect "${REGISTRY}/observiq/bindplane-transform-agent:${NEW}-bindplane" >/dev/null

echo "Bump needed: ${OLD} -> ${NEW}"
printf '%s\n' "old=${OLD}" "new=${NEW}" "branch=${BRANCH}" >>"${GITHUB_OUTPUT}"
