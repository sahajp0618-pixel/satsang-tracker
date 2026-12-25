# Antardrashti

> અંતર્દૃષ્ટિ એ જ સત્સંગ છે. Looking within is itself satsang.

An unofficial, offline tracker for a satsangi's daily ahnik. It's one HTML file that runs in your browser on a Mac, with no account or server. Your records never leave your computer. The Mac app goes online only to ask GitHub whether there's a newer version, and you can turn that off. Install it as a Mac app, or open it from Terminal with a word you choose.

- **Today:** puja, mansi puja, malas, dandvats, pradakshinas, reading, kirtan, ghar sabha, darshan, niyams, plus a daily reflection. Every niyam is editable.
- **Looking back:** current and best streak, last 30 days, a full-year calendar, completion for each niyam, and a written monthly summary.
- **Vanchan:** a reading log for any shastra, with summaries and notes. The Vachanamrut has its own grid: 273 in all: the 262 main discourses plus the 11 additional ones from the Ahmedabad edition, counted separately.
- **Katha:** save a YouTube or any other link with the speaker, a summary, key lessons and notes, all searchable.
- **Praptino Vichar:** a question a day from 700 across 35 topics, a journal, and a streak. You can add your own questions. The full list is in `content/vichar-questions.txt`.
- **Manan map and meanings:** when a word in your reading puzzles you, write `#vairagya` or `[[King Janak]]` in your notes and explain it in its own side note. The map draws itself and joins every shastra, katha and vichar that mentions the same word. You can also draw your own maps. It has hands-on walkthroughs and four examples to copy.
- **Mukhpath:** a memorization list with spaced reviews (1, 3, 7, 14, 30, 60 days). Pick from a list of shastras or add your own; the same list is used for daily reading.
- **Kirtan:** minutes logged by hand plus an import of Spotify's "Download your data" listening history, filtered by keywords.
- **Year-end recap:** an animated tap-through story of the year, with last year beside it, saved as an image. It appears from December 15 through January 1.
- **Quick panel (Mac app):** your progress sits beside the notch. Bring the cursor close and it opens into today's ahnik on Liquid Glass (macOS 26 or later), with a glass bubble that follows the cursor. If you use a PIN, you can type it right in the panel, and **Lock** locks the app again. A PIN is four numbers, or choose a password in Settings. On screens without a notch, use the top middle of the screen.
- **Updates (Mac app):** when a new version is released, the app says so and can update itself. It checks the download against the published checksum, and your records stay where they are.
- **Storage:** Settings shows how little space your records take. Daily records older than last year can be cleared; yearly totals and your notes stay.
- **Your words, your look:** click the pencil beside any name to rename it. Eight palettes, each in light and dark: maroon and gold (the default, taken from the handwritten note), burnt orange, forest green, ocean blue, purple, pink, royal blue and saffron. Eight font styles. The logo is his original handwriting; Settings has three other versions, or you can use your own picture. You can also swap the photo in any section.
- **Reminders:** pick any times and days in Settings. The Mac app sends notifications even when it's closed. The browser version adds the times to your calendar, or `install.sh` can set up a daily pop-up.

In a browser, data is stored in local storage. Use **Settings → Export backup** regularly.

## Download

