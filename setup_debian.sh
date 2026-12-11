#!/bin/bash

set -e
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/setup.sh
source "$script_dir/lib/setup.sh"

remove_legacy_brew_init() {
    local rc_file=$1
    local legacy_line='eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv bash)"'
    if [[ -f $rc_file ]] && grep -Fxq -- "$legacy_line" "$rc_file"; then
        grep -Fxv -- "$legacy_line" "$rc_file" > "$staging_dir/migrated-rc" || [[ $? == 1 ]]
        cat "$staging_dir/migrated-rc" > "$rc_file"
    fi
}

[[ $(uname -s) == Linux ]] && command -v apt-get >/dev/null ||
    fail 'Run this script on Debian or an APT-based Linux distribution.'
command -v sudo >/dev/null || fail 'Install sudo and use an account that can run sudo.'
make_staging_dir

sudo apt-get update
apt_packages=(build-essential ca-certificates curl file fontconfig git pipx procps unzip vim wget)
starship_from_apt=false
if apt-cache show --no-all-versions starship >/dev/null 2>&1; then
    apt_packages+=(starship)
    starship_from_apt=true
fi
sudo apt-get install -y "${apt_packages[@]}"

user_bin="$HOME/.local/bin"
pnpm_home="${PNPM_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/pnpm}"
mkdir -p "$user_bin"

if [[ ! -x $user_bin/uv || ! -x $user_bin/uvx ]]; then
    download 'https://astral.sh/uv/install.sh' "$staging_dir/install-uv.sh"
    UV_INSTALL_DIR="$user_bin" UV_NO_MODIFY_PATH=1 /bin/sh "$staging_dir/install-uv.sh"
fi
if [[ ! -x $pnpm_home/bin/pnpm ]]; then
    download 'https://get.pnpm.io/install.sh' "$staging_dir/install-pnpm.sh"
    PNPM_HOME="$pnpm_home" PNPM_NO_MODIFY_PATH=1 /bin/sh "$staging_dir/install-pnpm.sh"
fi
if ! "$starship_from_apt" && [[ ! -x $user_bin/starship ]]; then
    download 'https://starship.rs/install.sh' "$staging_dir/install-starship.sh"
    /bin/sh "$staging_dir/install-starship.sh" --yes --bin-dir "$user_bin"
fi

pipx install pipenv

install_fonts "${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
fc-cache -f

install_workspace_files "$script_dir"
login_profile="$HOME/.profile"
for candidate in "$HOME/.bash_profile" "$HOME/.bash_login"; do
    if [[ -f $candidate && -r $candidate ]]; then
        login_profile=$candidate
        break
    fi
done

# Replace the old installer's default Linuxbrew initialization in both startup files.
remove_legacy_brew_init "$HOME/.bashrc"
remove_legacy_brew_init "$login_profile"
printf -v pnpm_init 'export PNPM_HOME=%q' "$pnpm_home"
pnpm_path='export PATH="$PNPM_HOME/bin:$PATH"'
configure_shell "$HOME/.bashrc" bash "$pnpm_init" "$pnpm_path"
# Debian's default .profile adds ~/.local/bin after sourcing .bashrc.
configure_shell_path "$login_profile" "$pnpm_init" "$pnpm_path"
printf 'Setup complete. Open a new Bash shell to load the configuration.\n'
