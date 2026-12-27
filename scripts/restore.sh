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

# ── 国内镜像 / GitHub 代理（未配置 Clash 时使用）
GITHUB_PROXY="${GITHUB_PROXY:-https://ghproxy.net/}"
export GITHUB_PROXY
# Homebrew 默认使用官方源；设置 HOMEBREW_MIRROR=1 时改用清华 TUNA 镜像
if [[ "${HOMEBREW_MIRROR:-0}" == "1" ]]; then
	export HOMEBREW_API_DOMAIN="${HOMEBREW_API_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api}"
	export HOMEBREW_BOTTLE_DOMAIN="${HOMEBREW_BOTTLE_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles}"
	export HOMEBREW_BREW_GIT_REMOTE="${HOMEBREW_BREW_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git}"
	export HOMEBREW_CORE_GIT_REMOTE="${HOMEBREW_CORE_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git}"
fi

GITHUB_CLONE_BASE="https://github.com"
GITHUB_RAW_BASE="https://raw.githubusercontent.com"
if ! curl -fsSI --max-time 8 https://github.com >/dev/null 2>&1; then
	warn "GitHub 直连不可用，改用镜像: $GITHUB_PROXY"
	GITHUB_CLONE_BASE="${GITHUB_PROXY}https://github.com"
	GITHUB_RAW_BASE="${GITHUB_PROXY}https://raw.githubusercontent.com"
	if [[ -z "${GIT_CONFIG_COUNT:-}" ]]; then
		export GIT_CONFIG_COUNT=1
		export GIT_CONFIG_KEY_0="url.${GITHUB_PROXY}https://github.com/.insteadOf"
		export GIT_CONFIG_VALUE_0="https://github.com/"
	fi
fi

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

for dir in bat btop fish ghostty git kaku mihomo npm nvim pip starship tmux uv yazi; do
	link_dir "$DOTFILES_DIR/$dir" "$CONFIG_DIR/$dir" || true
done
# ──────────────────────────────────────────────────
# Brew bundle
# ──────────────────────────────────────────────────
section "Brew bundle"

setup_homebrew_env || die "Homebrew not found. Install Homebrew first."
# Homebrew 7+: 先信任 Brewfile 里的第三方 tap，避免 brew bundle 要求手动 brew trust
if brew trust --help >/dev/null 2>&1; then
	section "Brew trust"
	while IFS= read -r tap; do
		[[ -n "$tap" ]] || continue
		if brew trust --tap "$tap" >/dev/null 2>&1; then
			info "Trusted tap: $tap"
		else
			warn "Could not trust tap: $tap"
		fi
	done < <(grep -E '^tap "' "$DOTFILES_DIR/Brewfile" | sed -E 's/^tap "([^"]+)".*/\1/' || true)
fi
brew bundle --file="$DOTFILES_DIR/Brewfile"
# ──────────────────────────────────────────────────
# mihomo LaunchAgent（开机自启，跑仓库这份配置）
# ──────────────────────────────────────────────────
section "mihomo LaunchAgent"

MIHOMO_BIN="$(command -v mihomo 2>/dev/null || echo "")"
if [[ -z "$MIHOMO_BIN" ]]; then
	warn "mihomo not found in PATH, skipping LaunchAgent (brew bundle installs it)"
else
	AGENT_LABEL="local.mihomo"
	AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
	AGENT_DOMAIN="gui/$(id -u)"
	mkdir -p "$HOME/Library/LaunchAgents"
	cat >"$AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$AGENT_LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>$MIHOMO_BIN</string>
		<string>-d</string>
		<string>$CONFIG_DIR/mihomo</string>
		<string>-f</string>
		<string>$CONFIG_DIR/mihomo/config.yaml</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
	<key>StandardOutPath</key>
	<string>$CONFIG_DIR/mihomo/mihomo.log</string>
	<key>StandardErrorPath</key>
	<string>$CONFIG_DIR/mihomo/mihomo.log</string>
</dict>
</plist>
EOF
	launchctl bootout "$AGENT_DOMAIN/$AGENT_LABEL" 2>/dev/null || true
	if launchctl bootstrap "$AGENT_DOMAIN" "$AGENT_PLIST"; then
		info "LaunchAgent loaded: $AGENT_LABEL (log: $CONFIG_DIR/mihomo/mihomo.log)"
	else
		warn "launchctl bootstrap failed, run it manually: launchctl bootstrap $AGENT_DOMAIN $AGENT_PLIST"
	fi
