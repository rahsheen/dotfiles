# Setup notes

## Scope

Prepare native Codex and Claude Code environments on Mac and Windows.
Keep the existing Mac editor, terminal, shell, and runtime setup.
Leave Windows editor configuration, Unity, WSL, and project services outside this setup.

Checked: [packages.tsv](packages.tsv) holds the platform package choices.
Checked: [skills.tsv](skills.tsv) selects complete skill directories from one pinned public source.
Checked: the Mac entry point delegates explicit modes to [setup.sh](setup.sh).
Checked: [install.ps1](../../install.ps1) implements the Windows entry point.

## Installation and recovery

Run the installer with no arguments. It installs missing tools and restores instructions and skills.
Checked: both installers report failures and return a nonzero exit status.
Correct the reported cause and run the installer again.

Checked: both installers back up differing configuration under `~/.local/share/dotfiles/backups`.
To restore a backup, move the generated replacement aside and move the backup to the original path.
Run the private overlay separately when needed.

## Configuration ownership

Checked: [.config/agents/AGENTS.md](../agents/AGENTS.md) supplies the shared personal rules.
Checked: Mac instructions retain their existing environment section.
Checked: Windows instructions replace that section with [windows-instructions.md](windows-instructions.md).

Default destinations:

| Material | Codex | Claude Code |
| --- | --- | --- |
| Personal instructions | `~/.codex/AGENTS.md` | `~/.claude/CLAUDE.md` |
| Selected skills | `~/.agents/skills/<name>` | `~/.claude/skills/<name>` |
| Custom instruction directory | `CODEX_HOME` | `CLAUDE_CONFIG_DIR` |

Checked: a custom Claude directory also receives Claude skills.
Checked: skill snapshots are stored at `~/.local/share/dotfiles/sources/<commit>`.
Keep snapshots unmodified. Remove a damaged snapshot after preserving local edits, then run setup again.
Review the old and new upstream commits before changing pins.
Do not manage these skill names with another standalone installer.

Keep settings, plugin caches, credentials, sessions, and authentication outside the copied configuration.
Check for duplicate skills when existing plugins provide the same names.
Keep private material in the optional overlay.

## Native installation sources

Checked: [Homebrew lists the Codex cask](https://formulae.brew.sh/cask/codex).
Checked: [OpenAI documents the native Windows installer](https://learn.chatgpt.com/docs/codex/cli).
Checked: [Anthropic documents Homebrew and WinGet installation](https://code.claude.com/docs/en/setup).

Install missing Homebrew or WinGet prerequisites manually.
On Windows, use the documented process-only policy override if local script policy blocks a reviewed installer.
Use a new terminal after package installation to verify PATH.

## Verification

Run the isolated contracts on macOS:

```sh
python3 -m unittest discover -s .config/dotfiles/tests -v
DOTFILES_TEST_PWSH=/path/to/pwsh python3 -m unittest discover -s .config/dotfiles/tests -v
```

Checked: [test_setup.py](tests/test_setup.py) uses temporary destinations, local Git sources, and fake package managers.
Checked: without PowerShell, the PowerShell contracts are skipped.
Use `DOTFILES_TARGET_HOME` for isolated configuration destinations.
These options redirect configuration only. Keep package managers mocked during isolated tests.

Run the Windows installer on the laptop to verify native Windows behavior.
Confirm `git --version`, `gh --version`, `rg --version`, `jq --version`, `codex --version`, and `claude --version`.
Sign in separately. Confirm both agents load the personal rules and selected skills.
Run the installer again. Confirm there are no additional copies, package installs, or backups.
