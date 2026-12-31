# Logbuch und Historie

[← Zur README](../README.de.md) · [Einstellungen](einstellungen.md) · [Anzeige](anzeige.md)

![Historie](historie.png)

*Simulator-Screenshot mit Beispielflügen.*

Das Widget **Motorsegler Flug** speichert jeden Flug, **Motorsegler Historie** zeigt sie an. Der neueste Flug steht oben, geblättert wird mit Drehrad oder Wischen. Die Liste zeigt die letzten 1000 Flüge, die Summen oben zählen alle. Flüge aus dem laufenden Jahr stehen mit Datum und Uhrzeit da, ältere mit Datum und Jahr. Bestwerte sind grün, ein Restakku unter 30 % ist rot.

> Gespeichert wird nur, wenn „Motorsegler Flug“ auf einer Seite des Modells eingerichtet ist und Höhe oder Speed zugewiesen sind.

## Wann beginnt und endet ein Flug?

**Start:** 2 Sekunden lang mehr als 20 km/h oder mehr als 15 m über dem Boden.

**Landung:** Alle Bedingungen einer Zeile müssen so lange durchgehend erfüllt sein.

| Fall | Bedingung | Dauer |
|---|---|---|
| Mit Speed | unter 5 km/h und Vario unter ±0,5 m/s | 15 s |
| Ohne Speed, nahe der Starthöhe | Höhe schwankt weniger als 1,5 m, Vario unter ±0,5 m/s, Motor aus | 20 s |
| Ohne Speed, über 15 m darüber (Hang) | dieselbe Bedingung | 60 s |
| Telemetrie weg | weder Höhe noch Speed vorhanden | 15 s |

Diese Wartezeit zählt nicht zur Flugzeit. Danach steht der Flug in der Historie.

**Sender früher ausgeschaltet?** Das macht nichts: Im Flug sichert das Widget alle 10 Sekunden einen Zwischenstand und noch einmal etwa 2 Sekunden nach dem Aufsetzen. Beim nächsten Einschalten mit demselben Modell trägt es den Flug nach. Schaltest du mitten im Flug oder direkt beim Aufsetzen aus, können die letzten 10 Sekunden fehlen. In den ersten rund 10 Sekunden nach dem Start gibt es noch keinen Zwischenstand.

Bricht die Telemetrie im Flug länger als 15 Sekunden ab, speichert das Widget den Flug. Danach zählt es einen neuen, sobald die Startbedingung wieder erfüllt ist.

## Wo liegen die Daten?

Pro Modell gibt es eine Datei: `LOGS:/motorsegler/<Modellname>.csv`

- Zeichen außer Buchstaben ohne Umlaut, Ziffern, `-` und `_` werden im Dateinamen durch `_` ersetzt.
- **Modell umbenannt?** Dann beginnt eine neue Datei. Benenne die alte passend um, wenn du sie weiterführen willst.
- Während eines Flugs liegt daneben `<Modellname>.csv.tmp` mit dem Zwischenstand. Die Datei verschwindet von selbst.
- **Flug löschen?** Entferne die Zeile am Computer mit einem Texteditor.

Ältere Versionen speicherten in `scripts/motorsegler/`. Diese Dateien kopiert das Widget beim ersten Zugriff automatisch, solange es am neuen Ort noch keine gibt.

> **Vor dem Update von einer älteren Version:** Sichere die CSV-Dateien aus `scripts/motorsegler/`. Beim Übertragen aus VS Code werden fremde Dateien in diesem Ordner gelöscht.

## Aufbau der CSV

Die Werte sind mit Semikolon getrennt, Dezimalzeichen ist der Punkt.

```csv
nr;datum;zeit;dauer_s;max_hoehe;max_speed;steigen;motor_s;starts;akku_start;akku_ende
7;2026-11-15;13:15;3725;512;142;5.6;40;1;99;78
```

| Spalte | Bedeutung |
|---|---|
| `nr` | Laufende Nummer |
| `datum`, `zeit` | Start des Flugs, Datum als Jahr-Monat-Tag |
| `dauer_s` | Flugdauer in Sekunden |
| `max_hoehe` | Größte Höhe in m |
| `max_speed` | Höchste Geschwindigkeit in km/h, ohne Speed-Sensor 0 |
| `steigen` | Bestes geglättetes Steigen in m/s |
| `motor_s` | Motorlaufzeit in Sekunden |
| `starts` | Wie oft der Motor eingeschaltet wurde |
| `akku_start`, `akku_ende` | Restkapazität in Prozent, leer ohne Sensor |

Einträge aus Versionen vor 0.2.0 haben kein Jahr, etwa `15.11.`. Sie bleiben unverändert und werden wie bisher angezeigt. Du kannst das Jahr am Computer nachtragen.

Ein gewählter Flugtimer oder Motortimer ändert nur die Anzeige. Im Logbuch steht immer die eigene Zählung des Widgets.