fi
# ──────────────────────────────────────────────────
# Magpie CLI
# ──────────────────────────────────────────────────
section "Magpie CLI"

MAGPIE_APP_BIN="/Applications/magpie.app/Contents/MacOS/magpie"
MAGPIE_BIN="$HOME/.local/bin/magpie"
if [[ -x "$MAGPIE_APP_BIN" ]]; then
	mkdir -p "$HOME/.local/bin"
	if [[ -e "$MAGPIE_BIN" && ! -L "$MAGPIE_BIN" ]]; then
		warn "$MAGPIE_BIN exists and is not a symlink, skipping"
	else
		ln -sfn "$MAGPIE_APP_BIN" "$MAGPIE_BIN"
		info "Linked command $MAGPIE_BIN → $MAGPIE_APP_BIN"
	fi
else
	warn "Magpie app not found at $MAGPIE_APP_BIN, skipping CLI link"
fi
# ──────────────────────────────────────────────────
# Yazi plugins & flavors
# ──────────────────────────────────────────────────
section "Yazi packages"

if command -v ya &>/dev/null; then
	ya pkg install || warn "ya pkg install failed, run it manually after restore"
	info "Yazi packages installed"
else
	warn "ya not found in PATH, skipping Yazi packages (run 'ya pkg install' manually)"
fi
# ──────────────────────────────────────────────────
# Kaku shell integration
# ──────────────────────────────────────────────────
section "Kaku"

if command -v kaku &>/dev/null; then
	# 重定向 stdin：kaku init 检测到非交互 shell 后会跳过可选工具（lazygit / zoxide）安装，
	# 避免在 restore.sh 里卡在确认提示上。AI 助手与远程访问默认关闭，需手动开启。
	if kaku init --shell fish </dev/null; then
		info "Kaku fish integration installed"
	else
		warn "kaku init failed, run it manually: kaku init --shell fish"
	fi
else
	warn "kaku not found in PATH, skipping Kaku integration (brew bundle installs the cask)"
fi

# ──────────────────────────────────────────────────
# TPM
# ──────────────────────────────────────────────────
section "TPM"

TPM_DIR="$HOME/.config/tmux/plugins/tpm"

if [[ -d "$TPM_DIR" ]]; then
	info "TPM already installed, skipping"
else
	git clone "$GITHUB_CLONE_BASE/tmux-plugins/tpm" "$TPM_DIR"
	info "TPM installed"
fi

info "Installing tmux plugins..."
bash "$TPM_DIR/bin/install_plugins"
info "Tmux plugins installed"
# ──────────────────────────────────────────────────
# Secrets template
# ──────────────────────────────────────────────────
section "Secrets"

SECRETS_FILE="$CONFIG_DIR/fish/conf.d/secrets.fish"
if [[ -f "$SECRETS_FILE" ]]; then
	chmod 600 "$SECRETS_FILE" 2>/dev/null || true
	info "Secrets file exists: $SECRETS_FILE"
else
	mkdir -p "$(dirname "$SECRETS_FILE")"
	cp "$DOTFILES_DIR/fish/secrets.example.fish" "$SECRETS_FILE"
	chmod 600 "$SECRETS_FILE"
	warn "Created $SECRETS_FILE from template; add your API keys there (gitignored)"
fi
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
# Fisher (Fish plugin manager)
# ──────────────────────────────────────────────────
section "Fisher"

if ! fish -c "functions -q fisher" &>/dev/null; then
	mkdir -p "$HOME/.local/share/fish/site-functions"
	if curl --fail --silent --show-error --location "$GITHUB_RAW_BASE/jorgebucaran/fisher/main/functions/fisher.fish" |
		fish -c 'source && fisher install jorgebucaran/fisher' &>/dev/null &&
		fish -c "functions -q fisher" &>/dev/null; then
		info "Fisher installed"
	else
		warn "Fisher installation failed, skipping plugin installation"
	fi
fi

if fish -c "functions -q fisher" &>/dev/null; then
	if fish -c "fisher update"; then
		info "Fisher plugins installed"
	else
		warn "Fisher plugin update failed, run 'fisher update' manually"
	fi
fi

echo -e "\n${GREEN}Dotfiles restored successfully!${NC}"
