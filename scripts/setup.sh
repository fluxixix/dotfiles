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
# Mirrors (国内网络 / 未配置 Clash 时使用)
# ──────────────────────────────────────────────────
GITHUB_PROXY="${GITHUB_PROXY:-https://ghproxy.net/}"
export GITHUB_PROXY
# Homebrew 默认使用官方源；设置 HOMEBREW_MIRROR=1 时改用清华 TUNA 镜像
if [[ "${HOMEBREW_MIRROR:-0}" == "1" ]]; then
	export HOMEBREW_API_DOMAIN="${HOMEBREW_API_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api}"
	export HOMEBREW_BOTTLE_DOMAIN="${HOMEBREW_BOTTLE_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles}"
	export HOMEBREW_BREW_GIT_REMOTE="${HOMEBREW_BREW_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git}"
	export HOMEBREW_CORE_GIT_REMOTE="${HOMEBREW_CORE_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git}"
fi

github_ssh_ok() {
	local out
	out="$(ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1 || true)"
	echo "$out" | grep -q "successfully authenticated"
}

github_https_ok() {
	curl -fsSI --max-time 8 https://github.com >/dev/null 2>&1
}

gitee_ssh_ok() {
	local out
	out="$(ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new -T git@gitee.com 2>&1 | sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g' || true)"
	echo "$out" | grep -q "successfully authenticated"
}

gitee_https_ok() {
	curl -fsSI --max-time 8 https://gitee.com >/dev/null 2>&1
}

# ──────────────────────────────────────────────────
# Xcode Command Line Tools
# ──────────────────────────────────────────────────
section "Xcode Command Line Tools"

if xcode-select -p &>/dev/null; then
	info "Xcode Command Line Tools 已安装"
else
	warn "未检测到 Xcode Command Line Tools，正在触发安装..."
	xcode-select --install || true
	die "请在弹出的窗口完成 Command Line Tools 安装后重新运行本脚本"
fi

# ──────────────────────────────────────────────────
# SSH
# ──────────────────────────────────────────────────
section "SSH"

if github_ssh_ok; then
	info "GitHub SSH 连接已配置且正常，跳过 SSH 设置"
elif ! github_https_ok; then
	warn "当前无法直连 GitHub（可能未配置 Clash），跳过 SSH 设置；克隆 dotfiles 将使用 GitHub 镜像"
else
	warn "GitHub SSH 尚未配置，开始设置..."

	# Generate key (short filename; still ed25519)
	GITHUB_KEY="$HOME/.ssh/github"
	if [[ -f "$GITHUB_KEY" ]]; then
		info "SSH key already exists ($GITHUB_KEY), skipping generation"
	elif [[ -f "$HOME/.ssh/github_id_ed25519" ]]; then
		GITHUB_KEY="$HOME/.ssh/github_id_ed25519"
		info "Using existing SSH key ($GITHUB_KEY)"
	elif [[ -f "$HOME/.ssh/github_id_rsa" ]]; then
		GITHUB_KEY="$HOME/.ssh/github_id_rsa"
		info "Using existing SSH key ($GITHUB_KEY)"
	else
		mkdir -p "$HOME/.ssh"
		chmod 700 "$HOME/.ssh"
		ssh-keygen -t ed25519 -C "944292511@qq.com" -f "$GITHUB_KEY"
		info "SSH key generated ($GITHUB_KEY)"
	fi

	# Start ssh-agent
	eval "$(ssh-agent -s)"
	info "ssh-agent started"

	# Add key to ssh-agent
	ssh-add --apple-use-keychain "$GITHUB_KEY"
	info "Key added to ssh-agent"

	# Configure ~/.ssh/config
	SSH_CONFIG="$HOME/.ssh/config"
	KEY_FILE="~/.ssh/$(basename "$GITHUB_KEY")"
	BLOCK="Host github.com
  HostName ssh.github.com
  Port 443
  ProxyCommand sh -c 'nc -X 5 -x 127.0.0.1:7890 %h %p 2>/dev/null || nc %h %p'
  AddKeysToAgent yes
  UseKeychain yes
  IdentitiesOnly yes
  IdentityFile $KEY_FILE"

	touch "$SSH_CONFIG"

	if [[ -L "$SSH_CONFIG" ]]; then
		info "~/.ssh/config 是 dotfiles 管理的软链，跳过写入（要改就去仓库里的 ssh/config）"
	elif grep -q "Host github.com" "$SSH_CONFIG"; then
		info "GitHub config already exists in ~/.ssh/config, skipping"
	else
		echo "" >>"$SSH_CONFIG"
		echo "$BLOCK" >>"$SSH_CONFIG"
		info "GitHub config written to ~/.ssh/config"
	fi

	# Copy public key and wait for user
	pbcopy <"$GITHUB_KEY.pub"
	info "Public key copied to clipboard"

	echo ""
	open "https://github.com/settings/keys"
	echo -e "${YELLOW}已在浏览器中打开 GitHub SSH Keys 页面${NC}"
	echo -e "${YELLOW}点击 New SSH key，粘贴公钥，保存后回到此处按回车继续...${NC}"
	read -r || true

	# Test connection
	if github_ssh_ok; then
		info "GitHub SSH 连接成功！"
	else
		warn "GitHub SSH 仍未配置成功，继续使用 HTTPS 克隆（之后再配置 SSH 即可）"
	fi
