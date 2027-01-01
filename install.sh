#!/usr/bin/env bash
# Dotfiles 安装脚本：安装必要软件，然后用 stow 链接配置。
# 用法: ./install.sh [包名...]
#   不带参数安装全部；只安装部分包时传入包名，例如:
#     ./install.sh zsh nvim fonts
# 国内网络可先导出镜像:
#   export GIT_MIRROR=https://gitee.com        # git clone 走镜像前缀
#   export GH_PROXY=https://gh-proxy.com       # GitHub release 下载走镜像前缀
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

# ---------- 工具函数 ----------

info() { printf '\e[1;34m==>\e[0m %s\n' "$*"; }
warn() { printf '\e[1;33m警告:\e[0m %s\n' "$*"; }

ARCH="$(uname -m)"
IS_TERMUX=0
if [[ -n "${TERMUX_VERSION:-}" || "${PREFIX:-}" == *com.termux* || -d /data/data/com.termux/files/usr ]]; then
    IS_TERMUX=1
fi

# ---------- 0. 选择要安装的包 ----------

ALL_PKGS=(zsh npm fcitx5 btop nvim ghostty wezterm fonts)
SELECTED=("$@")
if ((${#SELECTED[@]} == 0)); then
    SELECTED=("${ALL_PKGS[@]}")
else
    for p in "${SELECTED[@]}"; do
        if [[ ! -d "$DOTFILES_DIR/$p" ]]; then
            warn "未知的包: $p（可选: ${ALL_PKGS[*]}）"
            exit 1
        fi
    done
    mapfile -t SELECTED < <(printf '%s\n' "${SELECTED[@]}" | sort -u)
fi

has_pkg() {
    local p
    for p in "${SELECTED[@]}"; do
        [[ "$p" == "$1" ]] && return 0
    done
    return 1
}

git_url() {
    # git_url <user/repo> — 可选地套上镜像前缀
    if [[ -n "${GIT_MIRROR:-}" ]]; then
        echo "$GIT_MIRROR/$1.git"
    else
        echo "https://github.com/$1.git"
    fi
}

clone_if_missing() {
    # clone_if_missing <user/repo> <目标目录>
    local url dest="$2"
    if [[ -d "$dest" ]]; then
        info "已存在，跳过克隆: $dest"
        return
    fi
    url="$(git_url "$1")"
    info "克隆 $url -> $dest"
    git clone --depth=1 "$url" "$dest"
}

# ---------- 1. 系统包 ----------

pkg_installed() {
    # 检查系统包是否已安装；包名与可执行文件不同名的在此映射
    case "$1" in
        fd-find|fd)                     command -v fd >/dev/null || command -v fdfind >/dev/null ;;
        ripgrep)                        command -v rg >/dev/null ;;
        neovim)                         command -v nvim >/dev/null ;;
        nodejs)                         command -v node >/dev/null ;;
        python)                         command -v python >/dev/null || command -v python3 >/dev/null ;;
        python-pip|python3-pip)         command -v pip3 >/dev/null || command -v pip >/dev/null ;;
        python3-venv)                   dpkg-query -W -f='${Status}' python3-venv 2>/dev/null | grep -q "install ok installed" ;;
        fcitx5-rime)                    compgen -G '/usr/lib/*/fcitx5/librime.so' >/dev/null ;;
        fontconfig|fontconfig-utils)    command -v fc-cache >/dev/null ;;
        *)                              command -v "$1" >/dev/null ;;
    esac
}

collect_deps() {
    # collect_deps <apt|termux|dnf|pacman> — 输出选中包所需的系统包（去重）
    local mgr="$1" p
    local deps=(git stow curl)
    for p in "${SELECTED[@]}"; do
        case "$p" in
            zsh) deps+=(zsh) ;;
            npm) deps+=(npm) ;;
            btop)
                if [[ "$mgr" != termux ]]; then deps+=(btop); fi ;;
            fcitx5)
                if [[ "$mgr" != termux ]]; then deps+=(fcitx5 fcitx5-rime); fi ;;
            fonts)
                if [[ "$mgr" == termux ]]; then deps+=(fontconfig-utils); else deps+=(fontconfig); fi ;;
            nvim)
                case "$mgr" in
                    termux) deps+=(neovim ripgrep fd fzf nodejs npm python python-pip) ;;
                    pacman) deps+=(ripgrep fd fzf npm python python-pip) ;;
                    *)      deps+=(ripgrep fd-find fzf npm python3-venv python3-pip) ;;
                esac ;;
        esac
    done
    printf '%s\n' "${deps[@]}" | sort -u
}

