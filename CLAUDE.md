<!-- PORTFOLIO_STATE:START company=Wicked Sick hash=795900a0 last_sync=2026-11-28T20:53Z -->
## Portfolio context (auto-generated — do not edit between the markers)

Repo company: **Wicked Sick**. Full inventory at `wicked-repo-inventory/PORTFOLIO_STATE.md` (canonical in Notion → Engineering Inventory).

**Secrets:** API credentials live in 1Password (Wicked Sick account), never in committed files. Map env vars to `op://vault/item/field` references in a committed `.env.op` (paths only, no secret values) and run via `op run --env-file=.env.op -- <cmd>` so secrets exist only for that process. Don't hardcode keys or commit real values.

Portfolio lists are omitted because this repo is public. See the inventory for related repos.
<!-- PORTFOLIO_STATE:END -->


# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A single-file bash script (`daily-update.sh`) that automates daily macOS maintenance — updating Homebrew, npm, Python CLI tools, Ruby gems, VS Code extensions, and reporting macOS and Mac App Store updates. Designed to run unattended via launchd on several Macs with different toolchains. There is no build step.

## Running

```bash
./daily-update.sh            # Run all updates
./daily-update.sh --dry-run  # Preview without making changes
```

## Validation

CI (`.github/workflows/ci.yml`) runs these on every PR; run them locally too:

```bash
bash -n daily-update.sh
shellcheck -x daily-update.sh .cursor/install.sh .cursor/install_test.sh tests/run_step_test.sh
bash tests/run_step_test.sh                                   # run_step failure tracking
bash .cursor/install_test.sh                                  # cloud-agent installer
python3 tests/agent_instruction_network_disclosure_test.py    # no network details in tracked files
./daily-update.sh --dry-run                                   # macOS only; CI runs it on macos-latest
```

Linux cloud agents run everything except the dry run. They never execute the script for real.

## Architecture

**`daily-update.sh`** uses `set -euo pipefail` and runs 9 update sections sequentially:
1. macOS Software Updates (report only, no auto-install)
2. Mac App Store via `mas` (report only: mas 2+ needs root to upgrade)
3. Homebrew formulae
4. Homebrew casks
5. Homebrew cleanup + `brew doctor`
6. npm global packages (plus the MCP filesystem server, only where already installed)
7. Python: `pipx upgrade-all` when pipx exists; pip/setuptools/wheel only in a pyenv Python
8. Ruby gems (update gems, cleanup old versions; no `gem update --system`)
9. VS Code extensions (`code --update-extensions`; VS Code updates itself)

**Key design patterns:**
- **Fail-soft execution** — `run_step "description" cmd args...` runs the command directly (no `eval`); failures log `✗`, are recorded in `FAILED_STEPS`, and the run continues.
- **Failure exit** — if any step failed, the script posts a macOS notification and exits 1 after the summary.
- **No sudo** — the script runs entirely as the current user.
- **Platform detection** — auto-detects Apple Silicon (`/opt/homebrew`) vs Intel (`/usr/local`) Homebrew paths.
- **Graceful degradation** — missing tools (npm, pipx, pyenv, gem, VS Code, mas) are skipped with a log message.
- **Dry-run mode** — `--dry-run` makes `run_step()` log commands without executing them.
- **Lock file** — `/tmp/daily-update.lock` prevents concurrent runs; a stale lock from a crashed run is removed.
- **Logging** — all output goes to `~/.local/log/daily-update-YYYY-MM-DD.log` via `log()` (tee to stdout + file); logs older than 30 days are deleted. `add_summary()` collects results printed at the end.

**`com.craigfletcher.daily-update.plist`** is a macOS LaunchAgent that runs the script daily at 6 AM from `$HOME/Developer/GitHub/Wicked-Sick-Ltd/mac-daily-updates/daily-update.sh` (the non-iCloud working copy; launchd jobs can be blocked from `~/Documents`).

## Environment Setup

The script configures its own PATH before running any updates (the block after `timeout_cmd()`). This is critical for unattended execution where the user's shell profile isn't loaded:

- **Homebrew** — sources `brew shellenv` from the detected prefix (sets `HOMEBREW_PREFIX`)
- **pyenv** — prepends `~/.pyenv/shims` when `~/.pyenv` exists
- **npm** — prepends `~/.npm-global/bin` when it exists; otherwise Homebrew's npm is used
- **Ruby** — prefers Homebrew Ruby; sets `GEM_HOME` to the user gem dir only when Ruby's own gem dir is not writable (Apple's `/usr/bin/ruby`)
- **VS Code** — adds the app bundle's `bin` directory when `code` is not on PATH

When adding a new update section that depends on a tool installed in a non-standard location, add the PATH setup in this block.

## Shell Conventions

- Use `log()` for all user-facing output (not raw `echo`)
- Use `section()` for new update categories
- Use `run_step "description" cmd args...` to wrap commands with error handling and dry-run support
- Use `add_summary()` to register results for the end-of-run summary
- Check tool availability with `command -v` before use
- Keep it working with macOS `/bin/bash` 3.2 (no `${arr[@]}` on a possibly empty array under `set -u`)

## Gotchas

- `tests/run_step_test.sh` sources the lines from `log() {` to `FAILED_STEPS=()` using `sed`. Keep those two anchors, and keep the helpers between them, or the test breaks.
- pyenv leaves shims for every tool any Python version ever had, so `command -v pipx` can point to a dead shim. Use `pyenv which <tool>` to find the real binary.
- Never pip-upgrade Homebrew Python (it's externally managed under PEP 668) or run `gem update --system` on Homebrew Ruby. Use pipx, and follow `brew info ruby`.
- Test PATH and tool-detection changes with stub scripts in a temp dir on `PATH`, not with real installs.
- To check an installed agent: `launchctl kickstart gui/$(id -u)/com.craigfletcher.daily-update` (no `-k`: that kills a run in progress). Wait until `launchctl print gui/$(id -u)/com.craigfletcher.daily-update | grep -E 'state|last exit'` shows `state = not running` on its first line, then read `last exit code`. The day's log in `~/.local/log/` has the detail.

## Shared repository guidance

Read [AGENTS.md](AGENTS.md) for the shared contributor and agent instructions.
Keep the project-specific constraints above in effect.
