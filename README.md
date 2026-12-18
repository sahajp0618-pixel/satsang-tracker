# Satsang Tracker

An offline tracker for a BAPS satsangi's daily ahnik. It's one HTML file that runs in your browser on a Mac, with no account, server or internet connection. Type a word you choose in Terminal and it opens.

- **Today:** puja, mansi puja, malas, dandvats, pradakshinas, reading, kirtan, ghar sabha, darshan, niyams, plus a daily reflection. Every practice is editable.
- **Insights:** current and best streak, last 30 days, a full-year calendar, per-practice completion, and a written monthly summary.
- **Vachanamrut:** all 273, grouped by section, with a reading log.
- **Mukhpath:** a memorization list with spaced reviews (1, 3, 7, 14, 30, 60 days).
- **Kirtan:** minutes logged by hand plus an import of Spotify's "Download your data" listening history, filtered by keywords.
- **Year-end recap:** an animated tap-through story of the year, saved as an image.
- **Daily reminder:** a macOS pop-up with an "Open Tracker" button, set up by the installer.

Data is stored in the browser's local storage. Use **Settings → Export backup** regularly.

## Install

```bash
cd ~/Downloads/SatsangTracker && bash install.sh
```

The installer asks for a word, a browser and optional reminder times. Run it again to change any of them. `uninstall.sh` removes the word and reminder and moves `~/SatsangTracker` to the Trash.

## Files

| File | What it is |
| --- | --- |
| `index.html` | The whole app |
| `install.sh` | Copies the app to `~/SatsangTracker`, adds the Terminal word to `~/.zshrc`, sets up the reminder LaunchAgent |
| `uninstall.sh` | Reverses the installer; nothing is permanently deleted |
| `READ-ME-FIRST.txt` | Short install note included in the zip |
