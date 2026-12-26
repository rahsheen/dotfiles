# Dotfiles

Prepare a personal Mac or Windows computer for Codex and Claude Code.
Use the same repository on both computers.

Checked: [packages.tsv](.config/dotfiles/packages.tsv) selects Git, GitHub CLI, ripgrep, jq, Codex, and Claude Code.
Checked: [skills.tsv](.config/dotfiles/skills.tsv) selects eleven personal skills at a fixed commit.

## Get the files

Install Git before cloning. On Mac, install [Homebrew](https://docs.brew.sh/Installation) for missing packages.
On Windows, install [WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget) if it is unavailable.
Open a new terminal after installing prerequisites.

Mac:

```sh
git clone --bare git@github.com:rahsheen/dotfiles.git "$HOME/.cfg"
config() { git --git-dir="$HOME/.cfg" --work-tree="$HOME" "$@"; }
config checkout
config config --local status.showUntrackedFiles no
```

Windows PowerShell:

```powershell
git clone --bare git@github.com:rahsheen/dotfiles.git "$HOME/.cfg"
function config { & git "--git-dir=$HOME/.cfg" "--work-tree=$HOME" @args }
config checkout
config config --local status.showUntrackedFiles no
```

Use [GitHub HTTPS cloning](https://docs.github.com/en/repositories/creating-and-managing-repositories/cloning-a-repository) if SSH authentication is unavailable.
If checkout reports conflicts, back up the listed files before retrying. Do not force checkout.

## Set up the agents

Run the installer for your platform.

Mac:

```sh
bash ~/install.sh
```

Windows PowerShell:

```powershell
& "$HOME/install.ps1"
```

If Windows blocks scripts, use a process-only policy override for a reviewed script:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$HOME/install.ps1"
```

Checked: both installers back up differing instructions and skill directories before replacing them.
Find the backup path in the installer output. Backups are stored under `~/.local/share/dotfiles/backups`.

Checked: these entry points restore shared instructions and complete selected skill directories for both agents.
Keep plugin management separate; existing plugins are neither removed nor disabled.
Review any existing plugin that supplies the same skills before adding standalone copies.

Open a new terminal after setup. Run `gh auth login`, then start `codex` and `claude` to sign in.
For Codex details, read [CLI setup](https://learn.chatgpt.com/docs/codex/cli).
For Claude Code details, read [native setup](https://code.claude.com/docs/en/setup).

## Keep private setup separate

Run an optional private overlay only when wanted:

```sh
bash ~/.dotfiles-local/install
```

```powershell
& "$HOME/.dotfiles-local/install.ps1"
```

Provide `~/.dotfiles-local/install` on Mac or `~/.dotfiles-local/install.ps1` on Windows.
Keep private tools, configuration, and credentials outside this public repository.

## Maintain the setup

Use the `config` function from the checkout instructions to inspect and commit dotfiles.
Run it from the home directory. Add new paths explicitly.

```sh
config status
config add .config/dotfiles/packages.tsv
config diff --cached
```

Pull dotfiles changes and run the installer again.
Review upstream skill changes before editing commit pins in `skills.tsv`.
Keep package upgrades separate from setup. Use the package manager or the agent's supported updater.
Keep credentials, sessions, local backups, and downloaded skill snapshots out of commits.

Checked: on Linux, [install.sh](install.sh) runs the existing Unix setup.
On Mac, run `bash ~/.config/dotfiles/install-legacy.sh` from home if you need the full Unix setup.
Manage Unity, WSL, runtimes, databases, and containers through each project's instructions.

For configuration paths, checks, and recovery, read the [setup notes](.config/dotfiles/setup.md).
