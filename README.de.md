<img src="docs/icon.svg" width="96" alt="Icon XMotorGlider">

# XMotorGlider

[English](README.md) | **Deutsch**

**Dein Flugassistent für Motorsegler** — Flugscreen und Flughistorie für Motorsegler und Segler auf **FrSky-Ethos**-Sendern mit 800x480-Display (X20-Serie).

<p align="center"><img src="docs/x20rs-de.gif" width="800" alt="XMotorGlider Flug auf einer X20RS"></p>

![Flugscreen](docs/flug-de.png)

*Simulator-Aufnahmen mit Beispielwerten, zwischen den Flugphasen gekürzt, der Sender ist eine Fotomontage. Senderfoto: © FrSky.*

## Funktionen

- **XMotorGlider Flug**: Vario mit Farbfeld, Höhe mit Barogramm über 3 Minuten, Speed, Distanz, Flugzeit, Uhrzeit, Motorzeit, Akku, Zell- und Empfängerspannung und Flugphase
- **Warnmelder** für Gyro, Motor scharf, Impeller, Akku, Zelle, Empfänger und Telemetrie. Der übrige Bildschirm wird dabei grau
- Schleppkupplung offen oder zu
- Jeder Wert hat bei allen Modellen einen festen Platz, größte und kleinste Werte stehen klein rechts oben im Feld
- **Flugbilanz** nach der Landung mit Rekorden aus dem Logbuch
- **Lipo** mit bis zu 6 Einzelzellen
- **XMotorGlider Historie**: alle Flüge des Modells mit Summen und Bestwerten
- **Antrieb:** Ohne, Motor oder Klapptriebwerk. **GPS:** Ja oder Nein
- Dunkle und helle Farben, Demo-Modus, Deutsch und Englisch

**Stand: in Entwicklung, bisher nur Vorabversionen, noch kein stabiles Release.** Im X20RS-Simulator mit Ethos 26.2.1 getestet, noch nicht auf einem echten Sender.

> **Sicherheit:** Das Widget zeigt nur an und warnt, es sperrt den Motor nicht. Die Stellung des Klapptriebwerks schätzt es aus Schaltsignal und eingestellter Fahrzeit. Eine klemmende Mechanik erkennt es nicht. Teste zuerst ohne Antriebsakku.

## Installation

1. Unter [Releases](https://github.com/flofea/ethos-xmotorglider/releases) bei der neuesten Vorabversion die Zip-Datei für deine Sprache laden: `…-de.zip` für Deutsch, `…-en.zip` für Englisch.
2. FrSky Suite → Lua library → **Install from local .zip**.
3. Sender neu starten, eine Seite mit „Vollbild“ oder „Vollbild randlos“ anlegen und das Widget wählen.
4. In den Widget-Einstellungen Antrieb, GPS und Sensoren wählen. Mit **Demo → Auto** siehst du es ohne Modell.

Speed wird in km/h erwartet, Höhe in m. Die Flüge landen in `LOGS:/xmotorglider/<Modell>.csv`.

## Anleitung

- [Einstellungen](docs/einstellungen.md): alle Felder und passende Sensoren
- [Anzeige](docs/anzeige.md): Felder, Flugphasen, Klapptriebwerk und Warnungen
- [Logbuch und Historie](docs/logbuch.md): Flugerkennung, Speicherort und CSV-Format

## Entwickeln

Basiert auf dem [Ethos-Lua-Template für VS Code](https://github.com/FrSkyRC/ethos-lua-vscode-template), dessen README die Werkzeuge erklärt.

1. Diesen Ordner in VS Code öffnen und die empfohlenen Erweiterungen installieren.
2. **Ethos: Set Simulator** → deinen Sender wählen.
3. Run and Debug → **Deploy & Launch [SIM]**.

Der Code liegt in `src/xmotorglider/`, die Texte in `i18n/`. Ein Tag wie `snapshot/27.1.0-dev1` baut und veröffentlicht die Zip-Dateien.

## Lizenz

Das Widget (`src/`, `i18n/`, `docs/`) hat derzeit keine Open-Source-Lizenz. Senderfoto in `docs/x20rs-*.gif`: © FrSky. FrSky und X20RS sind Namen von FrSky, dies ist kein offizielles FrSky-Projekt. Die Werkzeuge zum Bauen und Übertragen (`.vscode/`, `bin/`, `.github/`) stammen aus dem oben verlinkten FrSky-Template. Die Ziffern sind aus der Schrift [Saira Condensed](https://fonts.google.com/specimen/Saira+Condensed) gezeichnet (SIL Open Font License).
