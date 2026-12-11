import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]
STUB = r'''#!/bin/bash
set -eu
name=$(/usr/bin/basename "$0")
printf '%s %s\n' "$name" "$*" >> "$HOME/commands"
case "$name" in
    uname)
        case "$1" in
            -s) printf '%s\n' "$TEST_OS" ;;
            -m) printf '%s\n' arm64 ;;
        esac
        ;;
    apt-cache) test "$*" = "show --no-all-versions starship" && test "${APT_STARSHIP:-}" = 1 ;;
    sudo) test "${FAIL_APT:-}" != "$2" ;;
    brew)
        case "$1" in
            shellenv) printf 'export PATH=%q:"$PATH"\n' "${0%/*}" ;;
            --prefix) printf '%s\n' "${0%/*}" ;;
            install)
                test "${FAIL_BREW:-}" != 1
                [[ ${FAIL_BREW:-} != cask || $2 != --cask ]]
                ;;
        esac
        ;;
    curl)
        url=${@: -1}
        while [[ "$1" != --output && "$1" != -o ]]; do shift; done
        case "$url" in
            https://astral.sh/uv/install.sh)
                cat > "$2" <<'UV'
test "$UV_NO_MODIFY_PATH" = 1 || exit 1
cp "$(command -v uv)" "$UV_INSTALL_DIR/uv"
cp "$(command -v uv)" "$UV_INSTALL_DIR/uvx"
UV
                ;;
            https://get.pnpm.io/install.sh)
                cat > "$2" <<'PNPM'
test "$PNPM_NO_MODIFY_PATH" = 1 || exit 1
mkdir -p "$PNPM_HOME/bin"
cp "$(command -v pnpm)" "$PNPM_HOME/bin/pnpm"
PNPM
                ;;
            https://starship.rs/install.sh)
                cat > "$2" <<'STARSHIP'
test "$1 $2" = "--yes --bin-dir" || exit 1
cp "$(command -v starship)" "$3/starship"
STARSHIP
                ;;
            *) printf 'font\n' > "$2" ;;
        esac
        ;;
esac
'''


class SetupTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        self.home = root / "test home"
        self.home.mkdir()
        self.repo = root / "test checkout"
        self.repo.mkdir()
        for name in ("setup_mac.sh", "setup_debian.sh", "starship.toml"):
            shutil.copyfile(REPO / name, self.repo / name)
        shutil.copytree(REPO / "bin", self.repo / "bin")
        if (REPO / "lib").exists():
            shutil.copytree(REPO / "lib", self.repo / "lib")

        self.tools = root / "stub tools"
        self.tools.mkdir()
        for name in (
            "apt-cache", "apt-get", "brew", "curl", "defaults", "fc-cache", "killall",
            "pipx", "pnpm", "starship", "sudo", "uname", "uv", "wget", "xcode-select",
        ):
            target = self.tools / name
            target.write_text(STUB)
            target.chmod(0o755)
        for name in (
            "basename", "bash", "cat", "chmod", "cp", "dirname", "grep",
            "install", "ln", "mkdir", "mktemp", "mv", "rm", "sh", "tail", "touch",
        ):
            (self.tools / name).symlink_to(shutil.which(name))

    def run_setup(self, platform, *args, **overrides):
        script = {"Darwin": "setup_mac.sh", "Linux": "setup_debian.sh"}[platform]
        env = {
            "HOME": str(self.home),
            "PATH": str(self.tools),
            "TEST_OS": platform,
            **overrides,
        }
        return subprocess.run(
            ["/bin/bash", str(self.repo / script), *args], cwd=self.home, env=env,
            capture_output=True, text=True, timeout=15,
        )

    def assert_success(self, result):
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def assert_helpers_installed(self):
        for source in (REPO / "bin").iterdir():
            target = self.home / ".jp" / "workspace" / source.name
            self.assertFalse(target.is_symlink())
            self.assertTrue(os.access(target, os.X_OK), target)
            self.assertEqual(target.read_bytes(), source.read_bytes())

    def test_debian_apt_failure_stops_setup(self):
        result = self.run_setup("Linux", FAIL_APT="install")
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("brew ", (self.home / "commands").read_text())
        self.assertFalse((self.home / ".bashrc").exists())

    def test_debian_clean_install_and_rerun(self):
        rc = self.home / ".bashrc"
        legacy_brew = 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv bash)"'
        rc.write_text(f'[[ $- == *i* ]] || return\n{legacy_brew}\n# no trailing newline')
        profile = self.home / ".profile"
        profile.write_text(f'. "$HOME/.bashrc"\n{legacy_brew}\nexport PATH="$HOME/.local/bin:$PATH"\n')
        self.assert_success(self.run_setup("Linux"))
        self.assert_helpers_installed()
        config = self.home / ".config" / "starship.toml"
        self.assertEqual(config.read_bytes(), (REPO / "starship.toml").read_bytes())
        self.assertFalse(config.is_symlink())
        first_rc = rc.read_text()
        self.assertIn('# no trailing newline\n', first_rc)
        self.assertNotIn(legacy_brew, first_rc)
        self.assertNotIn(legacy_brew, profile.read_text())
        self.assertIn('$HOME/.jp/workspace', first_rc)
        self.assertIn('starship init bash', first_rc)
        login = subprocess.run(
            ["/bin/bash", "--noprofile", "--norc", "-ic",
             '. "$HOME/.profile"; command -v get_git_branch uv uvx pnpm starship'],
            cwd=self.home, env={"HOME": str(self.home), "PATH": str(self.tools)},
            capture_output=True, text=True, timeout=15,
        )
        self.assert_success(login)
        self.assertEqual(login.stdout.splitlines(), [
            str(self.home / ".jp/workspace/get_git_branch"),
            str(self.home / ".local/bin/uv"),
            str(self.home / ".local/bin/uvx"),
            str(self.home / ".local/share/pnpm/bin/pnpm"),
            str(self.home / ".local/bin/starship"),
        ])

        config.write_text("my custom config\n")
        first_profile = profile.read_text()
        self.assert_success(self.run_setup("Linux"))
        self.assertEqual(config.read_text(), "my custom config\n")
        self.assertEqual(rc.read_text(), first_rc)
        self.assertEqual(profile.read_text(), first_profile)
        commands = (self.home / "commands").read_text().splitlines()
        self.assertEqual(sum(line.startswith("curl ") for line in commands), 7)
        self.assertNotIn("sudo apt-get upgrade -y", commands)
        self.assertFalse(any(line.startswith("brew ") for line in commands))
        for line in commands:
            self.assertNotIn("lzma-dev", line.split())

    def test_debian_uses_apt_starship_if_available(self):
        self.assert_success(self.run_setup("Linux", APT_STARSHIP="1"))
        commands = (self.home / "commands").read_text().splitlines()
        self.assertTrue(any(line.startswith("sudo apt-get install ") and "starship" in line.split()
                            for line in commands))
        self.assertFalse(any("https://starship.rs/install.sh" in line for line in commands))

    def test_mac_preserves_starship_symlink_and_uses_pnpm(self):
        rc = self.home / ".zshrc"
        rc.write_text('printf "rc was sourced\\n" >&2; exit 93\n')
        xdg_config = self.home / "custom config"
        xdg_config.mkdir()
        config = xdg_config / "starship.toml"
        config.symlink_to(self.home / "unsynced config")
        self.assert_success(self.run_setup("Darwin", XDG_CONFIG_HOME=str(xdg_config)))
        self.assertTrue(config.is_symlink())
        self.assertEqual(config.readlink(), self.home / "unsynced config")
        self.assert_helpers_installed()
        self.assertIn("starship init zsh", rc.read_text())
        self.assertEqual(len(list((self.home / "Library" / "Fonts").glob("*.ttf"))), 4)
        commands = (self.home / "commands").read_text().splitlines()
        installed = {
            package
            for line in commands if line.startswith("brew install ")
            for package in line.split()[2:]
        }
        self.assertTrue({"uv", "pnpm", "starship"} <= installed)
        self.assertTrue({"pyenv", "poetry", "nvm"}.isdisjoint(installed))
        self.assertTrue(any(line.startswith("brew install --cask ") for line in commands))
        self.assertIn("defaults write com.apple.dock scroll-to-open -bool true", commands)
        self.assertIn("defaults write com.apple.finder AppleShowAllFiles -bool true", commands)

    def test_mac_cli_only_skips_desktop_setup(self):
        self.assert_success(self.run_setup("Darwin", "--cli-only"))
        self.assert_helpers_installed()
        self.assertIn("starship init zsh", (self.home / ".zshrc").read_text())
        self.assertFalse((self.home / "Library" / "Fonts").exists())
        commands = (self.home / "commands").read_text().splitlines()
        formulae = {
            package
            for line in commands if line.startswith("brew install ")
            for package in line.split()[2:]
        }
        self.assertTrue({"uv", "pnpm", "starship"} <= formulae)
        self.assertFalse(any(line.startswith(("brew install --cask ", "defaults ", "killall "))
                             for line in commands))

    def test_mac_help_and_invalid_options_do_not_run_setup(self):
        help_result = self.run_setup("Darwin", "--help")
        self.assert_success(help_result)
        self.assertIn("--cli-only", help_result.stdout)
        for args in (("--unknown",), ("--cli-only", "extra")):
            with self.subTest(args=args):
                invalid_result = self.run_setup("Darwin", *args)
                self.assertNotEqual(invalid_result.returncode, 0)
                self.assertIn("--cli-only", invalid_result.stderr)
        self.assertFalse((self.home / "commands").exists())

    def test_mac_brew_failure_stops_setup(self):
        result = self.run_setup("Darwin", FAIL_BREW="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.home / ".zshrc").exists())
        self.assertNotIn("defaults ", (self.home / "commands").read_text())

    def test_mac_cask_failure_leaves_workspace_files_unmodified(self):
        result = self.run_setup("Darwin", FAIL_BREW="cask")
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.home / ".jp" / "workspace").exists())
        self.assertFalse((self.home / ".config" / "starship.toml").exists())


if __name__ == "__main__":
    unittest.main()
