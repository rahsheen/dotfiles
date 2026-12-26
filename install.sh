#!/bin/bash
set -eu

if [ "$#" -ne 0 ]; then
  printf '%s\n' 'Usage: bash ~/install.sh' >&2
  exit 2
fi
root="$(cd "$(dirname "$0")" && pwd)"
if [ "$(uname -s)" = Linux ]; then
  exec bash "$root/.config/dotfiles/install-legacy.sh"
fi
exec bash "$root/.config/dotfiles/setup.sh"
