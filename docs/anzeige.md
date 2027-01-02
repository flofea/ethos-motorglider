# Anzeige

[← Zur README](../README.de.md) · [Einstellungen](einstellungen.md) · [Logbuch](logbuch.md)

*Alle Bilder stammen aus dem Simulator und zeigen Beispielwerte.*

## Flugscreen

![Flugscreen mit Motor und GPS](flug-de.png)

Jedes Feld ist gleich aufgebaut: Name links oben, der aktuelle Wert groß links unten, der größte (↑) oder kleinste Wert (↓) des Flugs klein rechts oben.

| Feld | Bedeutung |
|---|---|
| **Vario** | Grün bei Steigen, rot bei starkem Sinken, dazwischen neutral. Der Balken reicht bis ±5 m/s, die Zahl geht weiter. ↑ ist das beste Steigen des Flugs, geglättet, ein einzelner Ausreißer zählt also kaum |
| **Höhe** | Aktuelle Höhe, ↑ ist die größte des Flugs, darunter der Verlauf der letzten 3 Minuten |
| **Speed** | Aktuelle Geschwindigkeit, ↑ ist die höchste des Flugs. Nur mit GPS |
| **Distanz** | Entfernung zum Modell, ↑ ist die größte des Flugs. Nur mit GPS |
| **Flugzeit** | Dauer des Flugs |
| **Uhrzeit** (Kapsel mit Uhr) | Uhrzeit des Senders |
| **Motor** | Motorlaufzeit, orange solange der Motor läuft. Nur mit Motor |
| **Akku** | Restkapazität, der Strich im Balken markiert die Reserve. Nur mit Motor |
| **Lipo** | Mit Lipo-Sensor: bis zu 6 Einzelzellen und groß die Gesamtspannung, ↓ ist die kleinste Zelle des Flugs. Ersetzt „Zelle“ und „Empfänger“. Zellen unter dem Grenzwert werden gelb oder rot |
| **Zelle** | Ohne Lipo-Sensor: Zellspannung, ↓ ist die kleinste des Flugs |
| **Empfänger** | Ohne Lipo-Sensor: Empfängerspannung, ↓ ist die kleinste des Flugs, klein daneben die Empfangsqualität. Die Warnung gibt es auch mit Lipo-Sensor |
| **Kachel rechts unten** | Flugphase und Antrieb |

### Farben im Höhenverlauf

| Farbe | Bedeutung |
|---|---|
| Orange | Motor läuft |
| Grün | Steigen |
| Rot | Sinken |
| Grau | Höhe bleibt gleich |

## Flugbilanz

![Flugbilanz nach der Landung](flugbilanz.png)

Nach der Landung zeigt das Widget anstelle von Höhe, Speed und Distanz bis zu 5 Minuten lang die größten und kleinsten Werte des Flugs. Ab dem zweiten Flug im Logbuch steht rechts oben der bisherige Bestwert (**BEST**), ein eingestellter oder übertroffener Bestwert ist grün (**REKORD**).

Die Bilanz verschwindet, sobald der Motor läuft oder sich das Modell wieder bewegt. Warnungen haben Vorrang, außer denen für Akku, Zelle und Empfänger. Bricht die Telemetrie im Flug ab, erscheint keine Bilanz.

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

![Fährt aus, bereit, läuft, Warnung](klapptriebwerk.png)

Der Ring über dem Segler ist der Impeller. Er steht immer gleich hoch, den Zustand zeigen Farbe und Pfeil. Von links:

1. **Fährt aus:** Ring und Pfeil in Orange. Beim Einfahren zeigt der Pfeil nach unten.
2. **Bereit:** Ring in Grün. Der Impeller ist draußen und steht.
3. **Läuft:** Ring in Weiß (im hellen Schema dunkel), zwei rote Bögen kreisen darum.
4. **Warnung:** Der Impeller ist an, aber nicht ganz draußen. **Motor sofort ausschalten.**

Ist das Triebwerk eingefahren und der Motor aus, siehst du die normale Flugphase. Nur in der Phase „Power“ bleibt der Segler zu sehen.

> Die Stellung ist aus Signal und Fahrzeit geschätzt. Das Widget warnt nur, es schaltet nichts ab.

## Warnungen

![Motor scharf, drei Melder, rote Warnung im Flug und 10 Sekunden später](warnungen.png)

Warnmelder stehen an der Stelle des Höhenverlaufs, höchstens drei nebeneinander, Rot zuerst. „Motor scharf“ bekommt am Boden immer einen Platz.

| Melder | Farbe | Wann |
|---|---|---|
| **IMPELLER MOTOR AUS!** | Rot | Der Impeller läuft, ohne ganz draußen zu sein. Auch die Kachel rechts unten wird rot |
| **GYRO AN** | Rot | Am Boden und in den ersten 10 Sekunden im Flug |
| **TELEMETRIE WEG** | Rot | Im Flug liefern alle Sensoren seit 1 Sekunde nichts mehr. Bleibt höchstens 60 Sekunden stehen |
| **ZELLE**, **EMPFÄNGER** | Gelb oder Rot | Die Spannung liegt 3 Sekunden lang unter dem Grenzwert aus den Einstellungen |
| **AKKU** | Gelb oder Rot | Gelb bis 10 Prozentpunkte über der Reserve, rot ab der Reserve |
| **MOTOR SCHARF** | Gelb | Modell am Boden und Motor freigegeben |
| **GYRO AUS**, **MOTOR GESPERRT** | Grau | Geprüft und in Ordnung, nur am Boden |

Der Rest des Bildschirms verliert Farbe, damit die Warnung auffällt. Werte, die zu einer Warnung gehören, bleiben farbig:

- **Gelb:** am Boden zum Teil entfärbt, im Flug gar nicht.
- **Rot:** am Boden ganz grau, im Flug für 10 Sekunden. Danach kommt die Farbe zurück, der Melder bleibt stehen. Eine neue rote Warnung entfärbt wieder.

Außerdem:

| Anzeige | Bedeutung |
|---|---|
| Zeit rot mit Minus | Der gewählte Ethos-Timer ist abgelaufen |
| `--` | Kein Sensor gewählt, Telemetrie weg oder unsinniger Wert |
| „Widget angehalten“ | Fünf interne Fehler. Das Widget hat sich abgeschaltet und zeigt nichts mehr an, bis der Sender neu startet |

> Gyro, Kupplung und Motorfreigabe kennt das Widget nur als Signal des Senders. Was Empfänger, Gyro oder Mechanik daraus machen, sieht es nicht. Alle Warnungen sind nur zu sehen, das Widget piept und spricht nicht.

## Schleppkupplung

![Kupplung zu und offen](schleppkupplung.png)

Neben der Flugzeit, sobald in den Einstellungen eine Quelle gewählt ist: links der Segler, rechts der Schlepper. Seil durchgehend bedeutet **zu**, getrennt bedeutet **offen**.
