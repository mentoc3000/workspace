#!/bin/bash

set -e
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/setup.sh
source "$script_dir/lib/setup.sh"

[[ $(uname -s) == Linux ]] && command -v apt-get >/dev/null ||
    fail 'Run this script on Debian or an APT-based Linux distribution.'
command -v sudo >/dev/null || fail 'Install sudo and use an account that can run sudo.'
make_staging_dir

sudo apt-get update
sudo apt-get install -y build-essential ca-certificates curl file fontconfig git pipx procps unzip vim wget

setup_homebrew /home/linuxbrew/.linuxbrew/bin/brew
"$brew_path" install uv pnpm starship
pipx install pipenv

install_fonts "${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
fc-cache -f

install_workspace_files "$script_dir"
configure_shell "$HOME/.bashrc" bash

# Debian's default .profile adds ~/.local/bin after sourcing .bashrc.
login_profile="$HOME/.profile"
for candidate in "$HOME/.bash_profile" "$HOME/.bash_login"; do
    if [[ -f $candidate && -r $candidate ]]; then
        login_profile=$candidate
        break
    fi
done
configure_shell_path "$login_profile" bash
printf 'Setup complete. Open a new Bash shell to load the configuration.\n'
