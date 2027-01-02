#!/bin/bash
# Prüft die App ohne Fenster an FAT32-Abbildern, die wie eine Senderkarte aussehen.
set -euo pipefail
cd "$(dirname "$0")"
BIN="$PWD/build/X-Widgets Updater.app/Contents/MacOS/XWidgetsUpdater"
T=$(mktemp -d); S=/Volumes/TESTSD; mkdir -p shots
state() { (cd $S && find scripts logs -type f | sort | xargs shasum); }
fail() { echo "TEST FEHLGESCHLAGEN: $*"; exit 1; }
"$BIN" --snapshot shots/1-ohne-sender.png
"$BIN" --install de && fail "ohne Sender gelaufen" || true
hdiutil create -quiet -size 64m -fs "MS-DOS FAT32" -volname TESTSD $T/a.dmg; hdiutil attach -quiet $T/a.dmg
touch $S/sdcard.cpuid; mkdir -p $S/scripts/{xswitchmap,fremd} $S/logs/{xswitchmap,xmotorglider}
echo alt > $S/scripts/xswitchmap/main.lua; echo weg > $S/scripts/xswitchmap/alt.lua; echo f > $S/scripts/fremd/main.lua
echo mein > $S/logs/xswitchmap/a.txt; echo flug > $S/logs/xmotorglider/m.csv
before=$(cd $S && shasum logs/*/* scripts/fremd/main.lua)
"$BIN" --snapshot shots/2-veraltet.png
a=$(state); XW_API=https://api.github.com/repos/flofea/gibtsnicht "$BIN" --install de && fail "Fehler nicht gemeldet" || true
[ "$a" = "$(state)" ] || fail "bei Downloadfehler geändert"
"$BIN" --install de | tee $T/1; [ "$(grep -c installed $T/1)" = 3 ] || fail "nicht alle installiert"
[ "$before" = "$(cd $S && shasum logs/*/* scripts/fremd/main.lua)" ] || fail "fremde Dateien geändert"
[ ! -e $S/scripts/xswitchmap/alt.lua ] || fail "alte Datei blieb"
[ -z "$(find $S/scripts -name '._*')" ] || { find $S/scripts -name '._*' | head; fail "._-Dateien auf der Karte"; }
find "$HOME/Library/Application Support/X-Widgets" -name alt.lua | grep -q . || fail "keine Sicherung"
touch $S/scripts/xcolorvalue/lib/init.luac
"$BIN" --install de | tee $T/2; [ "$(grep -c current $T/2)" = 3 ] || fail "zweiter Lauf nicht aktuell"
"$BIN" --snapshot shots/3-aktuell.png
"$BIN" --install en | tee $T/3; grep -q 'lang = "en"' $S/scripts/xswitchmap/build_info.lua || fail "Sprache"
# Karte zu voll: alter Stand muss zurückkommen
echo kaputt >> $S/scripts/xmotorglider/main.lua; rm -rf $S/scripts/xmotorglider/phasen; a=$(state)
dd if=/dev/zero of=$S/voll bs=64k 2>/dev/null || true
"$BIN" --install en | tee $T/4 && fail "volle Karte nicht gemeldet" || true
grep -q "Der alte Stand ist wieder drauf" $T/4 || fail "volle Karte: falsche Meldung"
[ "$a" = "$(state)" ] || fail "alter Stand nicht zurück"
rm $S/voll
hdiutil create -quiet -size 64m -fs "MS-DOS FAT32" -volname TESTSD2 $T/b.dmg; hdiutil attach -quiet $T/b.dmg
touch /Volumes/TESTSD2/sdcard.cpuid; mkdir /Volumes/TESTSD2/scripts
"$BIN" --install de && fail "zwei Sender nicht gemeldet" || true
hdiutil detach -quiet /Volumes/TESTSD2
open "build/X-Widgets Updater.app"; sleep 6; pgrep -x XWidgetsUpdater || fail "App startet nicht"
screencapture -x shots/4-fenster.png || true
pkill -x XWidgetsUpdater; hdiutil detach -quiet $S
echo "ALLE TESTS OK"