info "检查系统依赖..."
if (( IS_TERMUX )); then
    PKG_MGR=termux
elif command -v apt-get >/dev/null; then
    PKG_MGR=apt
elif command -v dnf >/dev/null; then
    PKG_MGR=dnf
elif command -v pacman >/dev/null; then
    PKG_MGR=pacman
else
    PKG_MGR=none
fi

if [[ "$PKG_MGR" == none ]]; then
    warn "未识别的包管理器，请手动安装: $(collect_deps apt | tr '\n' ' ')"
else
    MISSING=()
    while read -r p; do
        pkg_installed "$p" || MISSING+=("$p")
    done < <(collect_deps "$PKG_MGR")
    if ((${#MISSING[@]})); then
        info "安装缺失的包: ${MISSING[*]}"
        case "$PKG_MGR" in
            termux) apt-get update && apt-get install -y "${MISSING[@]}" ;;
            apt)    sudo apt-get update && sudo apt-get install -y "${MISSING[@]}" ;;
            dnf)    sudo dnf install -y "${MISSING[@]}" ;;
            pacman) sudo pacman -S --needed "${MISSING[@]}" ;;
        esac
    else
        info "系统依赖齐全，跳过安装"
    fi
fi

# fd-find 在 apt 上提供 fdfind，做个 fd 别名供 nvim 等工具使用
if command -v fdfind >/dev/null && ! command -v fd >/dev/null; then
    mkdir -p "$HOME/.local/bin"
    ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
    info "已创建 ~/.local/bin/fd -> fdfind"
fi

# ---------- 1.5 fcitx5 输入法环境 ----------

if has_pkg fcitx5 && command -v fcitx5 >/dev/null; then
    # 会话级输入法环境变量写入 /etc/environment（GUI 应用也需要，仅 zshrc 不够）
    if [[ -f /etc/environment ]]; then
        for kv in "GTK_IM_MODULE=fcitx5" "QT_IM_MODULE=fcitx5" "XMODIFIERS=@im=fcitx5" \
                  "SDL_IM_MODULE=fcitx5" "GLFW_IM_MODULE=fcitx5"; do
            key="${kv%%=*}"
            grep -q "^${key}=" /etc/environment || echo "$kv" | sudo tee -a /etc/environment >/dev/null
        done
    fi
    # 用户级默认输入法框架（写入 ~/.xinputrc，免 sudo）
    if command -v im-config >/dev/null && ! grep -q fcitx5 "$HOME/.xinputrc" 2>/dev/null; then
        im-config -n fcitx5
    fi
fi

# ---------- 2. Oh My Zsh 及插件 ----------

if has_pkg zsh; then
    clone_if_missing ohmyzsh/ohmyzsh "$HOME/.oh-my-zsh"
    clone_if_missing romkatv/powerlevel10k "$ZSH_CUSTOM/themes/powerlevel10k"
    clone_if_missing zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
    clone_if_missing zsh-users/zsh-syntax-highlighting "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
fi

# ---------- 3. Neovim（tarball 安装 v0.13） ----------

