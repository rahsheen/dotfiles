#!/bin/bash

# Clone dotfiles as bare repo
#
# git clone --bare https://github.com/rahsheen/dotfiles.git $HOME/.cfg
# function config {
#    /usr/bin/git --git-dir=$HOME/.cfg/ --work-tree=$HOME $@
# }
# mkdir -p .config-backup
# config checkout
# if [ $? = 0 ]; then
#   echo "Checked out config.";
#   else
#     echo "Backing up pre-existing dot files.";
#     config checkout 2>&1 | egrep "\s+\." | awk {'print $1'} | xargs -I{} mv {} .config-backup/{}
# fi;
# config checkout
# config config status.showUntrackedFiles no

cp -a .config/* $HOME/.config
mkdir -p $HOME/.local/bin
cp -a .local/bin/* $HOME/.local/bin
cp .tmux* $HOME
cp .zshrc $HOME
cp .tool-versions $HOME

# Env shim. Two jobs: put ~/.local/bin and asdf's shims on PATH, and pick up
# machine-local secrets that can't live in this public repo (~/.zshenv.local).
#
# It goes in .zshenv, not .zshrc, because zsh sources .zshenv for
# non-interactive shells too — and an agent's shell tool is not an interactive
# shell, so anything only in .zshrc is invisible to it. That is why PATH is
# repeated here despite the .zshrc export above: without it, every tool in
# ~/.local/bin vanishes the moment an agent shells out.
#
# Appended behind a marker, never overwritten: on macOS ~/.zshenv already holds
# real secrets, and this script runs there too.
ZSHENV_MARKER="# >>> dotfiles env shim >>>"

if grep -qF "$ZSHENV_MARKER" "$HOME/.zshenv" 2>/dev/null; then
  echo "Env shim already present in ~/.zshenv."
else
  echo "Adding env shim to ~/.zshenv..."
  # Quoted heredoc: this is remote shell code, expand nothing at install time.
  cat >> "$HOME/.zshenv" <<'ZSHENV_SHIM'

# >>> dotfiles env shim >>>
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

# asdf's shims as well. .zshrc already adds them, so an interactive shell finds
# ruby/node/nvim while an agent shelling out finds nothing.
__asdf_shims="${ASDF_DATA_DIR:-$HOME/.asdf}/shims"
if [ -d "$__asdf_shims" ]; then
  case ":$PATH:" in
    *":$__asdf_shims:"*) ;;
    *) export PATH="$__asdf_shims:$PATH" ;;
  esac
fi
unset __asdf_shims

[ -r "$HOME/.zshenv.local" ] && . "$HOME/.zshenv.local"
# <<< dotfiles env shim <<<
ZSHENV_SHIM
fi

# Add local bin to path
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
  echo "export PATH=\$PATH:$HOME/.local/bin" >> $HOME/.zshrc
  export PATH="$PATH:$HOME/.local/bin"
fi

add_git_alias() {
  local alias_name="$1"
  local git_command="$2"

  if git config --global --get "alias.$alias_name" > /dev/null; then
    echo "Git alias '$alias_name' already exists."
    return
  else
    echo "Adding git alias '$alias_name' for '$git_command'."
    git config --global "alias.$alias_name" "$git_command"
  fi
}

add_git_alias "co" "checkout"
add_git_alias "ff" "pull --ff-only"
add_git_alias "br" "branch"
add_git_alias "st" "status"
add_git_alias "lg" "log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit"
git config --global rerere.enabled true

# Get the OS type
unameOut="$(uname -s)"

# Install stuff based on OS
case "${unameOut}" in
  Linux*)     
    sudo apt install -y tmux ripgrep fd-find openjdk-17-jre zsh ffmpeg

    if [[ -z `command -v asdf` ]]; then
      curl -LO https://github.com/asdf-vm/asdf/releases/download/v0.16.6/asdf-v0.16.6-linux-amd64.tar.gz
      tar xzf asdf-v0.16.6-linux-amd64.tar.gz -C $HOME/.local/bin
    fi;;
  Darwin*)   
    brew install tmux ripgrep fd openjdk@17 zsh ffmpeg

    if [[ -z `command -v asdf` ]]; then
      curl -LO https://github.com/asdf-vm/asdf/releases/download/v0.16.6/asdf-v0.16.6-darwin-arm64.tar.gz
      tar xzf asdf-v0.16.6-darwin-arm64.tar.gz -C $HOME/.local/bin
    fi;;
 esac

ZSH_PATH=$(command -v zsh)

# Check if Zsh is installed and if it is not already the default shell
if [[ -n "$ZSH_PATH" && "$SHELL" != "$ZSH_PATH" ]]; then
  echo "Zsh is installed but not your default shell. Running chsh..."
  # Use 'sudo' if the user needs it to change their shell, which is common
  # 'chsh -s /path/to/zsh $(whoami)' changes the shell for the current user
  if command -v sudo > /dev/null; then
    sudo chsh -s "$ZSH_PATH" "$(whoami)"
  else
    chsh -s "$ZSH_PATH"
  fi
  echo "Default shell has been set to Zsh. Please log out and log back in for changes to take effect."
else
  echo "Zsh is either not installed or is already the default shell."
fi

OHMYZSH_DIR="$HOME/.oh-my-zsh"

if [ -d "$OHMYZSH_DIR" ]; then
  echo "Oh My Zsh is already installed in $OHMYZSH_DIR."
else
  echo "Oh My Zsh is not installed. Running installation..."
  
  # Check if curl is installed, as it's required for the installer script
  if command -v curl > /dev/null; then
    # Install Oh My Zsh (unattended mode to prevent chsh prompt)
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
    
    if [ $? -eq 0 ]; then
      echo "Oh My Zsh installed successfully."
    else
      echo "ERROR: Oh My Zsh installation failed."
    fi
  else
    echo "ERROR: 'curl' command is not found. Cannot download Oh My Zsh installer."
    # You could add a 'wget' fallback here if needed, or prompt the user to install curl.
  fi
fi

# tmuxinator. `gem` lives in asdf's shims, which are not on PATH in the
# non-interactive shell that runs this script, so the old bare `gem install`
# just printed "gem: command not found" and left .config/tmuxinator unusable.
if [[ -z `command -v tmuxinator` ]]; then
  GEM_BIN="$(command -v gem || true)"
  [ -n "$GEM_BIN" ] || GEM_BIN="${ASDF_DATA_DIR:-$HOME/.asdf}/shims/gem"
  if [ -x "$GEM_BIN" ]; then
    "$GEM_BIN" install tmuxinator || echo "WARN: tmuxinator install failed."
  else
    echo "WARN: gem not found; skipping tmuxinator."
  fi
fi

# Install lazygit if missing. macOS takes the homebrew-core bottle; Linux has no
# apt package before Ubuntu 23.10, so it takes the release tarball. The asset URL
# is resolved from the API rather than pinned because upstream has changed the
# asset's capitalisation between releases — hence the case-insensitive match.
if [[ -z `command -v lazygit` ]]; then
  case "${unameOut}" in
    Darwin*)
      echo "lazygit is not installed. Installing via brew..."
      brew install lazygit;;
    Linux*)
      echo "lazygit is not installed. Installing from GitHub releases..."
      case "$(uname -m)" in
        x86_64|amd64) LAZYGIT_ARCH="x86_64";;
        aarch64|arm64) LAZYGIT_ARCH="arm64";;
        *) LAZYGIT_ARCH="";;
      esac
      if [ -z "$LAZYGIT_ARCH" ]; then
        echo "ERROR: no lazygit build for $(uname -m). Skipping."
      else
        LAZYGIT_URL="$(curl -fsSL https://api.github.com/repos/jesseduffield/lazygit/releases/latest \
          | sed -n 's/.*"browser_download_url": *"\([^"]*\)".*/\1/p' \
          | grep -i "linux_${LAZYGIT_ARCH}\.tar\.gz$" | head -1)"
        if [ -z "$LAZYGIT_URL" ]; then
          echo "ERROR: could not resolve a lazygit linux_${LAZYGIT_ARCH} release asset."
        else
          LAZYGIT_TMP="$(mktemp -d)"
          if curl -fsSL -o "$LAZYGIT_TMP/lazygit.tar.gz" "$LAZYGIT_URL" \
             && tar -xzf "$LAZYGIT_TMP/lazygit.tar.gz" -C "$LAZYGIT_TMP"; then
            LAZYGIT_BIN="$(find "$LAZYGIT_TMP" -type f -name lazygit | head -1)"
            if [ -n "$LAZYGIT_BIN" ]; then
              install -m 0755 "$LAZYGIT_BIN" "$HOME/.local/bin/lazygit"
              echo "Installed $(~/.local/bin/lazygit --version 2>/dev/null | head -1)"
            else
              echo "ERROR: no lazygit binary inside the release tarball."
            fi
          else
            echo "ERROR: failed to download or extract lazygit."
          fi
          rm -rf "$LAZYGIT_TMP"
        fi
      fi;;
  esac
