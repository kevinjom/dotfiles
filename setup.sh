#!/bin/bash

set -euo pipefail

log() {
  echo "------- $1 -------"
  echo ""
}

WD="$(cd "$(dirname "$0")" && pwd -P)"
DOT_FILE_DIR="$WD/dots"
BREW_DIR="$WD/brew"
GEMS_DIR="$WD/gems"

ensure_brew() {
  if command -v brew >/dev/null 2>&1; then
    return
  fi

  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    log "installing Homebrew"
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [[ -x /opt/homebrew/bin/brew ]]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [[ -x /usr/local/bin/brew ]]; then
      eval "$(/usr/local/bin/brew shellenv)"
    else
      echo "Homebrew installed but brew is not on PATH." >&2
      exit 1
    fi
  fi
}

link_dotfiles() {
  local src rel dest
  while IFS= read -r -d '' src; do
    rel="${src#"$DOT_FILE_DIR"/}"
    dest="$HOME/.$rel"
    mkdir -p "$(dirname "$dest")"
    ln -sfn "$src" "$dest"
  done < <(find "$DOT_FILE_DIR" -type f -print0)
}

link_ghostty_config() {
  local src="$DOT_FILE_DIR/config/ghostty/config.ghostty"
  local dest="$HOME/.config/ghostty/config.ghostty"
  mkdir -p "$(dirname "$dest")"
  ln -sfn "$src" "$dest"
}

ensure_brew

log "installing brew formulas"
brew bundle --file="$BREW_DIR/Brewfile" || echo "brew bundle reported failures; continuing"

log "installing Oh My Zsh"
if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
fi

log "installing fzf shell integration"
fzf_install="$(brew --prefix)/opt/fzf/install"
if [[ -x "$fzf_install" ]]; then
  "$fzf_install" --key-bindings --completion --no-update-rc --no-bash --no-fish
fi

log "installing ruby gems"
if [[ ! -x "$(brew --prefix)/opt/ruby/bin/ruby" ]]; then
  brew install ruby
fi
export PATH="$(brew --prefix)/opt/ruby/bin:$PATH"
gem install bundler --no-document
(
  cd "$GEMS_DIR"
  bundle install
)

if ! command -v npm >/dev/null 2>&1; then
  log "installing node"
  brew install node
fi

log "installing npm packages"
npm install -g pure-prompt

mkdir -p "$HOME/.nvm"
[[ -e "$HOME/.gitconfig.local" ]] || touch "$HOME/.gitconfig.local"
mkdir -p "$HOME/.git-templates"

log "applying dotfiles"
link_dotfiles
link_ghostty_config

log "installing zsh plugins"
if [[ -f "$(brew --prefix)/opt/zplug/init.zsh" ]]; then
  zsh -c '
    export ZPLUG_HOME="$(brew --prefix)/opt/zplug"
    source "$ZPLUG_HOME/init.zsh"
    zplug "zsh-users/zsh-syntax-highlighting", defer:2
    zplug "zsh-users/zsh-autosuggestions"
    zplug install
  '
fi

log "installing vim plugins"
if [[ ! -f "$HOME/.vim/autoload/plug.vim" ]]; then
  curl -fLo "$HOME/.vim/autoload/plug.vim" --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
fi
vim -es +PlugInstall +qa || echo "vim plugin install did not finish cleanly; open vim and run :PlugInstall"

if [[ "${SHELL:-}" != *zsh ]]; then
  echo "This setup links ~/.zshrc, but the login shell is ${SHELL:-unknown}."
  echo "Switch the account shell to zsh if new terminals should use it."
fi

log "done"