fi

# ── Gitee SSH ──
if gitee_ssh_ok; then
	info "Gitee SSH 连接已配置且正常，跳过 Gitee 设置"
elif ! gitee_https_ok; then
	warn "当前无法访问 Gitee，跳过 Gitee SSH 设置"
else
	warn "Gitee SSH 尚未配置，开始设置..."

	GITEE_KEY="$HOME/.ssh/gitee"
	if [[ -f "$GITEE_KEY" ]]; then
		info "Gitee SSH key already exists ($GITEE_KEY), skipping generation"
	elif [[ -f "$HOME/.ssh/gitee_sync_key" ]]; then
		GITEE_KEY="$HOME/.ssh/gitee_sync_key"
		info "Using existing Gitee SSH key ($GITEE_KEY)"
	elif [[ -f "$HOME/.ssh/gitee_id_ed25519" ]]; then
		GITEE_KEY="$HOME/.ssh/gitee_id_ed25519"
		info "Using existing Gitee SSH key ($GITEE_KEY)"
	else
		mkdir -p "$HOME/.ssh"
		chmod 700 "$HOME/.ssh"
		ssh-keygen -t ed25519 -C "944292511@qq.com" -f "$GITEE_KEY"
		info "Gitee SSH key generated ($GITEE_KEY)"
	fi

	eval "$(ssh-agent -s)" >/dev/null
	ssh-add --apple-use-keychain "$GITEE_KEY"
	info "Gitee key added to ssh-agent"

	SSH_CONFIG="$HOME/.ssh/config"
	KEY_FILE="~/.ssh/$(basename "$GITEE_KEY")"
	BLOCK="Host gitee.com
  HostName gitee.com
  User git
  AddKeysToAgent yes
  UseKeychain yes
  IdentitiesOnly yes
  IdentityFile $KEY_FILE"

	touch "$SSH_CONFIG"

	if [[ -L "$SSH_CONFIG" ]]; then
		info "~/.ssh/config 是 dotfiles 管理的软链，跳过写入（要改就去仓库里的 ssh/config）"
	elif grep -q "Host gitee.com" "$SSH_CONFIG"; then
		info "Gitee config already exists in ~/.ssh/config, skipping"
	else
		echo "" >>"$SSH_CONFIG"
		echo "$BLOCK" >>"$SSH_CONFIG"
		info "Gitee config written to ~/.ssh/config"
	fi

	pbcopy <"$GITEE_KEY.pub"
	info "Gitee public key copied to clipboard"

	echo ""
	open "https://gitee.com/profile/sshkeys"
	echo -e "${YELLOW}已在浏览器中打开 Gitee SSH 公钥页面${NC}"
	echo -e "${YELLOW}登录 Gitee 账号 xcrayon，粘贴公钥保存后回到此处按回车继续...${NC}"
	read -r || true

	if gitee_ssh_ok; then
		info "Gitee SSH 连接成功！"
	else
		warn "Gitee SSH 仍未配置成功，可稍后手动检查 ~/.ssh/config 与 Gitee 公钥"
	fi
