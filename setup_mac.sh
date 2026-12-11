#!/bin/bash

set -e
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/setup.sh
source "$script_dir/lib/setup.sh"

usage="Usage: bash ${0##*/} [--cli-only | --help]"
install_desktop=true
if (( $# > 0 )); then
    (( $# == 1 )) || fail "$usage"
    case $1 in
        --cli-only) install_desktop=false ;;
        --help)
            printf '%s\n' "$usage" 'Use --cli-only to skip desktop apps, fonts, and Dock and Finder settings.'
            exit 0
            ;;
        *) fail "$usage" ;;
    esac
fi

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
pipx install pipenv

if "$install_desktop"; then
    "$brew_path" install --cask alt-tab eul rectangle hammerspoon vlc font-hack-nerd-font
    install_fonts "$HOME/Library/Fonts"
fi
install_workspace_files "$script_dir"

if "$install_desktop"; then
    # Scroll up to reveal App Exposé.
    defaults write com.apple.dock scroll-to-open -bool true
    # Show hidden files, use list view, and search the current folder.
    defaults write com.apple.finder AppleShowAllFiles -bool true
    defaults write com.apple.finder FXPreferredViewStyle -string Nlsv
    defaults write com.apple.finder FXDefaultSearchScope -string SCcf
    # If the user has no GUI session, the new preferences apply at next launch.
    killall Dock 2>/dev/null || true
    killall Finder 2>/dev/null || true
fi

rc_file="${ZDOTDIR:-$HOME}/.zshrc"
printf -v brew_init 'eval "$(%q shellenv zsh)"' "$brew_path"
configure_shell "$rc_file" zsh "$brew_init"
append_shell_line "$rc_file" 'alias la="ls -lah --color=auto"'
append_shell_line "$rc_file" 'source "$(brew --prefix)/share/zsh-autosuggestions/zsh-autosuggestions.zsh"'
append_shell_line "$rc_file" 'source "$(brew --prefix)/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"'
printf 'Setup complete. Open a new Zsh shell to load the configuration.\n'
