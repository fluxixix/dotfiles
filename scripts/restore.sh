#!/bin/bash

set -Eeuo pipefail
IFS=$'\n\t'

# ──────────────────────────────────────────────────
# Colors & logging
# ──────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info() { echo -e "${GREEN}[✓]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
section() { echo -e "\n${YELLOW}── $* ──${NC}"; }
die() {
	echo -e "${RED}[✗]${NC} $*" >&2
	exit 1
}

trap 'die "Error on line $LINENO"' ERR
# ──────────────────────────────────────────────────
# Preparation
# ──────────────────────────────────────────────────
section "Preparation"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_DIR="$HOME/.config"

info "Dotfiles: $DOTFILES_DIR"
info "Config:   $CONFIG_DIR"

mkdir -p "$CONFIG_DIR"
mkdir -p "$HOME"
touch "$HOME/.hushlogin"
# ──────────────────────────────────────────────────
# Functions
# ──────────────────────────────────────────────────
find_brew() {
	local candidate
	if command -v brew &>/dev/null; then
		command -v brew
		return 0
	fi
	for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
		if [[ -x "$candidate" ]]; then
			echo "$candidate"
			return 0
		fi
	done
	return 1
}

setup_homebrew_env() {
	local brew_path
	brew_path="$(find_brew)" || return 1
	eval "$("$brew_path" shellenv)"
}

link_dir() {
	local src="$1" dst="$2"
	if [[ ! -d "$src" ]]; then
		warn "Missing source dir: $src, skipping"
		return 1
	fi
	mkdir -p "$(dirname "$dst")"
	if [[ -L "$dst" ]]; then
		rm "$dst"
	elif [[ -e "$dst" ]]; then
		warn "$dst exists and is not a symlink, refusing to replace it"
		return 1
	fi
	ln -s "$src" "$dst"
	info "Linked dir  $dst → $src"
}

link_file() {
	local src="$1" dst="$2"
	if [[ ! -f "$src" ]]; then
		warn "Missing source file: $src, skipping"
		return 1
	fi
	mkdir -p "$(dirname "$dst")"
	if [[ -L "$dst" ]]; then
		rm "$dst"
	elif [[ -e "$dst" ]]; then
		warn "$dst exists and is not a symlink, refusing to replace it"
		return 1
	fi
	ln -s "$src" "$dst"
	info "Linked file $dst → $src"
}
# ──────────────────────────────────────────────────
# Config dirs
# ──────────────────────────────────────────────────
section "Config dirs"

for dir in aerospace bat btop eza fish ghostty git go-musicfox lazygit npm nvim starship tmux yazi; do
	link_dir "$DOTFILES_DIR/$dir" "$CONFIG_DIR/$dir" || true
done
# ──────────────────────────────────────────────────
# Brew bundle
# ──────────────────────────────────────────────────
section "Brew bundle"

setup_homebrew_env || die "Homebrew not found. Install Homebrew first."
brew bundle --file="$DOTFILES_DIR/Brewfile"
# ──────────────────────────────────────────────────
# TPM
# ──────────────────────────────────────────────────
section "TPM"

TPM_DIR="$HOME/.config/tmux/plugins/tpm"

if [[ -d "$TPM_DIR" ]]; then
	info "TPM already installed, skipping"
else
	git clone https://github.com/tmux-plugins/tpm "$TPM_DIR"
	info "TPM installed"
fi

info "Installing tmux plugins..."
bash "$TPM_DIR/bin/install_plugins"
info "Tmux plugins installed"
# ──────────────────────────────────────────────────
# Default shell → fish
# ──────────────────────────────────────────────────
section "Default shell"

FISH_PATH="$(command -v fish 2>/dev/null || echo "")"
if [[ -z "$FISH_PATH" ]]; then
	warn "fish not found in PATH, skipping default shell setup"
else
	if ! grep -qxF "$FISH_PATH" /etc/shells; then
		echo "$FISH_PATH" | sudo tee -a /etc/shells >/dev/null
		info "Added $FISH_PATH to /etc/shells"
	fi
	if [[ "$SHELL" == "$FISH_PATH" ]]; then
		info "fish is already the default shell"
	else
		chsh -s "$FISH_PATH"
		info "Default shell set to $FISH_PATH"
	fi
fi
# ──────────────────────────────────────────────────
# Cargo packages
# ──────────────────────────────────────────────────
section "Cargo packages"

if ! command -v cargo &>/dev/null; then
	warn "cargo not found in PATH, skipping cargo installs"
else
	for pkg in cargo-cache cargo-update; do
		if cargo install --list | grep -q "^${pkg} "; then
			info "$pkg is already installed, skipping"
		else
			cargo install "$pkg"
			info "Installed $pkg"
		fi
	done
fi

# ──────────────────────────────────────────────────
# Global npm packages
# ──────────────────────────────────────────────────
section "Global npm packages"

if ! command -v npm &>/dev/null; then
	warn "npm not found in PATH, skipping global npm installs"
else
	if npm list -g @google/gemini-cli --depth=0 &>/dev/null; then
		info "@google/gemini-cli is already installed, skipping"
	else
		# npm 12+ blocks native build scripts by default; allow node-pty so Gemini CLI's shell tool works
		npm install -g @google/gemini-cli --allow-scripts=node-pty,@github/keytar
		info "Installed @google/gemini-cli"
	fi
fi

# ──────────────────────────────────────────────────
# Fisher (Fish plugin manager)
# ──────────────────────────────────────────────────
section "Fisher"

if ! fish -c "functions -q fisher" &>/dev/null; then
	mkdir -p "$HOME/.local/share/fish/site-functions"
	curl --fail --silent --show-error --location https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | fish 2>/dev/null
	if fish -c "functions -q fisher" &>/dev/null; then
		info "Fisher installed"
	else
		warn "Fisher installation failed, skipping plugin installation"
	fi
fi

fish -c "functions -q fisher" &>/dev/null && fish -c "fisher update" && info "Fisher plugins installed"

echo -e "\n${GREEN}Dotfiles restored successfully!${NC}"
