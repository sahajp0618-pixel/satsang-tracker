#!/bin/bash
# Satsang Tracker installer for macOS.
# Copies the tracker to ~/SatsangTracker, adds a Terminal word that opens it,
# and (optionally) sets up a daily reminder. Safe to run again to update or
# change settings. Nothing is ever deleted: replaced files go to the Trash.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$HOME/SatsangTracker"
LABEL="com.satsangtracker.reminder"
AGENTS="$HOME/Library/LaunchAgents"
PLIST="$AGENTS/$LABEL.plist"
MARK_START="# >>> satsang-tracker >>>"
MARK_END="# <<< satsang-tracker <<<"

say()  { printf '%s\n' "$*"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
to_trash() { # move a file or folder to the Trash instead of deleting it
  [ -e "$1" ] || return 0
  mkdir -p "$HOME/.Trash"
  mv "$1" "$HOME/.Trash/$(basename "$1").$(date +%Y%m%d-%H%M%S)"
}

if [ "$(uname)" != "Darwin" ]; then say "This installer is for macOS."; exit 1; fi
if [ ! -f "$HERE/index.html" ]; then say "Can't find index.html next to install.sh. Run this from the unzipped SatsangTracker folder."; exit 1; fi

say ""
say "Satsang Tracker — installer"
say "----------------------------"

# 1. Copy the app ---------------------------------------------------------------
mkdir -p "$APP_DIR"
if [ -f "$APP_DIR/index.html" ] && ! cmp -s "$HERE/index.html" "$APP_DIR/index.html"; then
  to_trash "$APP_DIR/index.html"
  ok "Moved the old version to the Trash"
fi
if [ "$HERE" != "$APP_DIR" ]; then cp "$HERE/index.html" "$APP_DIR/index.html"; fi
ok "Tracker is at ~/SatsangTracker/index.html"

# 2. Pick the Terminal word -----------------------------------------------------
RC="$HOME/.zshrc"
case "${SHELL:-/bin/zsh}" in */bash) RC="$HOME/.bash_profile";; esac
PREV_WORD=""
if [ -f "$APP_DIR/.word" ]; then PREV_WORD="$(cat "$APP_DIR/.word")"; fi

say ""
say "Pick the word you'll type in Terminal to open your tracker."
say "One word: letters, numbers, - or _ (for example: satsang, ahnik, jsk)."
while true; do
  if [ -n "$PREV_WORD" ]; then
    read -r -p "Word [$PREV_WORD]: " WORD || true
    WORD="${WORD:-$PREV_WORD}"
  else
    read -r -p "Word: " WORD || true
  fi
  if [[ ! "$WORD" =~ ^[A-Za-z][A-Za-z0-9_-]{0,30}$ ]]; then
    warn "Use one word that starts with a letter (letters, numbers, - or _ only)."; continue
  fi
  if [ "$WORD" != "$PREV_WORD" ] && { command -v "$WORD" >/dev/null 2>&1 || grep -Eq "^[[:space:]]*alias[[:space:]]+$WORD=" "$RC" 2>/dev/null; }; then
    warn "\"$WORD\" is already a command on this Mac. Pick a different word so nothing breaks."; continue
  fi
  break
done
printf '%s' "$WORD" > "$APP_DIR/.word"

# 3. Pick the browser -----------------------------------------------------------
say ""
say "Which browser should it open in? Your data is saved inside that browser,"
say "so always use the same one."
BROWSERS=("Default browser")
for app in "Google Chrome" "Safari" "Arc" "Brave Browser" "Microsoft Edge" "Firefox"; do
  if [ -d "/Applications/$app.app" ] || [ -d "/System/Applications/$app.app" ] || [ -d "/System/Volumes/Preboot/Cryptexes/App/System/Applications/$app.app" ]; then BROWSERS+=("$app"); fi
done
PREV_BROWSER=""
if [ -f "$APP_DIR/.browser" ]; then PREV_BROWSER="$(cat "$APP_DIR/.browser")"; fi
for i in "${!BROWSERS[@]}"; do
  mark=""; if [ -n "$PREV_BROWSER" ] && [ "${BROWSERS[$i]}" = "$PREV_BROWSER" ]; then mark="  (current)"; fi
  say "  $((i+1))) ${BROWSERS[$i]}$mark"
done
while true; do
  read -r -p "Number [1]: " PICK || true
  PICK="${PICK:-1}"
  if [[ "$PICK" =~ ^[0-9]+$ ]] && [ "$PICK" -ge 1 ] && [ "$PICK" -le "${#BROWSERS[@]}" ]; then break; fi
  warn "Type a number from the list."
done
BROWSER="${BROWSERS[$((PICK-1))]}"
if [ -n "$PREV_BROWSER" ] && [ "$BROWSER" != "$PREV_BROWSER" ]; then
  warn "You're switching browsers. Export a backup in the old one (Settings → Export backup) and restore it in the new one."
