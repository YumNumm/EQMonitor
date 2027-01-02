#!/usr/bin/env bash

set -euo pipefail

log_path="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/eqmonitor-android-bundle.XXXXXX")"
trap 'rm -f "$log_path"' EXIT

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

for attempt in 1 2 3; do
  echo "Building Android app bundle (attempt ${attempt}/3)"
  set +e
  (
    cd "${repo_root}/app"
    flutter build appbundle "$@"
  ) 2>&1 | tee "$log_path"
  build_status="${PIPESTATUS[0]}"
  set -e
  if [[ "$build_status" -eq 0 ]]; then
    exit 0
  fi

  echo "::group::flutter build appbundle failure (attempt ${attempt})"
  cat "$log_path"
  echo "::endgroup::"

  if [[ "$attempt" -eq 3 ]] ||
    ! grep -Fq \
      -e 'Gradle threw an error while downloading artifacts from the network' \
      -e 'Received status code 429 from server' \
      -e 'Too Many Requests' \
      -e 'Could not GET ' \
      -e 'Could not download ' \
      -e 'Connection reset' \
      -e 'Connection timed out' \
      -e 'Read timed out' "$log_path"; then
    exit "$build_status"
  fi

  delay_seconds=$((attempt * 30))
  echo "::warning::Gradle dependency download failed; retrying build in ${delay_seconds}s."
  sleep "$delay_seconds"
done