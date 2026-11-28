# Contributing to mac-daily-updates

## Getting started

Read [README.md](README.md) and [AGENTS.md](AGENTS.md) for project layout and setup. Use the dependency versions and lockfiles already in the repository. Configure local test services and keep credentials outside Git.

## Making changes

Start from the current `main` branch and use a focused topic branch. Preserve unrelated work. Follow existing naming and formatting conventions; update documentation when commands, configuration, or behavior change.

## Validation

- `bash -n daily-update.sh` — check shell syntax without running operational actions.
- `bash tests/run_step_test.sh` and `python3 tests/agent_instruction_network_disclosure_test.py` — offline tests.
- `./daily-update.sh --dry-run` on a Mac.
- Linux cloud agents also run `shellcheck` and Python `plistlib` checks. CI runs all of these on every pull request. See the README section "Cloud agent environment". Do not execute the maintenance script on Linux.

Run the relevant checks before submitting. For documentation-only changes, verify links and commands and run `git diff --check`. Record unavailable dependencies or skipped checks explicitly. Use isolated test data and mock external services where supported.

## Pull requests

Describe the problem and resulting behavior, link relevant issues, and list validation commands and results. Include screenshots for UI changes and explain configuration or migration impacts. Use concise commit subjects consistent with the repository history. Address review findings and required checks before merging; a documentation change does not authorize deployment.

## Security and licensing

Report vulnerabilities using [SECURITY.md](SECURITY.md), not public issues. MIT licensed; see [LICENSE](LICENSE). Preserve third-party notices.
