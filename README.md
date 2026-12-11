# Workspace

Bootstrap a new Mac or Debian environment with developer tools, shell aliases, and the Starship prompt.

## macOS

Install the Xcode Command Line Tools with `xcode-select --install` if needed. Wait for the installation to finish, clone this repository, and run the setup from the checkout.

```bash
bash setup_mac.sh
```

The script uses Homebrew to install uv, pnpm, Starship, Zsh plugins, and the desktop apps listed in the script. It also enables Dock scroll-to-open and sets Finder to show hidden files, use list view, and search the current folder. Open a new Zsh shell when it finishes.

For a remote Mac or VM, use CLI-only setup. It installs the developer tools and configures Zsh and Starship while skipping desktop apps, fonts, and Dock and Finder settings.

```bash
bash setup_mac.sh --cli-only
```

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

The script uses APT for system packages, including Starship when it is available (Debian 13). Debian 12 uses the [Starship installer](https://starship.rs/guide/#installation). The [uv installer](https://docs.astral.sh/uv/getting-started/installation/#standalone-installer) puts uv and uvx in `~/.local/bin`, and the [pnpm installer](https://pnpm.io/installation#using-a-standalone-script) puts pnpm under `PNPM_HOME`, which defaults to `${XDG_DATA_HOME:-$HOME/.local/share}/pnpm`. Open a new Bash shell when setup finishes.

If you ran an earlier Debian setup that installed Homebrew, rerunning removes the setup's default Linuxbrew startup line. You can remove any custom Linuxbrew initialization you added separately if you no longer use it.

## After setup

- Use `uv python install` to install a Python version when a project needs one. The existing pipx and Pipenv tooling is also available.
- On either platform, use [pnpm's runtime commands](https://pnpm.io/cli/runtime) or your project's pnpm configuration to select Node.js.
- The scripts copy the Git prompt helpers into `~/.jp/workspace` and add that directory to PATH. An existing Starship config, including a symlink, is preserved. A fresh setup copies the bundled config.
- Full macOS setup and Debian setup install the MesloLGS NF fonts. Select **MesloLGS NF** on the machine running your terminal app to display the prompt symbols.

Rerun the same command after correcting a reported error or pulling an update to the helpers. If you used the previous installers, you can remove obsolete pyenv, Poetry, or nvm settings and the old helper symlinks from `~/.local/bin` if you no longer use them.

## First project checkout

1. Confirm the tools are available in the new shell.

   ```bash
   git --version
   uv --version
   pnpm --version
   starship --version
   ```

2. Set your Git commit identity if you haven't already. Use the name and email you want attached to commits. [Git identity setup](https://docs.github.com/en/get-started/git-basics/set-up-git)

   ```bash
   git config --global user.name "Your Name"
   git config --global user.email "you@example.com"
   ```

3. Authenticate to GitHub using your preferred protocol.
   - For HTTPS, install the GitHub CLI, run `gh auth login`, and choose HTTPS and Git credential setup when prompted. [GitHub CLI authentication](https://docs.github.com/en/github-cli/github-cli/authenticating-with-github-cli#authenticating-git-over-https)
   - For SSH, set up your SSH key and add its public key to GitHub. Verify the connection with `ssh -T git@github.com`. [GitHub SSH setup](https://docs.github.com/en/authentication/connecting-to-github-with-ssh)
4. Copy the project's clone URL for your chosen protocol, run `git clone` with that URL, and open the checkout. Follow the project's README to install dependencies, configure any local credentials, and run its tests or start its dev server.

## Tests

Run `python3 tests/test_setup.py` to exercise the installers with temporary homes and stubbed package-manager commands.
