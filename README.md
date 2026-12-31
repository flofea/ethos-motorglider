# ethos-motorglider

Flight screen and flight history for motorgliders and gliders on **FrSky Ethos** radios with an 800x480 display (X20 series).

*Deutsche Anleitung [weiter unten](#deutsch).*

<p align="center"><img src="docs/x20rs-en.webp" width="640" alt="Motorglider Flight on an X20RS"></p>

![Flight screen](docs/flight-en.png)

*Simulator screenshots with example values, the radio is a photo montage.*

## Features

- **Motorglider Flight**: vario with color field, altitude with a 3-minute barogram, speed, distance, battery, cell voltage, motor time and flight phase
- **Motorglider History**: every flight of the model, with totals and best values
- **Propulsion:** none, motor or retractable engine. **GPS:** yes or no
- Dark and light colors, demo mode, English and German

**Status: in development, no release yet.** Tested in the X20RS simulator with Ethos 26.2.1, not yet on a real radio.

> **Safety:** the widget only displays and warns, it does not lock the motor. The position of a retractable engine is estimated from the switch signal and the configured travel time. A jammed mechanism is not detected. Test without the drive battery first.

## Install

1. There is no ready-made package yet. Build the zips with `python3 bin/package/build_package.py --all-langs`, they end up in `dist/`.
2. FrSky Suite → Lua library → **Install from local .zip**.
3. Restart the radio, add a screen with the layout "Full screen" or "Full screen borderless" and choose the widget.
4. In the widget settings choose propulsion, GPS and your sensors. Set **Demo** to "Auto" to see it without a model.

Speed is expected in km/h, altitude in m. Flights are saved to `LOGS:/motorsegler/<model>.csv`.

## Documentation

The detailed manual is in German for now: [settings](docs/einstellungen.md), [display](docs/anzeige.md), [logbook](docs/logbuch.md).

## Develop

Based on the [Ethos Lua VS Code template](https://github.com/FrSkyRC/ethos-lua-vscode-template), whose README explains the tools.

1. Open this folder in VS Code and install the recommended extensions.
2. **Ethos: Set Simulator** → choose your radio.
3. Run and Debug → **Deploy & Launch [SIM]**.

The code is in `src/motorsegler/`, the texts are in `i18n/`. A tag such as `release/1.0.0` builds and publishes the zips.

---

## Deutsch

<p align="center"><img src="docs/x20rs-de.webp" width="640" alt="Motorsegler Flug auf einer X20RS"></p>

![Flugscreen](docs/flug-de.png)

*Simulator-Screenshots mit Beispielwerten, der Sender ist eine Fotomontage.*

- **Motorsegler Flug**: Vario mit Farbfeld, Höhe mit Barogramm über 3 Minuten, Speed, Distanz, Akku, Zellspannung, Motorzeit und Flugphase
- **Motorsegler Historie**: alle Flüge des Modells mit Summen und Bestwerten
- **Antrieb:** Ohne, Motor oder Klapptriebwerk. **GPS:** Ja oder Nein

**Stand: in Entwicklung, noch kein Release.** Im X20RS-Simulator mit Ethos 26.2.1 getestet, noch nicht auf einem echten Sender.

> **Sicherheit:** Das Widget zeigt nur an und warnt, es sperrt den Motor nicht. Die Stellung des Klapptriebwerks schätzt es aus Schaltsignal und eingestellter Fahrzeit. Eine klemmende Mechanik erkennt es nicht. Teste zuerst ohne Antriebsakku.

**Anleitung**

- [Einstellungen](docs/einstellungen.md): alle Felder und passende Sensoren
- [Anzeige](docs/anzeige.md): Felder, Flugphasen, Klapptriebwerk und Warnungen
- [Logbuch und Historie](docs/logbuch.md): Flugerkennung, Speicherort und CSV-Format

**Installation**

1. Ein fertiges Paket gibt es noch nicht. `python3 bin/package/build_package.py --lang de` baut die Zip-Datei im Ordner `dist/`.
2. FrSky Suite → Lua library → **Install from local .zip**.
3. Sender neu starten, eine Seite mit „Vollbild“ oder „Vollbild randlos“ anlegen und das Widget wählen.
4. In den Widget-Einstellungen Antrieb, GPS und Sensoren wählen. Mit **Demo → Auto** siehst du es ohne Modell.

Speed wird in km/h erwartet, Höhe in m. Die Flüge landen in `LOGS:/motorsegler/<Modell>.csv`. Logbücher älterer Versionen werden automatisch dorthin kopiert.

## License

The widget (`src/`, `i18n/`, `docs/`) is released under the [MIT License](LICENSE), except for the radio photo in `docs/x20rs-*.webp`. FrSky and X20RS are names of FrSky; this is not an official FrSky project. The build and deploy tooling (`.vscode/`, `bin/`, `.github/`) comes from the FrSky template linked above. The digits are drawn from the [Saira Condensed](https://fonts.google.com/specimen/Saira+Condensed) typeface (SIL Open Font License).
