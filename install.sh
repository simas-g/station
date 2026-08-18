#!/usr/bin/env bash
# Install station and wt by symlinking them into ~/.local/bin, so `git pull`
# updates them in place. Nothing is installed system-wide and no root is needed.
#
#   ./install.sh              link the scripts
#   ./install.sh --tmux-conf  also link tmux.conf to ~/.tmux.conf
#   ./install.sh --uninstall  remove the links this script made
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="${XDG_BIN_HOME:-$HOME/.local/bin}"
WANT_CONF=0
UNINSTALL=0

for a in "$@"; do
  case "$a" in
    --tmux-conf) WANT_CONF=1 ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help) sed -n '2,9p' "$0" | sed 's/^# \?//'; exit 0 ;;
    *) echo "install.sh: unknown option '$a'" >&2; exit 2 ;;
  esac
done

if [ "$UNINSTALL" = 1 ]; then
  for f in station wt; do
    if [ -L "$BIN/$f" ]; then rm "$BIN/$f"; echo "removed $BIN/$f"; fi
  done
  if [ -L "$HOME/.tmux.conf" ]; then rm "$HOME/.tmux.conf"; echo "removed ~/.tmux.conf link"; fi
  exit 0
fi

command -v tmux >/dev/null || echo "warning: tmux is not installed (apt install tmux)" >&2
case "$(tmux -V 2>/dev/null)" in
  "tmux 1."*|"tmux 2."*|"tmux 3.0"*|"tmux 3.1"*)
    echo "warning: $(tmux -V) is older than 3.2; some bindings may not work" >&2 ;;
esac

mkdir -p "$BIN"
for f in station wt; do
  if [ -e "$BIN/$f" ] && [ ! -L "$BIN/$f" ]; then
    echo "install.sh: $BIN/$f exists and is not a symlink — moving it to $BIN/$f.bak" >&2
    mv "$BIN/$f" "$BIN/$f.bak"
  fi
  ln -sfn "$SRC/bin/$f" "$BIN/$f"
  echo "linked $BIN/$f -> $SRC/bin/$f"
done

if [ "$WANT_CONF" = 1 ]; then
  if [ -e "$HOME/.tmux.conf" ] && [ ! -L "$HOME/.tmux.conf" ]; then
    mv "$HOME/.tmux.conf" "$HOME/.tmux.conf.bak"
    echo "moved your existing ~/.tmux.conf to ~/.tmux.conf.bak"
  fi
  ln -sfn "$SRC/tmux.conf" "$HOME/.tmux.conf"
  echo "linked ~/.tmux.conf -> $SRC/tmux.conf"
fi

case ":$PATH:" in
  *":$BIN:"*) ;;
  *) echo; echo "note: $BIN is not on your PATH. Add to ~/.bashrc:"; echo "  export PATH=\"$BIN:\$PATH\"" ;;
esac

echo; echo "done — try:  cd <a git repo> && station plan"
