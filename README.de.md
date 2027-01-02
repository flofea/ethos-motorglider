# X-Widgets Updater [[laden]](https://github.com/flofea/ethos-xwidgets-updater/releases)

**Alle X-Widgets mit einem Klick auf deinem FrSky-Ethos-Sender.** [English](README.md)

Eine kleine Mac-App, die [XMotorGlider](https://github.com/flofea/ethos-xmotorglider), [XColorValue](https://github.com/flofea/ethos-xcolorvalue) und [XSwitchMap](https://github.com/flofea/ethos-xswitchmap) direkt aus ihren GitHub-Releases installiert und aktualisiert.

<p align="center"><img src="docs/updater.png" width="500" alt="X-Widgets Updater: Sender verbunden, ein Knopf je Widget"></p>

- Zeigt, was auf dem Sender ist und was es Neues gibt, auch Vorabversionen
- Aktualisiert ein einzelnes Widget oder alle
- Eigene Liste von Repos, siehe unten
- Ersetzt nur die Ordner dieser Widgets in `scripts`. `LOGS:` mit Logbuch, Beschriftungen und Fotos bleibt unberührt
- Sichert vorher den alten Stand und spielt ihn zurück, wenn das Kopieren scheitert

**Stand: Vorabversion.** Mit nachgestellten SD-Karten getestet, noch nicht mit einem echten Sender.

## Installieren

1. ZIP unter [Releases](https://github.com/flofea/ethos-xwidgets-updater/releases) laden, entpacken und die App in „Programme“ ziehen. Ab macOS 13, Apple-Chip oder Intel.
2. App öffnen. Sie ist nicht von Apple beglaubigt, deshalb blockiert macOS sie beim ersten Mal: Systemeinstellungen → Datenschutz & Sicherheit → **Dennoch öffnen**.
3. Sender per USB im Speichermodus anschließen, aktualisieren, auswerfen, Sender neu starten.

## Andere Repos

**Repos …** nimmt `besitzer/name` oder einen GitHub-Link. Das Repo braucht ein Release mit einem ZIP, das ein [`ethos_lua_manifest.json`](https://ethos-lua-doc.frsky-rc.com/getting-started/packaging/) enthält. Bei mehreren ZIPs nimmt die App das mit der gewählten Sprache am Ende, etwa `-de.zip`.

Trag nur Repos ein, denen du vertraust: Ihre Skripte laufen auf deinem Sender.

## Bauen

`bash build.sh` auf einem Mac mit den Xcode Command Line Tools. Zum Veröffentlichen die Nummer in `VERSION` setzen, einen Abschnitt in `Releases.md` ergänzen und den Tag `snapshot/27.1.0-devN`, `release/27.1.0-RCN` oder `release/27.1.0` anlegen. GitHub Actions baut, testet und hängt das ZIP an.

## Lizenz

Derzeit keine Open-Source-Lizenz.