if has_pkg nvim; then
    NVIM_WANT="0.13"   # 所需最低版本
    NVIM_TAR_VER="0.13.0"

    nvim_version_ok() {
        command -v nvim >/dev/null || return 1
        local v
        v="$(nvim --version | head -1 | grep -oE '[0-9]+\.[0-9]+')"
        # 已装版本 >= 0.13 时，0.13 会排在 sort -V 结果首位
        [[ "$(printf '%s\n' "$NVIM_WANT" "$v" | sort -V | head -1)" == "$NVIM_WANT" ]]
    }

    if nvim_version_ok; then
        info "nvim 已满足 >= $NVIM_WANT"
    elif (( IS_TERMUX )); then
        warn "当前 nvim 版本低于 $NVIM_WANT；Termux 无法使用官方 glibc tarball，请用 pkg 安装 neovim-nightly"
    else
        case "$ARCH" in
            x86_64|amd64)  nvim_arch="x86_64" ;;
            aarch64|arm64) nvim_arch="arm64" ;;
            *)             nvim_arch="" ;;
        esac
        if [[ -z "$nvim_arch" ]]; then
            warn "不支持的架构: $ARCH，无法下载 nvim tarball"
        else
            if command -v nvim >/dev/null; then
                warn "当前 nvim 版本低于 $NVIM_WANT，改用 tarball 安装"
            else
                info "未找到 nvim，改用 tarball 安装"
            fi

            url="https://github.com/neovim/neovim/releases/download/v$NVIM_TAR_VER/nvim-linux-$nvim_arch.tar.gz"
            [[ -n "${GH_PROXY:-}" ]] && url="$GH_PROXY/$url"

            dest="$HOME/.local/opt/nvim-$NVIM_TAR_VER"
            info "下载 $url"
            mkdir -p "$dest" "$HOME/.local/bin"
            curl -fL "$url" | tar -xz --strip-components=1 -C "$dest"
            ln -sf "$dest/bin/nvim" "$HOME/.local/bin/nvim"
            info "已安装 nvim v$NVIM_TAR_VER -> $dest (~/.local/bin/nvim)"
        fi
    fi
fi

# ---------- 4. stow 链接配置 ----------

# 每个包在 $HOME 下的目标路径
pkg_targets() {
    case "$1" in
        zsh)    echo ".zshrc" ".p10k.zsh" ;;
        npm)    echo ".npmrc" ;;
        fcitx5) echo ".config/fcitx5" ".local/share/fcitx5/themes" ".local/share/fcitx5/rime" ;;
        ghostty) echo ".config/ghostty" ".local/bin/ghostty" ".local/share/applications/ghostty.desktop" ".local/share/icons/hicolor/256x256/apps/ghostty.png" ;;
        wezterm) echo ".config/wezterm" ;;
        fonts)  echo ".local/share/fonts/MaxTensorMonoNF-Regular.ttf" ;;
        *)      echo ".config/$1" ;;
    esac
}

# ---------- 3.5 Ghostty AppImage ----------

if has_pkg ghostty; then
    GHOSTTY_VER="1.4.0"
    GHOSTTY_BIN="$HOME/.local/bin/Ghostty.AppImage"
    if (( IS_TERMUX )); then
        info "Termux 无法运行 AppImage，跳过 Ghostty 安装（配置仍会链接）"
    else
        case "$ARCH" in
            x86_64|amd64)  ghostty_arch="x86_64" ;;
            aarch64|arm64) ghostty_arch="aarch64" ;;
            *)             ghostty_arch="" ;;
        esac
        if [[ -z "$ghostty_arch" ]]; then
            warn "不支持的架构: $ARCH，跳过 Ghostty AppImage"
        elif [[ -f "$GHOSTTY_BIN" ]]; then
            info "Ghostty AppImage 已存在，跳过下载"
        else
            url="https://github.com/pkgforge-dev/ghostty-appimage/releases/download/v$GHOSTTY_VER/Ghostty-$GHOSTTY_VER-$ghostty_arch.AppImage"
            [[ -n "${GH_PROXY:-}" ]] && url="$GH_PROXY/$url"
            info "下载 Ghostty v$GHOSTTY_VER AppImage ($ghostty_arch，约 47M)..."
            mkdir -p "$HOME/.local/bin"
            curl -fL --connect-timeout 15 "$url" -o "$GHOSTTY_BIN" && chmod +x "$GHOSTTY_BIN" \
                && info "已安装 $GHOSTTY_BIN" || warn "Ghostty 下载失败，可手动下载放到 $GHOSTTY_BIN"
        fi
    fi
fi

# ---------- 3.6 WezTerm ----------

