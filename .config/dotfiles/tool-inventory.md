# Dotfiles tool inventory

## Setup assignments

| Item | Decision | Checked evidence or inference |
| --- | --- | --- |
| Git | Include on both systems. | Checked: `.config/dotfiles/install-legacy.sh:75` defines Git aliases. |
| GitHub CLI | Include on both systems. | Inferred: use repository and review commands without automatic login. |
| ripgrep and jq | Include on both systems. | Checked: `.config/dotfiles/install-legacy.sh:101` requests ripgrep; `.config/dotfiles/install-legacy.sh:303` installs jq when missing. |
| Codex and Claude Code | Include both agents. | Checked: `.config/dotfiles/packages.tsv:6` and `.config/dotfiles/packages.tsv:7` select both agents. |
| Personal instructions and skills | Configure for both agents. | Checked: `.config/dotfiles/setup.sh` and `install.ps1` copy shared rules and selected skills. |
| Neovim, tree-sitter, and plugins | Preserve existing Mac setup; exclude from Windows. | Checked: `.config/dotfiles/install-legacy.sh:218` installs editor tools; `.config/dotfiles/install-legacy.sh:233` restores plugins. |
| Ghostty, zsh, and tmux | Preserve existing Mac setup; do not port it to Windows. | Checked: `.config/ghostty/config:2`, `.zshrc:5`, and `.tmux.conf:25` configure these tools. |
| Windows terminal and PowerShell | Use existing applications. | Inferred: keep native Windows setup without requiring a matching Unix terminal. |
| fd, fzf, lazygit, and tmuxinator | Preserve existing installations; exclude from the new shared baseline. | Checked: `.config/dotfiles/install-legacy.sh:101`, `.config/dotfiles/install-legacy.sh:241`, `.config/dotfiles/install-legacy.sh:173`, and `.config/dotfiles/install-legacy.sh:159` install these tools. |
| Herdr and RTK | Preserve existing installations; defer Windows additions. | Checked: `.config/dotfiles/install-legacy.sh:292` and `.config/dotfiles/install-legacy.sh:263` attempt their installation. |
| Runtime managers and project dependencies | Preserve existing Mac configuration; follow project requirements elsewhere. | Checked: `.tool-versions:1` declares runtime versions. |
| Unity, other game engines, and WSL | Leave outside setup. | Inferred: manage them separately when a project needs them. |
| Private overlay | Retain optional generic hooks. | Checked: `.config/dotfiles/install-legacy.sh:344` checks for an overlay installer. |

## Evidence

Checked scope: these references describe tracked configuration, not every application installed on either computer.
Run these commands from the home directory to inspect the sources:

```sh
git --git-dir="$HOME/.cfg" --work-tree="$HOME" ls-files
nl -ba .config/dotfiles/install-legacy.sh
nl -ba .tool-versions
nl -ba .config/ghostty/config
nl -ba .zshrc
nl -ba .tmux.conf
```

Update the references when their source files change.
