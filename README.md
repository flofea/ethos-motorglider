# X-Widgets Updater [[get it]](https://github.com/flofea/ethos-xwidgets-updater/releases)

**All X widgets on your FrSky Ethos radio with one click.** [Deutsch](README.de.md)

A small Mac app that installs and updates [XMotorGlider](https://github.com/flofea/ethos-xmotorglider), [XColorValue](https://github.com/flofea/ethos-xcolorvalue) and [XSwitchMap](https://github.com/flofea/ethos-xswitchmap) directly from their GitHub releases.

<p align="center"><img src="docs/updater.png" width="500" alt="X-Widgets Updater: radio connected, one button per widget"></p>

- Shows what is on the radio and what is new, preview versions included
- Updates a single widget or all of them
- Your own list of repos, see below
- Replaces only the folders of these widgets in `scripts`. `LOGS:` with flight logs, labels and photos is never touched
- Backs up the old version first and restores it if copying fails

**Status: preview version.** Tested with simulated SD cards, not yet with a real radio. The interface is in German.

## Install

1. Download the zip from [Releases](https://github.com/flofea/ethos-xwidgets-updater/releases), unzip it and move the app to Applications. macOS 13 or newer, Apple silicon or Intel.
2. Open it. The app is not notarized by Apple, so macOS blocks it the first time: System Settings → Privacy & Security → **Open Anyway**.
3. Connect the radio by USB in storage mode, update, eject, restart the radio.

## Other repos

**Repos …** takes `owner/name` or a GitHub link. The repo needs a release with a zip that contains an [`ethos_lua_manifest.json`](https://ethos-lua-doc.frsky-rc.com/getting-started/packaging/). With several zips, the app takes the one ending in the chosen language, such as `-de.zip`.

Only add repos you trust: their scripts run on your radio.

## Build

`bash build.sh` on a Mac with the Xcode command line tools. To publish, set the number in `VERSION`, add a section to `Releases.md` and create the tag `snapshot/27.1.0-devN`, `release/27.1.0-RCN` or `release/27.1.0`. GitHub Actions builds, tests and attaches the zip.

## License

No open source license at the moment.
