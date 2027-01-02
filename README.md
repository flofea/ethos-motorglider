<img src="docs/icon.svg" width="96" alt="Icon XMotorGlider">

# XMotorGlider: FrSky Ethos widget for sail planes [[get it]](https://github.com/flofea/ethos-xmotorglider/releases)

**English** | [Deutsch](README.de.md)

**Your Motor Glider Flight Assistant** — flight screen and flight history for motorgliders and gliders on **FrSky Ethos** radios with an 800x480 display (X20 series).

<p align="center"><img src="docs/x20rs-en.gif" width="800" alt="XMotorGlider Flight on an X20RS"></p>

![Flight screen](docs/flight-en.png)

*Simulator recordings with example values, cut between the flight phases, the radio is a photo montage. Radio photo: © FrSky.*

## Features

- **XMotorGlider Flight**: vario with color field, altitude with a 3-minute barogram, speed, distance, flight time, clock, motor time, battery, cell and receiver voltage and flight phase
- **Warning lights** for gyro, motor armed, impeller, battery, cell, receiver and telemetry, while the rest of the screen turns gray
- Tow release open or closed
- Every value has a fixed place on all models, maximum and minimum values are shown small at the top right of each field
- **Flight summary** after landing with records from the flight log
- **LiPo** with up to 6 single cells
- **XMotorGlider History**: every flight of the model, with totals and best values
- **Propulsion:** none, motor or retractable engine. **GPS:** yes or no
- Dark and light colors, demo mode, English and German

**Status: in development, snapshots only, no stable release yet.** Tested in the X20RS simulator with Ethos 26.2.1, not yet on a real radio.

> **Safety:** the widget only displays and warns, it does not lock the motor. The position of a retractable engine is estimated from the switch signal and the configured travel time. A jammed mechanism is not detected. Test without the drive battery first.

## Install

1. Download the zip for your language from the newest snapshot under [Releases](https://github.com/flofea/ethos-xmotorglider/releases): `…-en.zip` for English, `…-de.zip` for German.
2. FrSky Suite → Lua library → **Install from local .zip**.
3. Restart the radio, add a screen with the layout "Full screen" or "Full screen borderless" and choose the widget.
4. In the widget settings choose propulsion, GPS and your sensors. Set **Demo** to "Auto" to see it without a model.

Speed is expected in km/h, altitude in m. Flights are saved to `LOGS:/xmotorglider/<model>.csv`.

## Documentation

The detailed manual is in German for now: [settings](docs/einstellungen.md), [display](docs/anzeige.md), [logbook](docs/logbuch.md).

## Develop

Based on the [Ethos Lua VS Code template](https://github.com/FrSkyRC/ethos-lua-vscode-template), whose README explains the tools.

1. Open this folder in VS Code and install the recommended extensions.
2. **Ethos: Set Simulator** → choose your radio.
3. Run and Debug → **Deploy & Launch [SIM]**.

The code is in `src/xmotorglider/`, the texts are in `i18n/`. A tag such as `snapshot/27.1.0-dev1` builds and publishes the zips.

## License

The widget (`src/`, `i18n/`, `docs/`) currently has no open-source license. The radio photo in `docs/x20rs-*.gif` is © FrSky. FrSky and X20RS are names of FrSky; this is not an official FrSky project. The build and deploy tooling (`.vscode/`, `bin/`, `.github/`) comes from the FrSky template linked above. The digits are drawn from the [Saira Condensed](https://fonts.google.com/specimen/Saira+Condensed) typeface (SIL Open Font License).
