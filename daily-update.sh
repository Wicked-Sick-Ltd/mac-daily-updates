#!/bin/bash
#
# daily-update.sh — Daily macOS maintenance script
# Keeps Homebrew, npm, Python CLI tools, Ruby gems and VS Code extensions up to
# date, and reports pending macOS and Mac App Store updates. Never uses sudo.
#
# Usage:
#   ./daily-update.sh          # Run all updates
#   ./daily-update.sh --dry-run # Show what would be updated without making changes
#
# Scheduled by com.craigfletcher.daily-update.plist (launchd, 6 AM daily); see README.
# Exits 1 (and posts a notification) when any step failed.
#

set -euo pipefail

# ─── Configuration ──────────────────────────────────────────────
LOG_DIR="${HOME}/.local/log"
LOG_FILE="${LOG_DIR}/daily-update-$(date +%Y-%m-%d).log"
DRY_RUN=false

if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN=true
fi

# ─── Lock file (prevent concurrent runs) ─────────────────────
LOCK_FILE="/tmp/daily-update.lock"
if [[ -f "$LOCK_FILE" ]]; then
    LOCK_PID=$(cat "$LOCK_FILE" 2>/dev/null || echo "")
    if [[ -n "$LOCK_PID" ]] && kill -0 "$LOCK_PID" 2>/dev/null; then
        echo "Another instance is already running (PID $LOCK_PID). Exiting."
        exit 1
    fi
    # Stale lock file from a crashed run — remove it
    rm -f "$LOCK_FILE"
fi
echo $$ > "$LOCK_FILE"
trap 'rm -f "$LOCK_FILE"' EXIT

# ─── Helpers ────────────────────────────────────────────────────
mkdir -p "$LOG_DIR"

# Rotate logs older than 30 days
find "$LOG_DIR" -name 'daily-update-*.log' -mtime +30 -delete 2>/dev/null || true

log() {
    local msg
    msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$msg" | tee -a "$LOG_FILE"
}

section() {
    log ""
    log "═══════════════════════════════════════════════════════"
    log "  $1"
    log "═══════════════════════════════════════════════════════"
}

run_step() {
    local description="$1"
    shift
    log "→ $description"
    if $DRY_RUN; then
        log "  [dry-run] Would execute: $*"
        return 0
    fi
    if "$@" >> "$LOG_FILE" 2>&1; then
        log "  ✓ Done"
    else
        log "  ✗ Failed (exit code $?) — continuing..."
        FAILED_STEPS+=("$description")
    fi
}
FAILED_STEPS=()

timeout_cmd() {
    local seconds="$1"
    shift
    if command -v gtimeout &>/dev/null; then
        gtimeout "$seconds" "$@"
    elif command -v timeout &>/dev/null; then
        timeout "$seconds" "$@"
    else
        # Portable fallback using perl (always available on macOS)
        perl -e 'alarm(shift @ARGV); exec @ARGV' "$seconds" "$@"
    fi
}

