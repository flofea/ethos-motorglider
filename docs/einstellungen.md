# Einstellungen

[← Zur README](../README.de.md) · [Anzeige](anzeige.md) · [Logbuch](logbuch.md)

**So kommst du hin:** Taste **DISP** drücken, dann das Widget antippen. Die Einstellungen gelten für das aktuelle Modell und werden mit ihm gespeichert.

![Einstellungsmenü](einstellungen.png)

## Schnellstart

1. **Antrieb** und **GPS** passend zum Modell wählen. Felder, die nicht dazu passen, sind danach gesperrt.
2. **Vario** und **Höhe** zuweisen, mit GPS auch **Speed** und **Distanz**.
3. Mit Motor: **Akku %**, **Zellspannung** und **Motor** zuweisen.
4. Mit Klapptriebwerk: **Triebwerk ausfahren** zuweisen und beide **Fahrzeiten** stoppen und eintragen.

Ein Feld ohne Sensor zeigt `--`, ebenso ein Telemetriesensor ohne Verbindung.

## Alle Einstellungen

### Modell

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Antrieb | Motor | Ohne, Motor oder Klapptriebwerk |
| GPS | Ja | Bei „Nein“ ersetzen Flugzeit und Höhengewinn die Felder Speed und Distanz |

### Sensoren für alle Modelle

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Vario | – | Steigen und Sinken in m/s |
| Höhe | – | Höhe in m |
| Speed | – | Geschwindigkeit in **km/h**, nur mit GPS |
| Distanz | – | Entfernung in m, nur mit GPS |
| Flugtimer | – | Optional: zeigt einen Ethos-Timer statt der eigenen Flugzeit |
| Empfängerspannung | `RxBatt`, falls vorhanden | Spannung in V |
| Signal | `RSSI`, falls vorhanden | Empfangsqualität, mit der Einheit des Sensors |

> Das Widget rechnet keine Einheiten um. Liefert der Speed-Sensor zum Beispiel Knoten, stimmen Anzeige und Flugerkennung nicht.

### Motor

Gesperrt bei Antrieb „Ohne“.

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Akku % | – | Restkapazität in Prozent |
| Reserve | 30 % | Ab hier wird der Akku rot, ab 10 Punkten darüber orange |
| Zellspannung | – | Spannung in V |
| Motor (Kanal/Schalter/Strom) | – | Woran das Widget erkennt, dass der Motor läuft |
| Motor an über | 0 | Der Motor gilt als laufend, wenn die Quelle über diesem Wert liegt |
| Motor scharf | – | Optional: Quelle für die Motorfreigabe. Über 0 bedeutet scharf, sonst gesperrt |
| Motortimer | – | Optional: zeigt einen Ethos-Timer statt der eigenen Motorzeit |

**Motor an über:** Für Schalter und Kanäle passt meist 0. Ein Stromsensor zeigt oft auch im Leerlauf etwas an, dort ist ein Wert wie 2 (Ampere) sinnvoller.

### Klapptriebwerk

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Triebwerk ausfahren | – | Kanal oder Schalter der Mechanik. Über 0 bedeutet ausfahren |
| Fahrzeit ausfahren | 3,0 s | Zeit von ganz drin bis ganz draußen, 0,5 bis 30 s |
| Fahrzeit einfahren | 3,0 s | Zeit von ganz draußen bis ganz drin, 0,5 bis 30 s |

> **Achtung:** Das Widget misst die Stellung nicht, es schätzt sie aus Signal und Fahrzeit. Stell die Zeiten eher etwas länger ein. Eine klemmende Mechanik erkennt es nicht, und es sperrt den Motor nicht. Probier alles zuerst ohne Antriebsakku aus.

### Darstellung und Demo

| Einstellung | Standard | Bedeutung |
|---|---|---|
| Vario grün ab | 0,2 m/s | Ab diesem Steigen wird das Variofeld grün |
| Vario rot ab | -1,0 m/s | Ab diesem Sinken wird es rot |
| Farben | Auto | Auto folgt dem Ethos-Design, sonst fest Dunkel oder Hell |
| Demo | Aus | Auto oder Manuell, siehe unten |
| Demo manuell: Vario | Gyro Y | Quelle für Steigen und Sinken in der manuellen Demo |
| Demo manuell: Speed | Gyro X | Quelle für den Speed in der manuellen Demo |

Das Widget **Motorsegler Historie** hat nur die Einstellung „Farben“.

## Demo

- **Auto:** Ein Rundflug von etwa 95 Sekunden läuft in Schleife. Auch Flugphase und Motor sind simuliert. Ist unter „Motor scharf“ eine Quelle gewählt, zeigt das Schild den **echten** Zustand. Ohne Quelle zeigt die Demo nur „scharf“, nie „gesperrt“.
- **Manuell:** Du fliegst durch Kippen des Senders oder mit einer eigenen Quelle. Flugphase, Motor und Motorfreigabe sind echt.

Ein orangefarbenes Feld „DEMO“ kennzeichnet die Werte, und ins Logbuch gelangen sie nie. Erkennt das Widget einen echten Start, zeigt es sofort die echten Werte.

> **Vor dem Fliegen ausschalten.** Bis zur Starterkennung siehst du sonst Fantasiewerte, auch beim Akku.
