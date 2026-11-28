# Mac Daily Updates

A shell script that automates daily maintenance on macOS — keeping Homebrew, npm, Python CLI tools, Ruby gems, and VS Code extensions up to date, and reporting pending macOS and Mac App Store updates. It runs unattended, as your user, with no `sudo`.

## What it does

1. **macOS** — checks for system software updates (reports them; doesn't install)
2. **Mac App Store** — reports outdated apps via `mas` (installs `mas` if missing). mas 2+ needs root to upgrade, so turn on App Store automatic updates to install them.
3. **Homebrew formulae** — updates and upgrades all installed packages
4. **Homebrew casks** — upgrades GUI apps (Chrome, Docker, Slack, etc.)
5. **Homebrew cleanup** — removes old versions and runs `brew doctor`
6. **npm global packages** — updates all global packages, and the MCP filesystem server where it is installed
7. **Python** — `pipx upgrade-all` when pipx is installed; upgrades pip, setuptools and wheel only in a pyenv Python. Homebrew's Python is externally managed and updates with `brew upgrade`.
8. **Ruby Gems** — upgrades installed gems and cleans up old versions. RubyGems itself comes with the Ruby (`brew upgrade ruby`).
9. **VS Code** — updates extensions (`code --update-extensions`). VS Code updates itself.

If any step fails, the script posts a macOS notification and exits with status 1.

## Usage

```bash
# Run all updates
./daily-update.sh

# Preview what would happen (no changes)
./daily-update.sh --dry-run
```

## Installation

Clone to the path the launchd plist expects. It is outside iCloud-synced `~/Documents`, which launchd jobs can be blocked from reading:

```bash
mkdir -p ~/Developer/GitHub/Wicked-Sick-Ltd
git clone https://github.com/Wicked-Sick-Ltd/mac-daily-updates.git ~/Developer/GitHub/Wicked-Sick-Ltd/mac-daily-updates
```

## Scheduling (launchd)

Install the LaunchAgent (runs daily at 6 AM; if the Mac is asleep then, it runs on wake):

```bash
cp ~/Developer/GitHub/Wicked-Sick-Ltd/mac-daily-updates/com.craigfletcher.daily-update.plist ~/Library/LaunchAgents/
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/com.craigfletcher.daily-update.plist
launchctl print "gui/$(id -u)/com.craigfletcher.daily-update" | grep -E 'state|last exit'
```

Run it now, without waiting for 6 AM:

```bash
launchctl kickstart "gui/$(id -u)/com.craigfletcher.daily-update"
```

To remove it: `launchctl bootout "gui/$(id -u)/com.craigfletcher.daily-update"`.

## Logs

Logs are written to `~/.local/log/daily-update-YYYY-MM-DD.log` and kept for 30 days. launchd also captures stdout and stderr in `/tmp/daily-update.stdout.log` and `/tmp/daily-update.stderr.log`.

## Requirements

- macOS 12+ (runs with the system `/bin/bash` 3.2)
- [Homebrew](https://brew.sh)
- Optional, each section is skipped when its tool is missing: npm, pipx or pyenv, Ruby, the VS Code app, [mas](https://github.com/mas-cli/mas) (auto-installed)

## Cloud agent environment

Cursor Cloud Agents for this repo run on Linux and validate only. `.cursor/install.sh` installs ShellCheck and Python (for `plistlib`). It installs the pinned shfmt binary when that download matches its checksum, and continues without shfmt when the architecture is unsupported or the download fails. It installs bats only when `*.bats` files are already in the repo. The install needs no secrets.

Run the maintenance script on a Mac. On Linux, use:

```bash
bash -n daily-update.sh
bash -n .cursor/install.sh
bash .cursor/install_test.sh
bash tests/run_step_test.sh
python3 tests/agent_instruction_network_disclosure_test.py
shellcheck -x daily-update.sh .cursor/install.sh .cursor/install_test.sh tests/run_step_test.sh
python3 -c 'import plistlib, pathlib
for path in pathlib.Path(".").rglob("*.plist"):
    if ".git" in path.parts:
        continue
    with path.open("rb") as handle:
        plistlib.load(handle)
    print(path)'
```

<!-- repository-guidance:begin -->
## Contributing and agent guidance

- [Contributor guide](CONTRIBUTING.md): development workflow and validation.
- [Agent instructions](AGENTS.md): shared guidance for Codex and other coding agents.
- [Security policy](SECURITY.md): private vulnerability reporting.

## Repository license

MIT licensed; see [LICENSE](LICENSE). Preserve third-party notices.
<!-- repository-guidance:end -->
