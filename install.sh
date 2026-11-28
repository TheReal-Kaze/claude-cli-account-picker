#!/usr/bin/env bash
# Installs the Claude account picker for bash (Linux, macOS, or Git Bash on Windows).
# Copies picker/ to ~/.claude/picker and adds one line to your bash startup file.
#   ./install.sh              install
#   ./install.sh --uninstall  remove the startup line (account folders stay)
set -e

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
picker="$HOME/.claude/picker"
line='[ -f "$HOME/.claude/picker/picker.sh" ] && . "$HOME/.claude/picker/picker.sh"   # Claude account picker'

# macOS Terminal starts bash as a login shell, which reads ~/.bash_profile instead of ~/.bashrc
rc="$HOME/.bashrc"
if [ "$(uname -s)" = "Darwin" ] && [ ! -f "$rc" ] && [ -f "$HOME/.bash_profile" ]; then rc="$HOME/.bash_profile"; fi

if [ "$1" = "--uninstall" ]; then
  for f in "$HOME/.bashrc" "$HOME/.bash_profile"; do
    [ -f "$f" ] || continue
    if grep -q 'picker/picker.sh' "$f"; then
      grep -v 'picker/picker.sh' "$f" > "$f.picker-tmp" || true
      cat "$f.picker-tmp" > "$f"; rm -f "$f.picker-tmp"
      echo "  removed picker line from $f"
    fi
  done
  echo "Done. Your account folders (~/.claude-accN) and $picker were left in place."
  exit 0
fi

command -v claude >/dev/null 2>&1 || echo "Warning: claude is not in PATH. Install Claude Code first."
command -v node >/dev/null 2>&1 || echo "Warning: node is not in PATH. The menu will work, but skills, plugins and MCP servers will not be shared."

echo "Installing the Claude account picker..."
mkdir -p "$picker"
cp -R "$here/picker/." "$picker/"
echo "  copied files to $picker"

if [ -f "$rc" ] && grep -q 'picker/picker.sh' "$rc"; then
  echo "  $rc already loads the picker"
else
  [ -s "$rc" ] && [ -n "$(tail -c 1 "$rc")" ] && echo >> "$rc"
  echo "$line" >> "$rc"
  echo "  added picker line to $rc"
fi

case "${SHELL##*/}" in
  bash|bash.exe) ;;
  *) echo "Note: your login shell is ${SHELL##*/}. The picker only works in bash for now." ;;
esac
echo "Done. Open a new bash window and type: claude"
