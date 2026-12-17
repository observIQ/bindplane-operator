#!/usr/bin/env bash
#
# Replace the default Bindplane version and regenerate the files derived from it.
#
# Called by the Bump Bindplane workflow (.github/workflows/bump-bindplane.yml).
# Run from the repository root. Requires Go.
#
# Environment:
#   OLD  – the version to replace (e.g. "1.105.2").
#   NEW  – the version to set (e.g. "1.105.3").

set -euo pipefail

: "${OLD:?OLD is not set}"
: "${NEW:?NEW is not set}"
export OLD NEW

# The single quotes are intentional: perl reads the values from its environment.
# shellcheck disable=SC2016
perl -pi -e 's/\Q$ENV{OLD}\E/$ENV{NEW}/g' \
  api/v1alpha1/bindplane_types.go \
  docs/configuration/configuration.md

make manifests generate generate-api-docs
