# X-Widgets Updater

Kleine Mac-App, die XMotorGlider, XColorValue und XSwitchMap auf einmal auf einen Ethos-Sender bringt.
Sie holt die neuesten Releases von GitHub und ersetzt nur die Ordner dieser Widgets unter `scripts`, alle zusammen oder einzeln.
Unter „Repos …“ lassen sich andere Repos eintragen. Nötig ist ein Release mit einem ZIP, das ein `ethos_lua_manifest.json` enthält.
Bauen: `bash build.sh` auf dem Mac, oder GitHub Actions bei jedem Push auf diesen Branch.
