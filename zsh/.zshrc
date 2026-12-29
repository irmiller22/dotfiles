export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="agnoster"

zstyle ':completion:*' completer _complete _ignored _files _expand_alias

plugins=(git shrink-path zsh-autosuggestions)

fpath+=${ZSH_CUSTOM:-${ZSH:-~/.oh-my-zsh}/custom}/plugins/zsh-completions/src
source $ZSH/oh-my-zsh.sh

source ~/.profile

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

# Supply-chain hygiene (LAT-28): only install npm/PyPI packages older than 7 days.
# To bypass for one command: NPM_CONFIG_BEFORE= npm install foo
if [[ "$OSTYPE" == darwin* ]]; then
  export NPM_CONFIG_BEFORE=$(date -v-7d +%Y-%m-%d)
  alias uv-safe='uv pip install --exclude-newer=$(date -v-7d +%Y-%m-%d)'
fi
# Run `brew update` (or `dot update`) manually when fresh formulae are wanted.
export HOMEBREW_NO_AUTO_UPDATE=1

# Alephic tooling (ax, pnpm, fnm): managed by `ax doctor`; present only on machines that ran it.
[ -f "$HOME/.alephix/.zshrc" ] && source "$HOME/.alephix/.zshrc"