# Ensure Homebrew is in PATH (Apple Silicon vs Intel)
if [[ -f /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -f /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
fi

# User-level tool installs (pipx puts its apps here); pyenv shims go ahead of it
if [[ -d "${HOME}/.local/bin" ]]; then
    export PATH="${HOME}/.local/bin:${PATH}"
fi

# Ensure pyenv shims are in PATH (ahead of Homebrew)
if [[ -d "${HOME}/.pyenv" ]]; then
    export PYENV_ROOT="${HOME}/.pyenv"
    export PATH="${PYENV_ROOT}/shims:${PYENV_ROOT}/bin:${PATH}"
fi

# Ensure npm global bin is in PATH
if [[ -d "${HOME}/.npm-global/bin" ]]; then
    export PATH="${HOME}/.npm-global/bin:${PATH}"
fi

# Prefer Homebrew Ruby over Apple's /usr/bin/ruby. Older formulae were
# keg-only (not linked into bin), so add its opt path explicitly.
if [[ -n "${HOMEBREW_PREFIX:-}" && -d "${HOMEBREW_PREFIX}/opt/ruby/bin" ]]; then
    export PATH="${HOMEBREW_PREFIX}/opt/ruby/bin:${PATH}"
fi

# Install gems where `gem install` puts them (Homebrew Ruby's own, user-writable
# gem dir). Only Apple's Ruby has a root-owned gem dir; use the user dir there.
# A ruby that fails to run (stub or broken install) must not abort the run.
GEM_DIR=""
if command -v ruby &>/dev/null; then
    GEM_DIR="$(ruby -e 'print Gem.dir' 2>/dev/null)" || GEM_DIR=""
fi
if [[ -n "$GEM_DIR" && ! -w "$GEM_DIR" ]]; then
    GEM_HOME="$(ruby -e 'print Gem.user_dir' 2>/dev/null)" || GEM_HOME=""
    if [[ -n "$GEM_HOME" ]]; then
        export GEM_HOME
        export PATH="${GEM_HOME}/bin:${PATH}"
    fi
fi

# VS Code CLI, when `code` was never added to PATH
VSCODE_BIN="/Applications/Visual Studio Code.app/Contents/Resources/app/bin"
if ! command -v code &>/dev/null && [[ -x "${VSCODE_BIN}/code" ]]; then
    export PATH="${PATH}:${VSCODE_BIN}"
fi

# ─── Start ──────────────────────────────────────────────────────
log "Daily macOS update started"
log "Hostname: $(hostname)"
log "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
if $DRY_RUN; then
    log "*** DRY RUN MODE — no changes will be made ***"
fi

SUMMARY=()
add_summary() {
    SUMMARY+=("  $1")
}

# ─── 1. macOS Software Updates ──────────────────────────────────
section "macOS Software Updates"
MACOS_UPDATES=$(timeout_cmd 120 softwareupdate -l 2>&1 || true)
if echo "$MACOS_UPDATES" | grep -q "No new software available"; then
    log "  macOS is up to date"
    add_summary "macOS: Up to date"
else
    log "  Available updates:"
    echo "$MACOS_UPDATES" | tee -a "$LOG_FILE"
    add_summary "macOS: Updates available (see log for details)"
fi

# ─── 2. Mac App Store (mas) ─────────────────────────────────────
section "Mac App Store"
if ! command -v mas &>/dev/null; then
    run_step "Installing mas (Mac App Store CLI)" brew install mas
fi
if command -v mas &>/dev/null; then
    # Report only: mas 2+ needs root to upgrade apps and this script never
    # uses sudo. Turn on App Store automatic updates to install them.
    MAS_OUTDATED=$(mas outdated 2>/dev/null || true)
    if [[ -z "$MAS_OUTDATED" ]]; then
        log "  All App Store apps are up to date"
        add_summary "App Store: Up to date"
    else
        log "  Outdated apps (install via App Store automatic updates or 'sudo mas upgrade'):"
        echo "$MAS_OUTDATED" | tee -a "$LOG_FILE"
        add_summary "App Store: $(echo "$MAS_OUTDATED" | wc -l | tr -d ' ') app(s) outdated (not upgraded; needs root)"
    fi
else
    log "  mas not available — skipping"
    add_summary "App Store: Skipped (mas not installed)"
fi

# ─── 3. Homebrew ────────────────────────────────────────────────
section "Homebrew"
run_step "Updating Homebrew" brew update

BREW_OUTDATED=$(brew outdated 2>/dev/null || true)
if [[ -z "$BREW_OUTDATED" ]]; then
    log "  All formulae are up to date"
    add_summary "Homebrew formulae: Up to date"
else
    log "  Outdated formulae: $BREW_OUTDATED"
    run_step "Upgrading formulae" brew upgrade
    add_summary "Homebrew formulae: Upgraded $(echo "$BREW_OUTDATED" | wc -l | tr -d ' ') package(s)"
fi

# ─── 4. Homebrew Casks ──────────────────────────────────────────
section "Homebrew Casks"
CASK_OUTDATED=$(brew outdated --cask 2>/dev/null || true)
if [[ -z "$CASK_OUTDATED" ]]; then
    log "  All casks are up to date"
    add_summary "Homebrew casks: Up to date"
else
    log "  Outdated casks: $CASK_OUTDATED"
    run_step "Upgrading casks" brew upgrade --cask
    add_summary "Homebrew casks: Upgraded $(echo "$CASK_OUTDATED" | wc -l | tr -d ' ') cask(s)"
fi

# ─── 5. Homebrew Cleanup ────────────────────────────────────────
section "Homebrew Cleanup"
run_step "Cleaning up old versions" brew cleanup
log "→ Running brew doctor"
if $DRY_RUN; then
    log "  [dry-run] Would execute: brew doctor"
    add_summary "Homebrew health: Skipped (dry run)"
else
    DOCTOR_OUTPUT=$(brew doctor 2>&1 || true)
    echo "$DOCTOR_OUTPUT" >> "$LOG_FILE"
    if echo "$DOCTOR_OUTPUT" | grep -q "Your system is ready to brew"; then
        log "  ✓ Done"
        add_summary "Homebrew health: Clean"
    else
        log "  ✗ Warnings found"
        add_summary "Homebrew health: Warnings found (see log)"
    fi
fi

# ─── 6. npm Global Packages ────────────────────────────────────
section "npm Global Packages"
if command -v npm &>/dev/null; then
    run_step "Updating global npm packages" npm update -g

    NPM_OUTDATED=$(npm outdated -g 2>/dev/null || true)
    if [[ -z "$NPM_OUTDATED" ]]; then
        add_summary "npm global: Up to date"
    else
        log "  Still outdated (beyond semver range):"
        echo "$NPM_OUTDATED" | tee -a "$LOG_FILE"
        add_summary "npm global: Some packages outdated beyond semver range"
    fi

    # Pin past the semver range, but only on Macs that already have it
    if npm ls -g --depth=0 @modelcontextprotocol/server-filesystem &>/dev/null; then
        run_step "Updating MCP filesystem server" \
            npm install -g @modelcontextprotocol/server-filesystem@latest
    fi
else
    log "  npm not found — skipping"
    add_summary "npm: Not installed"
fi

# ─── 7. pip3 ────────────────────────────────────────────────────
section "Python"
PYTHON_DONE=false
# A pyenv shim exists for every tool any pyenv version ever had, and fails
# when the active version lacks it, so resolve a pipx shim to the real binary.
PIPX="$(command -v pipx || true)"
if [[ -n "${PYENV_ROOT:-}" && "$PIPX" == "${PYENV_ROOT}/shims/"* ]]; then
    PIPX="$(pyenv which pipx 2>/dev/null)" || PIPX=""
    # Next pipx in PATH order behind the shims
    for candidate in "${HOME}/.local/bin/pipx" "${HOMEBREW_PREFIX:-}/bin/pipx"; do
        if [[ -z "$PIPX" && -x "$candidate" ]]; then
            PIPX="$candidate"
        fi
    done
fi
if [[ -n "$PIPX" ]]; then
    run_step "Upgrading pipx apps" "$PIPX" upgrade-all
    add_summary "pipx: Apps upgraded"
    PYTHON_DONE=true
fi
# Only upgrade pip in a user-managed Python (pyenv). Homebrew's Python is
# externally managed (PEP 668) and Homebrew says not to pip-upgrade it. The
# pip3 shim is under ~/.pyenv even when `pyenv global system` hands it to
# Homebrew's Python, so ask pyenv which pip3 it really runs.
PYENV_PIP3=""
if command -v pyenv &>/dev/null; then
    PYENV_PIP3="$(pyenv which pip3 2>/dev/null)" || PYENV_PIP3=""
fi
if [[ -n "${PYENV_ROOT:-}" && "$PYENV_PIP3" == "${PYENV_ROOT}/versions/"* ]]; then
    run_step "Upgrading pip, setuptools, wheel (pyenv)" \
        "$PYENV_PIP3" install --upgrade pip setuptools wheel

    PIP_OUTDATED=$("$PYENV_PIP3" list --outdated --format=columns 2>/dev/null || true)
    if [[ -z "$PIP_OUTDATED" ]] || { [[ "$PIP_OUTDATED" == *"Package"*"Version"* ]] && [[ $(echo "$PIP_OUTDATED" | wc -l) -le 2 ]]; }; then
        log "  All pip3 packages are up to date"
        add_summary "pip3 (pyenv): Up to date"
    else
        log "  Outdated packages:"
        echo "$PIP_OUTDATED" | tee -a "$LOG_FILE"
        OUTDATED_COUNT=$(echo "$PIP_OUTDATED" | tail -n +3 | wc -l | tr -d ' ')
        add_summary "pip3 (pyenv): Core tools updated; ${OUTDATED_COUNT} other package(s) outdated (manual review recommended)"
    fi
    PYTHON_DONE=true
fi
if ! $PYTHON_DONE; then
    log "  No pipx or pyenv-managed Python — skipping (Homebrew Python updates with brew upgrade)"
    add_summary "Python: Skipped (no pipx or pyenv-managed Python)"
fi

# ─── 8. Ruby Gems ─────────────────────────────────────────────
section "Ruby Gems"
if command -v gem &>/dev/null; then
    # No `gem update --system`: RubyGems ships with the Ruby (brew upgrade ruby)
    run_step "Updating installed gems" gem update --no-document
    run_step "Cleaning up old gem versions" gem cleanup

    GEM_OUTDATED=$(gem outdated 2>/dev/null || true)
    if [[ -z "$GEM_OUTDATED" ]]; then
        add_summary "Ruby Gems: Up to date"
    else
        log "  Still outdated:"
        echo "$GEM_OUTDATED" | tee -a "$LOG_FILE"
        OUTDATED_COUNT=$(echo "$GEM_OUTDATED" | wc -l | tr -d ' ')
        add_summary "Ruby Gems: ${OUTDATED_COUNT} gem(s) still outdated (see log)"
    fi
else
    log "  gem not found — skipping"
    add_summary "Ruby Gems: Not installed"
fi

# ─── 9. VS Code ────────────────────────────────────────────────
section "VS Code"
if command -v code &>/dev/null; then
    # VS Code updates itself; this covers extensions only
    if code --help 2>/dev/null | grep -q -- '--update-extensions'; then
        run_step "Updating VS Code extensions" code --update-extensions
    else
        run_step "Updating all VS Code extensions" \
            bash -c 'code --list-extensions | xargs -L 1 code --install-extension --force'
    fi
    add_summary "VS Code: Extensions updated"
else
    log "  VS Code CLI not found — skipping"
    add_summary "VS Code: CLI not available"
fi

# ─── Summary ────────────────────────────────────────────────────
section "Summary"
log ""
printf '%s\n' "${SUMMARY[@]}" | tee -a "$LOG_FILE"
log ""
log "Daily update complete. Full log: $LOG_FILE"
log "─────────────────────────────────────────────────────────────"

# Unattended runs only log locally, so surface failures and exit non-zero
if (( ${#FAILED_STEPS[@]} > 0 )); then
    log "${#FAILED_STEPS[@]} step(s) failed: ${FAILED_STEPS[*]}"
    osascript -e "display notification \"${#FAILED_STEPS[@]} step(s) failed. See ${LOG_FILE}\" with title \"Daily update\"" &>/dev/null || true
    exit 1
fi
