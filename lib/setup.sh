# shellcheck shell=bash
# Shared by the macOS and Debian entry points.
set -Eeuo pipefail

setup_error() {
    printf 'Setup failed at %s:%s (exit %s): %s\n' "$2" "$3" "$1" "$4" >&2
}
trap 'setup_error "$?" "${BASH_SOURCE[0]}" "$LINENO" "$BASH_COMMAND"' ERR

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

make_staging_dir() {
    staging_dir=$(mktemp -d)
    trap 'rm -rf -- "$staging_dir"' EXIT
}

download() {
    curl --fail --silent --show-error --location --output "$2" "$1"
}

setup_homebrew() {
    local default_brew=$1 shell_env
    if ! brew_path=$(type -P brew); then
        if [[ ! -x $default_brew ]]; then
            download 'https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh' "$staging_dir/install-homebrew.sh"
            /bin/bash "$staging_dir/install-homebrew.sh"
        fi
        [[ -x $default_brew ]] || fail "Homebrew is unavailable at $default_brew. Add brew to PATH and rerun setup."
        brew_path=$default_brew
    fi
    if [[ $brew_path != /* ]]; then
        brew_path="$(pwd -P)/$brew_path"
    fi

    shell_env=$("$brew_path" shellenv bash)
    eval "$shell_env"
    export HOMEBREW_NO_INSTALL_UPGRADE=1
}

install_fonts() {
    local font_dir=$1 variant font url
    local font_base='https://raw.githubusercontent.com/romkatv/dotfiles-public/master/.local/share/fonts/NerdFonts'
    mkdir -p "$font_dir"
    for variant in Regular Bold Italic 'Bold Italic'; do
        font="MesloLGS NF $variant.ttf"
        if [[ ! -e $font_dir/$font && ! -L $font_dir/$font ]]; then
            url="$font_base/${font// /%20}"
            download "$url" "$staging_dir/$font"
            mv -n "$staging_dir/$font" "$font_dir/$font"
        fi
    done
}

install_workspace_files() {
    local source_dir=$1 helper target
    local helper_dir="$HOME/.jp/workspace"
    local config="${STARSHIP_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/starship.toml}"

    mkdir -p "$helper_dir"
    for helper in "$source_dir"/bin/*; do
        target="$helper_dir/${helper##*/}"
        [[ ! -d $target ]] || fail "Cannot install $target because it is a directory."
        install -m 0755 "$helper" "$target"
    done

    mkdir -p "$(dirname -- "$config")"
    if [[ ! -e $config && ! -L $config ]]; then
        (set -o noclobber; cat "$source_dir/starship.toml" > "$config")
    fi
}

append_shell_line() {
    local rc_file=$1 line=$2
    if [[ -f $rc_file ]]; then
        if grep -Fqx -- "$line" "$rc_file"; then
            return
        fi
        # A user-edited rc file may lack a final newline.
        if [[ -n $(tail -c 1 "$rc_file") ]]; then
            printf '\n' >> "$rc_file"
        fi
    fi
    printf '%s\n' "$line" >> "$rc_file"
}

configure_shell_path() {
    local rc_file=$1 shell=$2 brew_init
    mkdir -p "$(dirname -- "$rc_file")"
    printf -v brew_init 'eval "$(%q shellenv %s)"' "$brew_path" "$shell"
    append_shell_line "$rc_file" 'export PATH="$HOME/.local/bin:$PATH"'
    append_shell_line "$rc_file" "$brew_init"
    append_shell_line "$rc_file" 'export PATH="$HOME/.jp/workspace:$PATH"'
}

configure_shell() {
    local rc_file=$1 shell=$2
    configure_shell_path "$rc_file" "$shell"
    append_shell_line "$rc_file" 'alias ls="ls --color=auto"'
    append_shell_line "$rc_file" 'alias dc="docker compose"'
    append_shell_line "$rc_file" 'export VIRTUAL_ENV_DISABLE_PROMPT=1'
    append_shell_line "$rc_file" "eval \"\$(starship init $shell)\""
}