fi
# ──────────────────────────────────────────────────
# Homebrew
# ──────────────────────────────────────────────────
section "Homebrew"

if command -v brew &>/dev/null; then
	info "Homebrew already installed, skipping"
else
	info "Installing Homebrew（使用清华 TUNA 镜像）..."
	INSTALL_SH="$(mktemp)"
	BREW_INSTALL_URL="https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"
	if ! curl -fsSL --max-time 30 "$BREW_INSTALL_URL" -o "$INSTALL_SH"; then
		info "GitHub 直连不可用，改用镜像下载安装脚本"
		curl -fsSL --max-time 30 "${GITHUB_PROXY}${BREW_INSTALL_URL}" -o "$INSTALL_SH"
	fi
	/bin/bash "$INSTALL_SH"
	rm -f "$INSTALL_SH"

	if [[ -f /opt/homebrew/bin/brew ]]; then
		eval "$(/opt/homebrew/bin/brew shellenv)"
	elif [[ -f /usr/local/bin/brew ]]; then
		eval "$(/usr/local/bin/brew shellenv)"
	fi

	info "Homebrew installed"
fi

brew update
# ──────────────────────────────────────────────────
# Git
# ──────────────────────────────────────────────────
section "Git"

if command -v git &>/dev/null; then
	info "git already installed ($(git --version)), skipping"
else
	brew install git
	info "git installed"
fi
# ──────────────────────────────────────────────────
# Clone dotfiles
# ──────────────────────────────────────────────────
section "Dotfiles"

DOTFILES_DIR="$HOME/dotfiles"

if [[ -d "$DOTFILES_DIR" ]]; then
	info "Dotfiles already exist at $DOTFILES_DIR, skipping"
else
	CLONED_VIA_PROXY=0
	if github_ssh_ok; then
		git clone git@github.com:fluxixix/dotfiles.git "$DOTFILES_DIR"
	elif github_https_ok; then
		info "使用 HTTPS 克隆 dotfiles..."
		if ! git clone https://github.com/fluxixix/dotfiles.git "$DOTFILES_DIR" 2>/dev/null; then
			rm -rf "$DOTFILES_DIR"
			info "HTTPS 克隆失败，改用镜像克隆 dotfiles..."
			git clone "${GITHUB_PROXY}https://github.com/fluxixix/dotfiles.git" "$DOTFILES_DIR"
			CLONED_VIA_PROXY=1
		fi
	else
		info "GitHub 直连不可用，使用镜像克隆 dotfiles..."
		git clone "${GITHUB_PROXY}https://github.com/fluxixix/dotfiles.git" "$DOTFILES_DIR"
		CLONED_VIA_PROXY=1
	fi
	if [[ "$CLONED_VIA_PROXY" -eq 1 ]]; then
		git -C "$DOTFILES_DIR" remote set-url origin git@github.com:fluxixix/dotfiles.git
		info "已通过镜像克隆，origin 已设为 git@github.com:fluxixix/dotfiles.git（配置好 Clash/SSH 后可直接 pull/push）"
	fi
	info "Cloned dotfiles to $DOTFILES_DIR"
fi
# ──────────────────────────────────────────────────
# Restore
# ──────────────────────────────────────────────────
section "Restore"

RESTORE_SCRIPT="$DOTFILES_DIR/scripts/restore.sh"

[[ -f "$RESTORE_SCRIPT" ]] || die "restore.sh not found at $RESTORE_SCRIPT"

bash "$RESTORE_SCRIPT"
