# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi


# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time Oh My Zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="robbyrussell"
ZSH_THEME="powerlevel10k/powerlevel10k"

plugins=(
	git
	zsh-autosuggestions zsh-syntax-highlighting z extract
)

source $ZSH/oh-my-zsh.sh

setopt no_nomatch

alias cls="clear"
alias nv="nvim"
alias nf="neofetch"

# To customize prompt, run `p10k configure` or edit ~o.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# ~/.local/bin 存放用户自装二进制（如 tarball 版 nvim），放在 PATH 最前保证优先于系统版本
export PATH="$HOME/.local/bin:$PATH"

# 本机代理（clash）：git / mason / wget / curl 等都会遵循这些变量。
# 注意：国内镜像（npmmirror、hf-mirror 等）依赖 clash 规则直连，如发现镜像变慢请注释掉。
# 若某台机器代理端口不同，在 ~/.zshrc_local 里重新 export 覆盖即可。
# Termux（Android）没有本机 clash，跳过代理设置。
if [[ ! -d /data/data/com.termux/files/usr && -z "${TERMUX_VERSION:-}" ]]; then
  export http_proxy=http://127.0.0.1:7897
  export https_proxy=http://127.0.0.1:7897
fi

# 加载本机专属配置（不入仓库，各机器各自维护 ~/.zshrc_local）
local_rc="${ZDOTDIR:-$HOME}/.zshrc_local"
[[ ! -f "$local_rc" ]] || source "$local_rc"