# Anzeige

[← Zur README](../README.de.md) · [Einstellungen](einstellungen.md) · [Logbuch](logbuch.md)

*Alle Bilder stammen aus dem Simulator und zeigen Beispielwerte.*

## Flugscreen

![Flugscreen mit Motor und GPS](flug-de.png)

| Feld | Bedeutung |
|---|---|
| **Vario** | Grün bei Steigen, rot bei starkem Sinken, dazwischen neutral. Der Balken reicht bis ±5 m/s, die Zahl geht weiter. **Max** ist das beste Steigen des Flugs, geglättet, ein einzelner Ausreißer zählt also kaum |
| **Höhe** | Aktuelle Höhe, links daneben die größte Höhe des Flugs (**Max**), darunter der Verlauf der letzten 3 Minuten. Ab 1000 m wird die Zahl etwas kleiner |
| **Speed** | Aktuelle Geschwindigkeit, rechts daneben die höchste des Flugs (**Max**). Nur mit GPS |
| **Distanz** | Entfernung zum Modell. Nur mit GPS |
| **Flugzeit** | Dauer des Flugs |
| **Uhrzeit** | Uhrzeit des Senders |
| **Motor** | Motorlaufzeit, orange solange der Motor läuft. Nur mit Motor |
| **Akku** | Restkapazität, der Strich im Balken markiert die Reserve. Nur mit Motor |
| **Zelle** | Zellspannung |
| **Empfänger** | Empfängerspannung, klein daneben die Empfangsqualität |
| **Kachel rechts unten** | Flugphase und Antrieb |

### Farben im Höhenverlauf

| Farbe | Bedeutung |
|---|---|
| Orange | Motor läuft |
| Grün | Steigen |
| Rot | Sinken |
| Grau | Höhe bleibt gleich |

## Varianten

Jeder Wert hat einen festen Platz, egal welches Modell geladen ist. Was ein Modell nicht hat, bleibt leer. Was erscheint, bestimmen die Einstellungen **Antrieb** und **GPS**, nicht die Sensoren.

### Mit Motor, ohne GPS

![Mit Motor, ohne GPS](ohne-gps.png)

Ohne GPS entfallen Speed und Distanz. Den Platz bekommen die Höhe und ihr Verlauf.

### Ohne Motor, mit GPS

![Ohne Motor, mit GPS](ohne-motor.png)

Ohne Motor bleibt die Spalte mit Motorzeit und Akku leer.

### Ohne Motor, ohne GPS

![Ohne Motor, ohne GPS](ohne-motor-ohne-gps.png)

## Flugphasen

![Flugphasen](phasen.png)

Das Widget zeigt den Namen der aktiven Ethos-Flugphase. Farbe und Symbol wählt es nach Wörtern im Namen, Groß- und Kleinschreibung ist egal. Der erste Treffer von oben zählt:

| Symbol | Wörter im Namen |
|---|---|
| Landung | `land`, `butter`, `brems`, `crow` |
| Thermik | `therm`, `kreis` |
| Speed | `speed`, `schnell`, `race` |
| Cruise | `cruise`, `streck`, `reise`, `dist` |
| Power | `power`, `motor` |
| Start | `start`, `steig`, `climb`, `launch` |
| Normal | alles andere |

„Motorstart“ bekommt also das Power-Symbol, „Startphase“ das Start-Symbol.

## Motor

![Motor steht, läuft, gesperrt](motor.png)

In der Phase „Power“, von links: Motor steht, Motor läuft, Motor gesperrt.

Ist unter „Motor scharf“ eine Quelle gewählt, zeigt ein Schild neben der Motorzeit **SCHARF** oder **GESPERRT**.

## Klapptriebwerk

![Fährt aus, draußen, läuft, Warnung](klapptriebwerk.png)

Von links:

1. **Fährt aus:** Impeller und Pfeil in Orange. Beim Einfahren zeigt der Pfeil nach unten.
2. **Draußen:** Der Impeller steht.
3. **Läuft:** Der Impeller dreht sich.
4. **Warnung:** Der Impeller ist an, aber nicht ganz draußen. **Motor sofort ausschalten.**

Ist das Triebwerk eingefahren und der Motor aus, siehst du die normale Flugphase. Nur in der Phase „Power“ bleibt der Segler zu sehen.

> Die Stellung ist aus Signal und Fahrzeit geschätzt. Das Widget warnt nur, es schaltet nichts ab.

## Warnungen

| Anzeige | Bedeutung |
|---|---|
| Gelb-schwarzes Band „MOTOR SCHARF“ | Modell am Boden und Motor freigegeben |
| Kachel in Koralle mit Warndreieck | Impeller läuft, ohne ganz draußen zu sein |
| Akku orange | Höchstens 10 Prozentpunkte über der Reserve |
| Akku rot | Reserve erreicht |
| Zeit rot mit Minus | Der gewählte Ethos-Timer ist abgelaufen |
| `--` | Kein Sensor gewählt, Telemetrie weg oder unsinniger Wert |
| „Widget angehalten“ | Fünf interne Fehler. Das Widget hat sich abgeschaltet und zeigt nichts mehr an, bis der Sender neu startet |

![Warnband Motor scharf](warnband.png)

Das Band braucht eine Quelle bei „Motor scharf“. Alle Warnungen sind nur zu sehen, das Widget piept und spricht nicht.