else
  echo "lazygit is already installed."
fi

# Install asdf plugins
# Versions come from ~/.tool-versions; both commands are no-ops when already done.
# nvim-treesitter's main branch needs the tree-sitter CLI to build parsers.
for tool in neovim tree-sitter; do
  asdf plugin add "$tool" 2>/dev/null
  (cd "$HOME" && asdf install "$tool")
done

# Install Neovim plugins, treesitter parsers and Mason tools now, so the first
# `nvim` on a fresh box opens ready instead of downloading for minutes. The asdf
# shims are not on PATH in this non-interactive shell; Mason's npm-based servers
# also need node from them.
# Its clone progress filled most of a remote workspace's startup log, which overflowed and dropped
# the lines with real errors, so the output goes to a file.
NVIM_BOOTSTRAP_LOG="$HOME/.local/state/nvim-bootstrap.log"
mkdir -p "$(dirname "$NVIM_BOOTSTRAP_LOG")"
if (
  export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"
  cd "$HOME" && NVIM_BOOTSTRAP=1 nvim --headless "+Lazy! restore" "+MasonToolsInstallSync" +qa
) > "$NVIM_BOOTSTRAP_LOG" 2>&1; then
  echo "OK headless Neovim bootstrap (log: $NVIM_BOOTSTRAP_LOG)"
