#!/usr/bin/env bash
# shellcheck disable=SC2034  # LOG_FILE and DRY_RUN are read by the sourced helpers
# run_step() records failed steps so the script can exit non-zero. No network, no root.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Load only the helpers, not the update sections.
helpers="${work}/helpers.sh"
sed -n '/^log() {/,/^FAILED_STEPS=()/p' "${root}/daily-update.sh" >"$helpers"
LOG_FILE="${work}/log"
DRY_RUN=false
# shellcheck source=/dev/null
source "$helpers"

run_step "passes" true >/dev/null
run_step "fails" false >/dev/null
run_step "fails too" sh -c 'exit 3' >/dev/null

if [[ "${#FAILED_STEPS[@]}" -ne 2 || "${FAILED_STEPS[0]}" != "fails" || "${FAILED_STEPS[1]}" != "fails too" ]]; then
  echo "FAIL: expected two failed steps, got: ${FAILED_STEPS[*]:-none}" >&2
  exit 1
fi

DRY_RUN=true
run_step "dry" false >/dev/null
if [[ "${#FAILED_STEPS[@]}" -ne 2 ]]; then
  echo "FAIL: a dry-run step was recorded as failed" >&2
  exit 1
fi

echo "run_step_test ok"
