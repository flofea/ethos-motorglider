#!/bin/bash
# Prüft die App an FAT32-Abbildern, die wie eine Senderkarte aussehen.
# Teile: kopieren | grenzen | fremd | fenster, ohne Angabe alle nacheinander.
# Nacheinander, weil alle /Volumes benutzen und GitHub oft nur einen Mac hergibt.
set -euo pipefail
cd "$(dirname "$0")"
APP="build/X-Widgets Updater.app"; BIN="$PWD/$APP/Contents/MacOS/XWidgetsUpdater"
if [ $# = 0 ]; then
  bad=""
  for part in kopieren grenzen fremd fenster; do echo "== $part"; bash "$0" $part || bad="$bad $part"; done
  [ -z "$bad" ] || { echo "DURCHGEFALLEN:$bad"; exit 1; }
  echo "ALLE TEILE OK"; exit 0
fi
T=$(mktemp -d); S=/Volumes/TESTSD; mkdir -p shots
# nur die eigenen Abbilder wieder auswerfen
cleanup() { pkill -x XWidgetsUpdater || true; for v in TESTSD TESTSD2; do [ ! -e $T/$v.dmg ] || hdiutil detach -quiet -force /Volumes/$v || true; done; }
trap cleanup EXIT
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
  "$BIN" --check
  "$BIN" --snapshot shots/0-repos.png repos
  "$BIN" --snapshot shots/1-ohne-sender.png
  "$BIN" --install de && fail "ohne Sender gelaufen" || true
  filled; say Karte
  "$BIN" --snapshot shots/2-veraltet.png
  a=$(state); XW_API=https://api.github.com/repos/gibtsnicht "$BIN" --install de && fail "Fehler nicht gemeldet" || true
  [ "$a" = "$(state)" ] || fail "bei Downloadfehler geändert"
  "$BIN" --install de | tee $T/1; [ "$(grep -c installed $T/1)" = 3 ] || fail "nicht alle installiert"; say installiert
  untouched
  find "$HOME/Library/Application Support/X-Widgets" -name alt.lua | grep -q . || fail "keine Sicherung"
  touch $S/scripts/xcolorvalue/lib/init.luac
  "$BIN" --install de | tee $T/2; [ "$(grep -c current $T/2)" = 3 ] || fail "zweiter Lauf nicht aktuell"
  grep -v erkannt=27.1.0- $T/2 | grep -q . && fail "Version nicht erkannt" || true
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
  for i in $(seq 150); do [ -s $T/ok.1 ] && break; sleep 1; done; sleep 2; screencapture -x shots/4-einzeln.png
  cat $T/ok.1 || fail "Einzeln hat nichts aktualisiert"; echo
  grep -q "^OK einzeln=xcolorvalue offen=xmotorglider,xswitchmap$" $T/ok.1 || fail "einzeln"
  [ -e $S/scripts/xcolorvalue/main.lua ] && [ ! -e $S/scripts/xmotorglider ] && [ -e $S/scripts/xswitchmap/alt.lua ] || fail "einzeln hat mehr angefasst"
  for i in $(seq 150); do [ -s $T/ok ] && break; sleep 1; done
  sleep 3; screencapture -x shots/5-fertig.png
  cat $T/ok || fail "Fenster hat nichts aktualisiert"; echo
  grep -q "^OK alle offen=0" $T/ok || fail "Fenster meldet Fehler"; say aktualisiert
  untouched; sleep 4; screencapture -x shots/6-repos.png ;;
fremd)
  # Andere Repos eintragen. Fremde Releases können sich ändern, daher zählt nur, was von uns abhängt.
  filled
  "$BIN" --add flofea/ethos-xswitchmap | tee $T/1; grep -q "steht schon" $T/1 || fail "doppelt"
  "$BIN" --add gibtsnicht/gibtsnicht | tee $T/1; grep -q "gibt es bei GitHub nicht" $T/1 || fail "unbekannt"
  "$BIN" --add "nur text" | tee $T/1; grep -q "GitHub-Link" $T/1 || fail "Eingabe"
  for r in https://github.com/flyingeek/ethos-color-value bliatun-code/SoarDeck rotorflight/rotorflight-lua-ethos-suite; do
    echo "FREMD $r"; "$BIN" --add $r; n=${r#https://github.com/}
    for lauf in 1 2; do
      rc=0; "$BIN" --install de $n > $T/f$lauf 2>&1 || rc=$?
      echo "Lauf $lauf, Ende $rc:"; cat $T/f$lauf
      [ -s $T/f$lauf ] && [ $rc -lt 2 ] || { ls ~/Library/Logs/DiagnosticReports 2>/dev/null || true; fail "$n endet ohne Ergebnis"; }
    done
    if grep -q " installed " $T/f1; then grep -q " current " $T/f2 || fail "$n ist nach der Installation nicht aktuell"; fi
  done
  [ "$before" = "$(cd $S && shasum logs/*/* scripts/fremd/main.lua)" ] || fail "fremde Dateien geändert"
  ls $S/scripts; say fremd ;;
esac
echo "TEILTEST $1 OK"