else
  tail -n 20 "$NVIM_BOOTSTRAP_LOG"
  echo "WARN: headless Neovim bootstrap failed; plugins will install on first open. Log: $NVIM_BOOTSTRAP_LOG"
fi

# Install FZF if missing
if [[ -z `command -v fzf` ]]; then
  git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf
  ~/.fzf/install
fi

# Install zsh-vi-mode custom plugin if missing (.zshrc lists it in plugins=())
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.config/zsh/custom}"
if [ ! -f "$ZSH_CUSTOM/plugins/zsh-vi-mode/zsh-vi-mode.plugin.zsh" ]; then
  echo "zsh-vi-mode is not installed. Cloning..."
  mkdir -p "$ZSH_CUSTOM/plugins"
  rm -rf "$ZSH_CUSTOM/plugins/zsh-vi-mode"
  git clone --depth 1 https://github.com/jeffreytse/zsh-vi-mode.git \
    "$ZSH_CUSTOM/plugins/zsh-vi-mode"
else
  echo "zsh-vi-mode is already installed."
fi

# Install rtk if missing. macOS takes the homebrew-core bottle; Linux takes the
# vendor installer, which resolves the latest release, verifies the SHA-256 and
# handles the target split (x86_64 ships musl, aarch64 ships gnu). It lands in
# ~/.local/bin, already on PATH from above.
if [[ -z `command -v rtk` ]]; then
  case "${unameOut}" in
    Darwin*)
      echo "rtk is not installed. Installing via brew..."
      brew install rtk;;
    Linux*)
      echo "rtk is not installed. Installing from GitHub releases..."
      curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/master/install.sh | sh;;
    *)
      echo "rtk is not installed and no install method is known for ${unameOut}. Skipping.";;
  esac
