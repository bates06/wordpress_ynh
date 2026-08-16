#!/usr/bin/env bash
#
# Idempotent Cloud Agent setup for the wordpress_ynh YunoHost package.
#
# This repository is a YunoHost application package (packaging format v1):
# a set of Bash maintenance scripts (install/remove/upgrade/backup/restore/...)
# plus manifest/config files. Its development workflow is static analysis, so
# this script provisions the two canonical tools used to check such packages:
#
#   * shellcheck        - static analysis for the Bash scripts
#   * package_linter    - YunoHost's official app-package linter
#
# Heavy/external tooling is installed under $HOME so it never pollutes the
# packaged app or shows up in the linter's own analysis.
set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
TOOLS_DIR="${YNH_TOOLS_DIR:-$HOME/.yunohost-tools}"
LINTER_DIR="$TOOLS_DIR/package_linter"
CATALOG_DIR="$LINTER_DIR/.apps"

# Last package_linter commit that still fully supports packaging format v1
# (manifest.json), which this app uses. Newer commits only accept
# manifest.toml (packaging v2).
LINTER_COMMIT="1e06b8146fa4864af69eebee88e639e07d636e43"
LINTER_REPO="https://github.com/YunoHost/package_linter"
CATALOG_REPO="https://github.com/YunoHost/apps"

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

# ---------------------------------------------------------------------------
# 1. System packages
# ---------------------------------------------------------------------------
log "Installing system packages (shellcheck, python venv, jq, git, curl)"
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -qq
sudo apt-get install -y -qq \
	shellcheck \
	python3 \
	python3-venv \
	python3-pip \
	jq \
	git \
	curl

# ---------------------------------------------------------------------------
# 2. package_linter (pinned) + its virtualenv
# ---------------------------------------------------------------------------
log "Setting up package_linter (pinned to ${LINTER_COMMIT:0:10})"
mkdir -p "$TOOLS_DIR"
if [ ! -d "$LINTER_DIR/.git" ]; then
	git clone --quiet "$LINTER_REPO" "$LINTER_DIR"
fi
git -C "$LINTER_DIR" fetch --quiet origin
git -C "$LINTER_DIR" checkout --quiet "$LINTER_COMMIT"

if [ ! -x "$LINTER_DIR/venv/bin/python" ]; then
	python3 -m venv "$LINTER_DIR/venv"
fi
"$LINTER_DIR/venv/bin/pip" install --quiet --upgrade pip
"$LINTER_DIR/venv/bin/pip" install --quiet jsonschema toml packaging pyparsing six

# ---------------------------------------------------------------------------
# 3. YunoHost apps catalog (used by the linter's "Catalog infos" checks)
# ---------------------------------------------------------------------------
# The pinned linter still refers to the catalog's old "master" branch, but the
# upstream catalog has since renamed its default branch to "main". We clone the
# catalog once and add compatible master refs so the linter never tries (and
# fails) to reset onto a non-existent origin/master.
log "Preparing YunoHost apps catalog for linter catalog checks"
if [ ! -d "$CATALOG_DIR/.git" ]; then
	git clone --quiet "$CATALOG_REPO" "$CATALOG_DIR"
fi
git -C "$CATALOG_DIR" fetch --quiet origin
git -C "$CATALOG_DIR" update-ref refs/remotes/origin/master refs/remotes/origin/main
git -C "$CATALOG_DIR" branch -f master origin/main >/dev/null 2>&1
# Mark the linter's clone cache as fresh so it skips its network refresh.
touch "$LINTER_DIR/.apps_git_clone_cache"

log "Setup complete. Run ./.cursor/lint.sh to lint the package."