See what it does at **[antardrashti.vercel.app](https://antardrashti.vercel.app)**.

**[Download Antardrashti for Mac](https://github.com/sahajp0618-pixel/satsang-tracker/releases/latest/download/Antardrashti.dmg)** · [Installation guide (PDF)](https://github.com/sahajp0618-pixel/satsang-tracker/releases/latest/download/How-to-install-Antardrashti.pdf)

It's free, with no ads, purchases or donations.

## Install as a Mac app

1. Download `Antardrashti.dmg` from [Releases](https://github.com/sahajp0618-pixel/satsang-tracker/releases/latest). An illustrated PDF guide is there too. Open the file and drag **Antardrashti** into **Applications**. If you open it without dragging, it offers to move itself there.
2. Open it from Applications. The app isn't notarized by Apple, so the first time macOS will refuse to open it. Go to **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**.

It needs macOS 13.3 or later and runs on Apple silicon and Intel Macs. Your data is kept in `~/Library/Application Support/Satsang Tracker/tracker.json`. If you used the tracker in a browser before, export a backup there and choose **I have a backup file** when the app first opens.

If you set a PIN and forget it, the app can confirm it's you with Touch ID or your Mac password. The browser version uses a recovery code that is shown when you set the PIN.

To build the disk image yourself, run `mac/build.sh`. It writes `dist/Antardrashti.dmg`.

## Install as a browser page

```bash
cd ~/Downloads/SatsangTracker && bash install.sh
```

The installer asks for a word, a browser and optional reminder times. Run it again to change any of them. `uninstall.sh` removes the word and reminder and moves `~/SatsangTracker` to the Trash.

## Files

| File | What it is |
| --- | --- |
| `index.html` | The whole app |
| `mac/` | Source and build script for the Mac app |
| `site/` | The website. Deployed with `vercel deploy --prod` from that folder |
| `film/` | Source of the short film on the website. `render.mjs` draws it, `add-music.sh` adds a song |
| `install.sh` | Copies the app to `~/SatsangTracker`, adds the Terminal word to `~/.zshrc`, sets up the reminder LaunchAgent |
| `uninstall.sh` | Reverses the installer; nothing is permanently deleted |
| `READ-ME-FIRST.txt` | Short install note included in the zip |

## Credits

The handwritten line is by Mahant Swami Maharaj, traced from the Brahmavidya no Path 17 card (1 January 2026), © BAPS Swaminarayan Sanstha, used with permission.

The photos inside `index.html` are © BAPS Swaminarayan Sanstha and were resized. Some come from Wikimedia Commons and keep their own licenses. The others, most of them from Swaminarayan Bliss magazine, are used with permission, which does not extend to reuse elsewhere:

| Photo | License |
| --- | --- |
| [Mahant Swami Maharaj](https://commons.wikimedia.org/wiki/File:Mahant_Swami_Maharaj.jpg) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| [Mahant Swami Maharaj performing arti](https://commons.wikimedia.org/wiki/File:Mahant_Swami_Maharaj_performs_the_arti.jpg) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| [Mahant Swami Maharaj discoursing on the Vachanamrut](https://commons.wikimedia.org/wiki/File:Mahant_Swami_Maharaj_discoursing_on_the_Vachanamrut.jpg) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| [HDH Mahant Swami Maharaj](https://commons.wikimedia.org/wiki/File:Image_1_-_HDH_Mahant_Swami_Maharaj.jpg) | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) |
| [Mahant Swami Maharaj with his hands together in greeting](https://download.baps.org/Data/Sites/1/Media/Otherfiles/05_06_Bliss_July_August_2024.pdf#page=12) | Swaminarayan Bliss, July–August 2024, used with permission |
| [Mahant Swami Maharaj speaking to an assembly with a book open in his hand](https://download.baps.org/Data/Sites/1/Media/Otherfiles/Bliss_May_June_2025___L.pdf#page=13) | Swaminarayan Bliss, May–June 2025, used with permission |
| Mahant Swami Maharaj holding a violin and bow | Used with permission |
| [Mahant Swami Maharaj raising his hand as karyakars cheer around him](https://download.baps.org/Data/Sites/1/Media/Otherfiles/Bliss_Sept_Oct__2024.pdf#page=13) | Swaminarayan Bliss, September–October 2024, used with permission |

The quick panel's motion is modeled on [BeUI Dynamic Island](https://21st.dev/@starc007/components/be-ui-dynamic-island) by @starc007, rewritten in SwiftUI. The PIN boxes are modeled on [Quarto OTP Input](https://21st.dev/@codeandchill/components/quarto-otp-input) by Code and Chill, rewritten in plain JavaScript and SwiftUI.

## Legal

- [Terms of use and license](LICENSE): free for personal use, provided as is
- [Privacy](PRIVACY.md): your records never leave your device
- [Third-party notices](THIRD-PARTY-NOTICES.md): photos, handwriting, animations and trademarks

This is a personal project. It is not made or endorsed by BAPS Swaminarayan Sanstha or Apple.