else
  echo "rtk is already installed."
fi

# rtk on macOS reads its config from ~/Library/Application Support/rtk and
# ignores XDG_CONFIG_HOME (rtk-ai/rtk#3193), so link it to the tracked copy that
# Linux reads from ~/.config/rtk. A real file there is moved aside, not replaced.
if [[ "${unameOut}" == Darwin* ]]; then
  RTK_MAC_CONFIG="$HOME/Library/Application Support/rtk/config.toml"
  mkdir -p "$(dirname "$RTK_MAC_CONFIG")"
  if [[ -f "$RTK_MAC_CONFIG" && ! -L "$RTK_MAC_CONFIG" ]]; then
    mv "$RTK_MAC_CONFIG" "$RTK_MAC_CONFIG.bak-$(date +%Y%m%d)"
  fi
  ln -sf "$HOME/.config/rtk/config.toml" "$RTK_MAC_CONFIG"
fi

# Install Herdr (terminal workspace manager for coding agents). The curl
# installer picks the right release binary, so macOS and Linux are identical.
if [[ -z `command -v herdr` ]]; then
  if [[ -n `command -v curl` ]]; then
    echo "Herdr is not installed. Installing..."
    curl -fsSL https://herdr.dev/install.sh | sh
  else
    echo "ERROR: 'curl' not found. Cannot install Herdr."
  fi
else
  echo "Herdr is already installed."
fi

if [[ -z `command -v jq` ]]; then
  case "${unameOut}" in
    Darwin*) brew install jq || echo "ERROR: jq install failed." ;;
    Linux*)
      if command -v apt-get > /dev/null; then
        sudo apt-get install -y jq || echo "ERROR: jq install failed."
      else
        echo "ERROR: no apt-get; install jq by hand."
      fi ;;
  esac
fi

# Codex: the global AGENTS.md, then skills, each by its repo's own Codex method.
mkdir -p "$HOME/.codex"
ln -sfn "$HOME/.config/agents/AGENTS.md" "$HOME/.codex/AGENTS.md"
if [[ -n `command -v codex` ]]; then
  (
    # npx comes from asdf's shims, which this non-interactive shell lacks.
    export PATH="$PATH:${ASDF_DATA_DIR:-$HOME/.asdf}/shims"
    # Fails when the marketplace is already added; the plugin step below still runs.
    codex plugin marketplace add mattpocock/skills > /dev/null 2>&1
    codex plugin add mattpocock-skills@mattpocock \
      || echo "ERROR: could not install Matt Pocock's skills for Codex."
    npx -y skills add palkan/layered-rails-skills --skill layered-rails -a codex -g -y \
      || echo "ERROR: could not install layered-rails for Codex."
  )
  if [[ -n `command -v herdr` ]]; then
    HERDR_SKILL="$HOME/.agents/skills/herdr/SKILL.md"
    mkdir -p "$(dirname "$HERDR_SKILL")"
    if herdr --skill > "$HERDR_SKILL.tmp" 2> /dev/null && head -1 "$HERDR_SKILL.tmp" | grep -qx -- '---'; then
      mv "$HERDR_SKILL.tmp" "$HERDR_SKILL"
    else
      rm -f "$HERDR_SKILL.tmp"
      echo "WARN: this herdr has no --skill; skipping the herdr skill for Codex."
    fi
  fi
else
  echo "Codex is not installed; skipping Codex skills."
fi

# Machine-specific overlay from a private repo, if this machine has one.
if [ -x "$HOME/.dotfiles-local/install" ]; then
  if ! "$HOME/.dotfiles-local/install"; then
    echo "ERROR: overlay install failed." >&2
    exit 1
  fi
fi
