#!/bin/bash
# Prüft die App an FAT32-Abbildern, die wie eine Senderkarte aussehen.
# Teile: kopieren | grenzen | fenster (je ein eigener Rechner, alle nutzen /Volumes)
set -euo pipefail
cd "$(dirname "$0")"
APP="build/X-Widgets Updater.app"; BIN="$PWD/$APP/Contents/MacOS/XWidgetsUpdater"
T=$(mktemp -d); S=/Volumes/TESTSD; mkdir -p shots
state() { (cd $S && find scripts logs -type f | sort | xargs shasum); }
fail() { echo "TEST FEHLGESCHLAGEN: $*"; screencapture -x shots/fehler.png || true; exit 1; }
say() { echo "[$SECONDS s] $*"; }
card() { hdiutil create -quiet -size 40m -fs "MS-DOS FAT32" -volname $1 $T/$1.dmg; hdiutil attach -quiet $T/$1.dmg; touch /Volumes/$1/sdcard.cpuid; mkdir -p /Volumes/$1/scripts; }
filled() {
  card TESTSD; mkdir -p $S/scripts/{xswitchmap,fremd} $S/logs/{xswitchmap,xmotorglider}
  echo alt > $S/scripts/xswitchmap/main.lua; echo weg > $S/scripts/xswitchmap/alt.lua; echo f > $S/scripts/fremd/main.lua
  echo mein > $S/logs/xswitchmap/a.txt; echo flug > $S/logs/xmotorglider/m.csv
  before=$(cd $S && shasum logs/*/* scripts/fremd/main.lua)
}
untouched() {
  [ "$before" = "$(cd $S && shasum logs/*/* scripts/fremd/main.lua)" ] || fail "fremde Dateien geändert"
  [ -z "$(find $S/scripts -name '._*')" ] || fail "._-Dateien auf der Karte"
  [ ! -e $S/scripts/xswitchmap/alt.lua ] || fail "alte Datei blieb"
}
case "$1" in
kopieren)
  "$BIN" --snapshot shots/1-ohne-sender.png
  "$BIN" --install de && fail "ohne Sender gelaufen" || true
  filled; say Karte
  "$BIN" --snapshot shots/2-veraltet.png
  a=$(state); XW_API=https://api.github.com/repos/flofea/gibtsnicht "$BIN" --install de && fail "Fehler nicht gemeldet" || true
  [ "$a" = "$(state)" ] || fail "bei Downloadfehler geändert"
  "$BIN" --install de | tee $T/1; [ "$(grep -c installed $T/1)" = 3 ] || fail "nicht alle installiert"; say installiert
  untouched
  find "$HOME/Library/Application Support/X-Widgets" -name alt.lua | grep -q . || fail "keine Sicherung"
  touch $S/scripts/xcolorvalue/lib/init.luac
  "$BIN" --install de | tee $T/2; [ "$(grep -c current $T/2)" = 3 ] || fail "zweiter Lauf nicht aktuell"
  "$BIN" --snapshot shots/3-aktuell.png
  "$BIN" --install en | tee $T/3; grep -q 'lang = "en"' $S/scripts/xswitchmap/build_info.lua || fail "Sprache"; say englisch ;;
grenzen)
  filled; mkdir $T/bench; for i in $(seq 200); do head -c 2000 /dev/urandom > $T/bench/$i; done
  say "cp, 200 Dateien:"; cp -R $T/bench $S/bench; say fertig; rm -rf $S/bench
  a=$(state); XW_FAILAT=30 "$BIN" --install de | tee $T/1 && fail "Abbruch nicht gemeldet" || true; say Abbruch
  grep -q "Testabbruch" $T/1 || fail "falsche Meldung"; [ ! -e $S/scripts/xmotorglider ] || fail "halber Ordner blieb"
  [ "$a" = "$(state)" ] || fail "nach Abbruch verändert"
  # Bestehendes Widget, Abbruch mittendrin: alter Stand muss zurückkommen
  mkdir -p $S/scripts/xmotorglider/ziffern; echo alt > $S/scripts/xmotorglider/main.lua; echo alt > $S/scripts/xmotorglider/ziffern/x.png
  a=$(state); XW_FAILAT=30 "$BIN" --install de | tee $T/2 && fail "Abbruch nicht gemeldet" || true; say "Abbruch 2"
  grep -q "Der alte Stand ist wieder drauf" $T/2 || fail "falsche Meldung"; [ "$a" = "$(state)" ] || fail "alter Stand nicht zurück"
  # Karte zu voll: vorher merken, nichts anfassen
  dd if=/dev/zero of=$S/voll bs=1m 2>/dev/null || true; say voll
  "$BIN" --install en | tee $T/4 && fail "volle Karte nicht gemeldet" || true
  grep -q "zu wenig Platz" $T/4 || fail "volle Karte: falsche Meldung"; [ "$a" = "$(state)" ] || fail "bei voller Karte verändert"
  rm $S/voll; card TESTSD2; say "zweite Karte"
  "$BIN" --install de && fail "zwei Sender nicht gemeldet" || true ;;
fenster)
  filled
  open --env XW_TOKEN="${XW_TOKEN:-}" --env XW_SELFTEST=$T/ok "$APP"
  for i in $(seq 90); do [ -s $T/ok ] && break; [ $i = 8 ] && screencapture -x shots/4-start.png; sleep 1; done
  sleep 3; screencapture -x shots/5-fertig.png
  cat $T/ok || fail "Fenster hat nichts aktualisiert"; echo
  grep -q "^OK offen=0" $T/ok || fail "Fenster meldet Fehler"; say aktualisiert
  untouched ;;
esac
echo "TEILTEST $1 OK"
