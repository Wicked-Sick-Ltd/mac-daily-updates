<!-- PORTFOLIO_STATE:START company=Wicked Sick hash=795900a0 last_sync=2026-11-28T20:53Z -->
## Portfolio context (auto-generated — do not edit between the markers)

Repo company: **Wicked Sick**. Full inventory at `wicked-repo-inventory/PORTFOLIO_STATE.md` (canonical in Notion → Engineering Inventory).

**Secrets:** API credentials live in 1Password (Wicked Sick account), never in committed files. Map env vars to `op://vault/item/field` references in a committed `.env.op` (paths only, no secret values) and run via `op run --env-file=.env.op -- <cmd>` so secrets exist only for that process. Don't hardcode keys or commit real values.

Portfolio lists are omitted because this repo is public. See the inventory for related repos.
<!-- PORTFOLIO_STATE:END -->


# Repository Guidelines

## Project Structure

A shell script that automates daily maintenance on macOS — updating Homebrew, npm, Python CLI tools, Ruby gems and VS Code extensions, and reporting pending macOS and Mac App Store updates.

- Key files: `daily-update.sh`, `com.craigfletcher.daily-update.plist` (launchd), `tests/`, `.github/workflows/ci.yml`.

## Development and Validation

Run commands from the repository root unless the component documentation says otherwise. Configure local dependencies and test services before application tests.

- `bash -n daily-update.sh` — check shell syntax without running operational actions.
- `bash tests/run_step_test.sh` and `python3 tests/agent_instruction_network_disclosure_test.py` — offline tests.
- `./daily-update.sh --dry-run` — macOS only; CI also runs it on `macos-latest`.
- On Linux cloud agents, also run `shellcheck` on the shell scripts and parse `*.plist` with Python `plistlib`. See the README section "Cloud agent environment". Do not run `daily-update.sh`, Homebrew, or `softwareupdate` there. Do not change maintenance behaviour just to clear a shellcheck finding.
- CI (`.github/workflows/ci.yml`) runs all of these on every pull request.

## Coding and Testing

Match the indentation and naming of neighboring files; avoid unrelated reformatting. Use the checks documented in the README and component directories; do not claim an automated suite exists without verifying it. Keep changes focused and follow existing test filenames. Add regression coverage for behavior changes, using isolated fixtures instead of live customer data. For documentation-only edits, verify commands, local links, and `git diff --check`.

## Working Agreement

Read `CONTRIBUTING.md` and `SECURITY.md` before contributing. Read `CLAUDE.md` for additional project constraints. Honor directory-specific agent instructions. Preserve existing local changes and use a separate branch or worktree when other work is in progress. Keep credentials, private datasets, and generated artifacts out of commits. Deployment, publishing, and live service changes require authorization for that environment.

Use concise commit subjects consistent with recent history (for example, `docs: clarify setup`). Pull requests should explain the change, link relevant issues, and record validation results and any skipped checks. Include screenshots when user-visible behavior changes.

## Licensing

MIT licensed; see [LICENSE](LICENSE). Preserve third-party notices.