if has_pkg wezterm; then
    if command -v wezterm >/dev/null; then
        info "wezterm 已安装，跳过"
    elif (( IS_TERMUX )); then
        info "Termux 没有 wezterm 包，跳过安装（配置仍会链接）"
    elif command -v apt-get >/dev/null; then
        # 官方 APT 源 apt.fury.io 不稳定，改为直接下载 GitHub 上的 nightly .deb
        os_id="$(. /etc/os-release && echo "${ID:-}")"
        os_ver="$(. /etc/os-release && echo "${VERSION_ID:-}")"
        case "$os_id:$os_ver" in
            ubuntu:24.*) deb_asset="wezterm-nightly.Ubuntu24.04.deb" ;;
            ubuntu:22.*) deb_asset="wezterm-nightly.Ubuntu22.04.deb" ;;
            debian:*)    deb_asset="wezterm-nightly.Debian12.deb" ;;
            *)           deb_asset="wezterm-nightly.Ubuntu22.04.deb" ;;
        esac
        [[ "$(dpkg --print-architecture)" == "arm64" ]] && deb_asset="${deb_asset%.deb}.arm64.deb"
        url="https://github.com/wezterm/wezterm/releases/download/nightly/$deb_asset"
        [[ -n "${GH_PROXY:-}" ]] && url="$GH_PROXY/$url"
        tmpdeb="$(mktemp --suffix=.deb)"
        info "下载 wezterm nightly ($deb_asset)..."
        if curl -fL --connect-timeout 15 "$url" -o "$tmpdeb"; then
            if sudo apt-get install -y "$tmpdeb"; then
                info "已安装 wezterm-nightly"
                rm -f "$tmpdeb"
            else
                warn "wezterm 安装失败，deb 保留在 $tmpdeb，可手动执行: sudo apt install $tmpdeb"
            fi
        else
            warn "wezterm 下载失败"
            rm -f "$tmpdeb"
        fi
    elif command -v dnf >/dev/null; then
        sudo dnf install -y wezterm
    elif command -v pacman >/dev/null; then
        sudo pacman -S --needed wezterm
    else
        warn "未识别的包管理器，请手动安装 wezterm"
    fi
fi

# ---------- 4. rime-ice 子模块 ----------

if has_pkg fcitx5 && [[ -f "$DOTFILES_DIR/.gitmodules" ]]; then
    info "初始化 rime-ice 子模块..."
    if [[ -n "${GIT_MIRROR:-}" ]]; then
        git -C "$DOTFILES_DIR" -c "url.${GIT_MIRROR}/.insteadOf=https://github.com/" \
            submodule update --init --depth 1
    else
        git -C "$DOTFILES_DIR" submodule update --init --depth 1
    fi
fi

# ---------- 5. stow 链接配置 ----------
for pkg in "${SELECTED[@]}"; do
    # 目标已存在且不是软链接 => 处理冲突
    conflict=0
    for t in $(pkg_targets "$pkg"); do
        if [[ -e "$HOME/$t" && ! -L "$HOME/$t" ]]; then
            # fcitx5 的配置和数据目录是程序自动生成的；fonts 包针对具体字体文件；
            # wezterm 配置直接以仓库为准；旧版本自动挪开备份；其余冲突一律跳过让用户决定
            if [[ "$pkg" == "fcitx5" || "$pkg" == "fonts" || "$pkg" == "wezterm" ]]; then
                BACKUP="$HOME/$t.bak.$(date +%Y%m%d%H%M%S)"
                info "$pkg: 已存在的 $t 备份到 $BACKUP（如有个人的输入法/主题设置可从中拷回）"
                mv "$HOME/$t" "$BACKUP"
            else
                warn "$pkg: 目标 $HOME/$t 已存在且不是软链接，跳过（如需覆盖请先手动备份删除）"
                conflict=1
                break
            fi
        fi
    done
    ((conflict)) && continue

    # 预创建目标的父目录，防止 stow 把整个目录折叠成软链接
    # （折叠后冲突检查 -L 会误判，且 install.sh 的 mv 会破坏仓库工作区）
    for t in $(pkg_targets "$pkg"); do
        mkdir -p "$HOME/$(dirname "$t")"
    done

    stow -d "$DOTFILES_DIR" -t "$HOME" "$pkg"
    info "已链接: $pkg"

    # 字体部署后刷新 fontconfig 缓存，避免旧缓存导致字体回退
    if [[ "$pkg" == "fonts" ]] && command -v fc-cache >/dev/null; then
        fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
    fi
done

# ---------- 6. 默认 shell ----------

if has_pkg zsh && [[ "$SHELL" != */zsh ]]; then
    info "当前默认 shell 不是 zsh，尝试切换..."
    chsh -s "$(command -v zsh)" || warn "chsh 失败，可稍后手动执行: chsh -s $(command -v zsh)"
fi

# ---------- 完成 ----------

info "全部完成！重新打开终端即可生效。"
if has_pkg zsh; then
    info "提示: p10k 需要终端使用 Nerd Font，若图标乱码请安装 Nerd Font 并运行 'p10k configure'"
fi
