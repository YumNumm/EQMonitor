#!/usr/bin/env bash
set -euo pipefail

secrets="$(fnox export --if-missing error --format json)"

jq -r '.secrets[] | split("\n")[] | select(length > 0) | "::add-mask::\(.)"' <<<"$secrets"
jq -r '.secrets | to_entries[] | "\(.key)<<FNOX_EOF_\(.key)\n\(.value)\nFNOX_EOF_\(.key)"' <<<"$secrets" >>"$GITHUB_ENV"
