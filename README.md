# Workspace

Bootstrap a new Mac or Debian environment with developer tools, shell aliases, and the Starship prompt.

## macOS

Install the Xcode Command Line Tools with `xcode-select --install` if needed. Wait for the installation to finish, clone this repository, and run the setup from the checkout.

```bash
bash setup_mac.sh
```

The script uses Homebrew to install uv, pnpm, Starship, Zsh plugins, and the desktop apps listed in the script. It also enables Dock scroll-to-open and sets Finder to show hidden files, use list view, and search the current folder. Open a new Zsh shell when it finishes.

The script can find Homebrew on PATH or at the standard prefix for the Mac's architecture. Check Homebrew's [macOS requirements](https://docs.brew.sh/Installation#macos-requirements) for your machine.

## Debian

Use Debian 12 or 13 with Bash and a non-root account that can run `sudo`. Install Git first if needed so you can clone this repository.

```bash
sudo apt-get update
sudo apt-get install -y git
```

Then run the setup from the checkout.

```bash
bash setup_debian.sh
```

The script installs the required APT packages and uses Homebrew for uv and Starship. To install Homebrew on a fresh system, follow its prompts and allow it to set up its standard Linux prefix. It requires a [Homebrew-compatible Linux environment](https://docs.brew.sh/Homebrew-on-Linux#requirements). Open a new Bash shell when setup finishes.

## After setup

- Use `uv python install` to install a Python version when a project needs one. The existing pipx and Pipenv tooling is also available.
- On macOS, use [pnpm's runtime commands](https://pnpm.io/cli/runtime) or your project's pnpm configuration to select Node.js.
- The scripts copy the Git prompt helpers into `~/.jp/workspace` and add that directory to PATH. An existing Starship config, including a symlink, is preserved. A fresh setup copies the bundled config.
- Both scripts install the MesloLGS NF fonts. Select **MesloLGS NF** in your terminal settings to display the prompt symbols.

Rerun the same command after correcting a reported error or pulling an update to the helpers. If you used the previous installers, you can remove obsolete pyenv, Poetry, or nvm settings and the old helper symlinks from `~/.local/bin` if you no longer use them.

## Tests

Run `python3 tests/test_setup.py` to exercise the installers with temporary homes and stubbed package-manager commands.
