# Einstellungen

[← Zur README](../README.de.md) · [Anzeige](anzeige.md) · [Logbuch](logbuch.md)

**So kommst du hin:** Taste **DISP** drücken, dann das Widget antippen. Die Einstellungen gelten für das aktuelle Modell und werden mit ihm gespeichert.

![Einstellungsmenü](einstellungen.png)

**Antrieb** und **GPS** stehen immer offen, alles andere liegt in Gruppen. Eine Gruppe klappt beim Antippen auf. Ganz unten steht die **Version** des Widgets. „Entwicklungsstand“ steht dort, wenn die Dateien nicht aus einem fertigen ZIP stammen.

## Schnellstart

1. **Antrieb** und **GPS** passend zum Modell wählen. Felder, die nicht dazu passen, sind danach gesperrt.
2. Unter **Messwerte**: **Vario**, **Höhe** und **Zellspannung** zuweisen, mit GPS auch **Speed** und **Distanz**.
3. Mit Motor, unter **Motor & Akku**: **Akku %** und **Motor** zuweisen.
4. Unter **Gyro & Kupplung**: **Gyro** und **Schleppkupplung** zuweisen, falls vorhanden. Beide Stellungen am Boden durchschalten und mit der Anzeige vergleichen.
5. Unter **Warnungen**: Grenzwerte für Zelle und Empfänger eintragen. Ohne Werte gibt es dafür keine Warnung.
6. Mit Klapptriebwerk, auch unter **Motor & Akku**: **Triebwerk ausfahren** zuweisen und beide **Fahrzeiten** stoppen und eintragen.

Ein Feld ohne Sensor zeigt `--`, ebenso ein Telemetriesensor ohne Verbindung.

## Alle Einstellungen

### Immer offen

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Antrieb | Motor | Ohne, Motor oder Klapptriebwerk |
| GPS | Ja | Bei „Nein“ entfallen Speed und Distanz, Höhe und Verlauf werden größer |

### Messwerte

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Vario | – | Steigen und Sinken in m/s |
| Höhe | – | Höhe in m |
| Speed | – | Geschwindigkeit in **km/h**, nur mit GPS |
| Distanz | – | Entfernung in m, nur mit GPS |
| Flugtimer | – | Optional: zeigt einen Ethos-Timer statt der eigenen Flugzeit |
| Lipo-Sensor | – | Optional: Sensor mit Einzelzellen wie FLVSS oder MLVSS. Ersetzt Zelle und Empfänger im Bild, die Grenzwerte für die Zelle gelten dann für die schwächste |
| Zellspannung | – | Spannung in V, wenn kein Lipo-Sensor gewählt ist |
| Empfängerspannung | `RxBatt`, falls vorhanden | Spannung in V |
| Signal | `RSSI`, falls vorhanden | Empfangsqualität, mit der Einheit des Sensors |

> Das Widget rechnet keine Einheiten um. Liefert der Speed-Sensor zum Beispiel Knoten, stimmen Anzeige und Flugerkennung nicht.

### Warnungen

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Zelle gelb / rot unter | 0 (aus) | Zwei Grenzwerte in V: links gelb, rechts rot |
| Empfänger gelb / rot unter | 0 (aus) | Zwei Grenzwerte in V: links gelb, rechts rot |

### Motor & Akku

Gesperrt bei Antrieb „Ohne“. Die letzten drei Felder gehören zum Klapptriebwerk und sind nur damit offen.

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Akku % | – | Restkapazität in Prozent |
| Reserve | 30 % | Ab hier wird der Akku rot, ab 10 Punkten darüber gelb |
| Motor (Kanal/Schalter/Strom) | – | Woran das Widget erkennt, dass der Motor läuft |
| Motor an über | 0 | Der Motor gilt als laufend, wenn die Quelle über diesem Wert liegt |
| Motor scharf | – | Optional: Quelle für die Motorfreigabe. Über 0 bedeutet scharf, sonst gesperrt |
| Motortimer | – | Optional: zeigt einen Ethos-Timer statt der eigenen Motorzeit |

**Motor an über:** Für Schalter und Kanäle passt meist 0. Ein Stromsensor zeigt oft auch im Leerlauf etwas an, dort ist ein Wert wie 2 (Ampere) sinnvoller.

**Klapptriebwerk**, in derselben Gruppe:

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Triebwerk ausfahren | – | Kanal oder Schalter der Mechanik. Über 0 bedeutet ausfahren |
| Fahrzeit ausfahren | 3,0 s | Zeit von ganz drin bis ganz draußen, 0,5 bis 30 s |
| Fahrzeit einfahren | 3,0 s | Zeit von ganz draußen bis ganz drin, 0,5 bis 30 s |

> **Achtung:** Das Widget misst die Stellung nicht, es schätzt sie aus Signal und Fahrzeit. Stell die Zeiten eher etwas länger ein. Eine klemmende Mechanik erkennt es nicht, und es sperrt den Motor nicht. Probier alles zuerst ohne Antriebsakku aus.

### Gyro & Kupplung

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Gyro (Kanal/Schalter) | – | Optional: woran das Widget erkennt, dass der Gyro an ist |
| Gyro an, wenn Quelle | über Schwelle | Über oder unter der Schwelle, oder in beide Richtungen davon entfernt (für Gain-Kanäle, bei denen die Mitte „aus“ ist) |
| Gyro-Schwelle | 0 | Bei „in beide Richtungen“ einen kleinen Abstand zur Mitte eintragen |
| Schleppkupplung | – | Optional: Kanal oder Schalter der Kupplung |
| Kupplung offen | über 0 | Über 0 oder unter 0, je nach Laufrichtung |

### Anzeige

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Vario grün ab | 0,2 m/s | Ab diesem Steigen wird das Variofeld grün |
| Vario rot ab | -1,0 m/s | Ab diesem Sinken wird es rot |
| Farben | Auto | Auto folgt dem Ethos-Design, sonst fest Dunkel oder Hell |

### Demo

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Demo | Aus | Auto oder Manuell, siehe [unten](#demo-benutzen) |
| Demo manuell: Vario | Gyro Y | Quelle für Steigen und Sinken in der manuellen Demo |
| Demo manuell: Speed | Gyro X | Quelle für den Speed in der manuellen Demo |

Das Widget **Motorsegler Historie** hat nur die Einstellung „Farben“.

## Demo benutzen

- **Auto:** Ein Rundflug von etwa 95 Sekunden läuft in Schleife. Auch Flugphase und Motor sind simuliert. Ist unter „Motor scharf“ eine Quelle gewählt, zeigt das Schild den **echten** Zustand. Ohne Quelle zeigt die Demo nur „scharf“, nie „gesperrt“.
- **Manuell:** Du fliegst durch Kippen des Senders oder mit einer eigenen Quelle. Flugphase, Motor und Motorfreigabe sind echt.

Ein Schild „DEMO“ im Variofeld kennzeichnet die Werte, und ins Logbuch gelangen sie nie. Erkennt das Widget einen echten Start, zeigt es sofort die echten Werte.

> **Vor dem Fliegen ausschalten.** Bis zur Starterkennung siehst du sonst Fantasiewerte, auch beim Akku.