fi
printf '%s' "$BROWSER" > "$APP_DIR/.browser"

# Launcher script used by the Terminal word and the reminder.
# shellcheck disable=SC2016  # $HOME must stay literal in the generated script
if [ "$BROWSER" = "Default browser" ]; then OPEN_LINE='open "$HOME/SatsangTracker/index.html#today"'
else OPEN_LINE="open -a \"$BROWSER\" \"\$HOME/SatsangTracker/index.html#today\""; fi
cat > "$APP_DIR/open-tracker.sh" <<EOF
#!/bin/bash
# Opens the Satsang Tracker. Created by install.sh.
$OPEN_LINE
EOF
chmod +x "$APP_DIR/open-tracker.sh"

# 4. Add the word to the shell config (replacing any earlier version) --------------
touch "$RC"
cp "$RC" "$RC.satsang-backup"
TMP="$(mktemp)"
awk -v s="$MARK_START" -v e="$MARK_END" '$0==s{skip=1;next} $0==e{skip=0;next} !skip' "$RC" > "$TMP"
{
  cat "$TMP"
  printf '%s\n' "$MARK_START"
  printf "alias %s='\"\$HOME/SatsangTracker/open-tracker.sh\"'\n" "$WORD"
  printf '%s\n' "$MARK_END"
} > "$TMP.new"
cat "$TMP.new" > "$RC"
ok "Typing \"$WORD\" in Terminal will open your tracker (added to $(basename "$RC"); old copy saved as $(basename "$RC").satsang-backup)"

# 5. Daily reminder ------------------------------------------------------------------
say ""
say "Daily reminder: a small window pops up with an \"Open Tracker\" button."
say "Enter one or more times in 24-hour format, separated by spaces (e.g. 06:30 or 06:30 20:00)."
PREV_TIMES=""
if [ -f "$APP_DIR/.times" ]; then PREV_TIMES="$(cat "$APP_DIR/.times")"; fi
while true; do
  if [ -n "$PREV_TIMES" ]; then read -r -p "Times [$PREV_TIMES] (type none to turn off): " TIMES || true; TIMES="${TIMES:-$PREV_TIMES}"
  else read -r -p "Times (press Enter to skip): " TIMES || true; fi
  [ "$TIMES" = "none" ] && TIMES=""
  bad=""
  for t in $TIMES; do [[ "$t" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || bad="$t"; done
  if [ -n "$bad" ]; then warn "\"$bad\" isn't a time like 07:30. Use 24-hour time, e.g. 19:45."; continue; fi
  break
done

UID_NUM="$(id -u)"
if [ -f "$PLIST" ]; then
  launchctl bootout "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || true
  to_trash "$PLIST"
fi

if [ -n "$TIMES" ]; then
  printf '%s' "$TIMES" > "$APP_DIR/.times"
  cat > "$APP_DIR/remind.sh" <<'EOF'
#!/bin/bash
# Shows the daily Satsang Tracker reminder. Created by install.sh.
BTN=$(osascript -e 'display dialog "Jai Swaminarayan! Time to log today’s ahnik." with title "Satsang Tracker" buttons {"Later", "Open Tracker"} default button "Open Tracker" giving up after 900' 2>/dev/null) || exit 0
case "$BTN" in *"Open Tracker"*) "$HOME/SatsangTracker/open-tracker.sh" ;; esac
EOF
  chmod +x "$APP_DIR/remind.sh"
  mkdir -p "$AGENTS"
  {
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>'
    printf '%s\n' '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    printf '%s\n' '<plist version="1.0"><dict>'
    printf '  <key>Label</key><string>%s</string>\n' "$LABEL"
    printf '  <key>ProgramArguments</key><array><string>/bin/bash</string><string>%s</string></array>\n' "$APP_DIR/remind.sh"
    printf '%s\n' '  <key>StartCalendarInterval</key><array>'
    for t in $TIMES; do
      h=$((10#${t%%:*})); m=$((10#${t##*:}))
      printf '    <dict><key>Hour</key><integer>%d</integer><key>Minute</key><integer>%d</integer></dict>\n' "$h" "$m"
    done
    printf '%s\n' '  </array>'
    printf '%s\n' '</dict></plist>'
  } > "$PLIST"
  if command -v plutil >/dev/null 2>&1; then plutil -lint "$PLIST" >/dev/null; fi
  launchctl bootstrap "gui/$UID_NUM" "$PLIST"
  ok "Reminder set for: $TIMES (if your Mac is asleep then, it shows when it wakes)"
else
  [ -f "$APP_DIR/.times" ] && to_trash "$APP_DIR/.times"
  ok "No reminder set"
fi

# 6. Done ------------------------------------------------------------------------------
say ""
say "All set. Open a NEW Terminal window and type:  $WORD"
read -r -p "Open the tracker now? [Y/n]: " NOW || true
case "${NOW:-y}" in [Nn]*) ;; *) "$APP_DIR/open-tracker.sh" ;; esac
say ""
