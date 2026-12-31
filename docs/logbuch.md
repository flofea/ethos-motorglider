# Logbuch und Historie

[← Zur README](../README.md#deutsch) · [Einstellungen](einstellungen.md) · [Anzeige](anzeige.md)

![Historie](historie.png)

*Simulator-Screenshot mit Beispielflügen.*

Das Widget **Motorsegler Flug** speichert jeden Flug, **Motorsegler Historie** zeigt sie an. Der neueste Flug steht oben, geblättert wird mit Drehrad oder Wischen. Bestwerte sind grün, ein Restakku unter 30 % ist rot.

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

Diese Wartezeit zählt nicht zur Flugzeit. Gespeichert wird erst **nach** der Wartezeit.

> **Lass den Sender nach der Landung noch an**, bis der Flug in der Historie steht. Schaltest du ihn vorher aus, fehlt der Flug.

Bricht die Telemetrie im Flug länger als 15 Sekunden ab, speichert das Widget den Flug. Danach zählt es einen neuen, sobald die Startbedingung wieder erfüllt ist.

## Wo liegen die Daten?

Pro Modell gibt es eine Datei: `LOGS:/motorsegler/<Modellname>.csv`

- Zeichen außer Buchstaben ohne Umlaut, Ziffern, `-` und `_` werden im Dateinamen durch `_` ersetzt.
- **Modell umbenannt?** Dann beginnt eine neue Datei. Benenne die alte passend um, wenn du sie weiterführen willst.
- **Flug löschen?** Entferne die Zeile am Computer mit einem Texteditor.

Ältere Versionen speicherten in `scripts/motorsegler/`. Diese Dateien kopiert das Widget beim ersten Zugriff automatisch, solange es am neuen Ort noch keine gibt.

> **Vor dem Update von einer älteren Version:** Sichere die CSV-Dateien aus `scripts/motorsegler/`. Beim Übertragen aus VS Code werden fremde Dateien in diesem Ordner gelöscht.

## Aufbau der CSV

Die Werte sind mit Semikolon getrennt, Dezimalzeichen ist der Punkt.

```csv
nr;datum;zeit;dauer_s;max_hoehe;max_speed;steigen;motor_s;starts;akku_start;akku_ende
7;15.11.;13:15;3725;512;142;5.6;40;1;99;78
```

| Spalte | Bedeutung |
|---|---|
| `nr` | Laufende Nummer |
| `datum`, `zeit` | Start des Flugs, ohne Jahr |
| `dauer_s` | Flugdauer in Sekunden |
| `max_hoehe` | Größte Höhe in m |
| `max_speed` | Höchste Geschwindigkeit in km/h, ohne Speed-Sensor 0 |
| `steigen` | Bestes geglättetes Steigen in m/s |
| `motor_s` | Motorlaufzeit in Sekunden |
| `starts` | Wie oft der Motor eingeschaltet wurde |
| `akku_start`, `akku_ende` | Restkapazität in Prozent, leer ohne Sensor |

Ein gewählter Flugtimer oder Motortimer ändert nur die Anzeige. Im Logbuch steht immer die eigene Zählung des Widgets.
