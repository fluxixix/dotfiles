#!/bin/bash

set -Eeuo pipefail
IFS=$'\n\t'

# --dry-run: print what would change, touch nothing
DRY_RUN=0
case "${1:-}" in
	--dry-run) DRY_RUN=1 ;;
	-h | --help)
		echo "usage: bash scripts/restore.sh [--dry-run]"
		echo "  --dry-run  only print the planned changes, change nothing"
		exit 0
		;;
esac

# 日志、路径、端口、镜像探测与软链逻辑都在 scripts/lib/common.sh 里
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

trap 'die "Error on line $LINENO"' ERR
# ──────────────────────────────────────────────────
# Preparation
# ──────────────────────────────────────────────────
section "Preparation"

CONFIG_DIR="$HOME/.config"

# ── 国内镜像 / GitHub 代理（未配置 Clash 时使用）
setup_homebrew_mirror
setup_github_mirror

info "Dotfiles: $DOTFILES_DIR"
info "Config:   $CONFIG_DIR"

mkdir -p "$CONFIG_DIR"
mkdir -p "$HOME"
touch "$HOME/.hushlogin"
# ──────────────────────────────────────────────────
# Config dirs
# ──────────────────────────────────────────────────
section "Config dirs"

for dir in bat btop defi fish ghostty git kaku mihomo npm nvim pip starship tmux uv yazi; do
	link_dir "$DOTFILES_DIR/$dir" "$CONFIG_DIR/$dir" || true
done

# ──────────────────────────────────────────────────
# Config files
# ──────────────────────────────────────────────────
section "Config files"

# 不在 XDG 目录下的配置：直接软链到 home 下的固定路径。
# ~/.ssh 里只管 config，密钥本身不入库（由 setup.sh 生成并进钥匙串）。
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
link_file "$DOTFILES_DIR/ssh/config" "$HOME/.ssh/config" || true

# ── Dry run：软链层的差异已经打印完，剩下的步骤会改动系统状态，跳过 ──
if [[ "$DRY_RUN" -eq 1 ]]; then
	section "Dry run 摘要"
	echo "软链层的差异如上。以下步骤会改动系统状态，dry-run 下不执行："
	echo "    - brew bundle（安装 / 升级依赖）"
	echo "    - mihomo 节点生成与开机自启"
	echo "    - magpie CLI 链接"
	echo "    - Yazi 插件安装"
	echo "    - Kaku shell 集成"
	echo "    - TPM 与 tmux 插件安装"
	echo "    - secrets.fish 模板创建"
	echo "    - 默认 shell 切换（/etc/shells + chsh）"
	echo "    - Fisher 插件安装"
	exit 0
fi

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
# mihomo（节点文件 + 开机自启）
# ──────────────────────────────────────────────────
section "mihomo"

bash "$DOTFILES_DIR/scripts/mihomo-setup.sh" ||
	warn "mihomo setup failed, run it manually: bash scripts/mihomo-setup.sh"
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
TPM_REF="$(tmux_plugin_ref tmux-plugins/tpm || true)"

if [[ -d "$TPM_DIR" ]]; then
	info "TPM already installed, skipping"
else
	if clone_at_ref "$GITHUB_CLONE_BASE/tmux-plugins/tpm" "$TPM_DIR" "$TPM_REF"; then
		info "TPM installed (${TPM_REF:-latest})"
	else
		die "TPM 克隆失败: $GITHUB_CLONE_BASE/tmux-plugins/tpm"
	fi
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
	# Fisher 自身的版本也钉在 fish/fish_plugins 里，装哪版由清单说了算
	FISHER_REF="$(fisher_plugin_ref jorgebucaran/fisher || true)"
	FISHER_REF="${FISHER_REF:-main}"
	if curl --fail --silent --show-error --location "$GITHUB_RAW_BASE/jorgebucaran/fisher/$FISHER_REF/functions/fisher.fish" |
		fish -c 'source && fisher install jorgebucaran/fisher' &>/dev/null &&
		fish -c "functions -q fisher" &>/dev/null; then
		info "Fisher installed (${FISHER_REF})"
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
