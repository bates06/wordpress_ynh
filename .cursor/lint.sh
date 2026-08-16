#!/usr/bin/env bash
#
# Convenience wrapper that runs the two static-analysis tools for this
# YunoHost package: shellcheck (Bash scripts) and package_linter (whole app).
#
# Usage: ./.cursor/lint.sh
#
# Note: a non-zero exit only means findings were reported (this legacy
# packaging-v1 app has known linter findings); it does not indicate the tools
# themselves failed.
set -uo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLS_DIR="${YNH_TOOLS_DIR:-$HOME/.yunohost-tools}"
LINTER_DIR="$TOOLS_DIR/package_linter"

hr() { printf '\n\033[1;34m======== %s ========\033[0m\n' "$*"; }

# --- shellcheck -------------------------------------------------------------
hr "shellcheck (scripts/)"
mapfile -t SCRIPTS < <(find "$APP_DIR/scripts" -type f ! -name '*.md')
shellcheck --external-sources "${SCRIPTS[@]}"
sc_rc=$?
[ $sc_rc -eq 0 ] && echo "shellcheck: no findings" || echo "shellcheck: findings reported (exit $sc_rc)"

# --- package_linter ---------------------------------------------------------
hr "package_linter (whole package)"
if [ ! -x "$LINTER_DIR/venv/bin/python" ]; then
	echo "package_linter is not installed. Run ./.cursor/install.sh first." >&2
	exit 1
fi
# Keep the linter's catalog cache "fresh" so it never attempts a network reset
# onto the catalog's (renamed) branch.
[ -d "$LINTER_DIR/.apps" ] && touch "$LINTER_DIR/.apps_git_clone_cache"
( cd "$LINTER_DIR" && ./venv/bin/python ./package_linter.py "$APP_DIR" )
pl_rc=$?
[ $pl_rc -eq 0 ] && echo "package_linter: no critical issues" || echo "package_linter: findings reported (exit $pl_rc)"

hr "done"
