#!/bin/bash
# Removes the Satsang Tracker's Terminal word and reminder, and moves its
# folder to the Trash. Your tracker data inside the browser is not touched.
set -euo pipefail

APP_DIR="$HOME/SatsangTracker"
PLIST="$HOME/Library/LaunchAgents/com.satsangtracker.reminder.plist"
MARK_START="# >>> satsang-tracker >>>"
MARK_END="# <<< satsang-tracker <<<"
to_trash() { [ -e "$1" ] || return 0; mkdir -p "$HOME/.Trash"; mv "$1" "$HOME/.Trash/$(basename "$1").$(date +%Y%m%d-%H%M%S)"; }

echo ""
echo "This removes the Terminal word and the daily reminder, and moves ~/SatsangTracker to the Trash."
echo "Before you go on: open the tracker → Settings → Export backup, if you want to keep your data."
read -r -p "Continue? [y/N]: " GO || true
case "${GO:-n}" in [Yy]*) ;; *) echo "Nothing changed."; exit 0 ;; esac

if [ -f "$PLIST" ]; then
  launchctl bootout "gui/$(id -u)" "$PLIST" >/dev/null 2>&1 || true
  to_trash "$PLIST"
  echo "  ✓ Reminder turned off"
fi

for RC in "$HOME/.zshrc" "$HOME/.bash_profile"; do
  [ -f "$RC" ] || continue
  if grep -qF "$MARK_START" "$RC"; then
    cp "$RC" "$RC.satsang-backup"
    TMP="$(mktemp)"
    awk -v s="$MARK_START" -v e="$MARK_END" '$0==s{skip=1;next} $0==e{skip=0;next} !skip' "$RC" > "$TMP"
    cat "$TMP" > "$RC"
    echo "  ✓ Removed the Terminal word from $(basename "$RC")"
  fi
done

to_trash "$APP_DIR"
echo "  ✓ Moved ~/SatsangTracker to the Trash"
echo ""
