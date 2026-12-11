#!/bin/bash

set -e
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/setup.sh
source "$script_dir/lib/setup.sh"

[[ $(uname -s) == Darwin ]] || fail 'Run this script on macOS.'
xcode-select -p >/dev/null 2>&1 ||
    fail 'Run xcode-select --install and rerun setup after the Command Line Tools finish installing.'
make_staging_dir

case $(uname -m) in
    arm64) setup_homebrew /opt/homebrew/bin/brew ;;
    x86_64) setup_homebrew /usr/local/bin/brew ;;
    *) fail 'Unsupported Mac architecture.' ;;
esac

"$brew_path" install bzip2 ffmpeg readline sqlite3 python-tk neovim \
    zsh-syntax-highlighting zsh-autosuggestions pipx wget uv pnpm starship
"$brew_path" install --cask alt-tab eul rectangle hammerspoon vlc font-hack-nerd-font
pipx install pipenv

install_fonts "$HOME/Library/Fonts"
install_workspace_files "$script_dir"

# Scroll up to reveal App Exposé.
defaults write com.apple.dock scroll-to-open -bool true
# Show hidden files, use list view, and search the current folder.
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write com.apple.finder FXPreferredViewStyle -string Nlsv
defaults write com.apple.finder FXDefaultSearchScope -string SCcf
# If the user has no GUI session, the new preferences apply at next launch.
killall Dock 2>/dev/null || true
killall Finder 2>/dev/null || true

rc_file="${ZDOTDIR:-$HOME}/.zshrc"
configure_shell "$rc_file" zsh
append_shell_line "$rc_file" 'alias la="ls -lah --color=auto"'
append_shell_line "$rc_file" 'source "$(brew --prefix)/share/zsh-autosuggestions/zsh-autosuggestions.zsh"'
append_shell_line "$rc_file" 'source "$(brew --prefix)/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"'
printf 'Setup complete. Open a new Zsh shell to load the configuration.\n'
