# Privacy

Last updated: December 25, 2026

**In short: your records stay on your device. The maker of Antardrashti never receives them. There are no accounts, ads, analytics or tracking.**

## What the app keeps, and where

Your name, daily practices, notes, readings, reminders, settings and any photos you add are saved only on your device:

- **Mac app:** `~/Library/Application Support/Satsang Tracker/tracker.json`. macOS also keeps a few small preferences for the app.
- **Browser version:** your browser's local storage.

If you set a PIN or password, the app keeps a scrambled fingerprint of it (a hash), whether it is a PIN or a password, and how many digits a PIN has. It does not keep the PIN or password itself. **A PIN does not encrypt your records.** Someone with access to your computer account may be able to read the file above.

If you import Spotify listening history, the file is read on your device and only the plays that match your keywords are kept (song, artist, time and length).

## When the app goes online

Only the Mac app does this by itself, and only for updates:

- A few times a day it asks GitHub whether there is a newer version. If you choose to update, it downloads the new version from GitHub.
- The request contains the app's name and nothing about you or your records. As with any website, GitHub can see your internet (IP) address. See [GitHub's privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement).
- You can turn this off in **Settings → Updates**.

If you click a link, such as a photo source or a katha you saved, it opens in your browser and that website's own privacy policy applies. Downloading the app from GitHub is also covered by GitHub's policy.

## What the app asks your Mac for

- **Notifications**, only if you add reminders. The reminders are scheduled on your Mac.
- **Touch ID or your Mac password**, only if you forget your PIN. macOS does the check and tells the app yes or no. The app never sees your fingerprint or password.
- **Opening at login**, only if you turn it on.
- The quick panel notices where your cursor is so it can open near the notch. This is not recorded or sent.

## Backups and deleting

A backup you export is an ordinary, unencrypted file. Keep it somewhere safe. Your computer's own backups, such as Time Machine or iCloud, may also include your records under your settings with those services.

To delete everything, delete the app, the `Satsang Tracker` folder above, and any backups you exported. In a browser, clear the site data for the page.

## Children

The app doesn't collect anyone's information, including children's. A parent or guardian should help a child set it up.

## Changes and questions

If this changes, the date above will change and the new version will come with the app. Questions: [open an issue](https://github.com/sahajp0618-pixel/satsang-tracker/issues). Issues are public, so please leave out private details.
