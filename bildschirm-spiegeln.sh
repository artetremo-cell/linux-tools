#!/bin/bash
# Umschalter: Hauptanzeige auf zweite Anzeige spiegeln / zurück auf erweiterten Desktop.
# Die zweite Anzeige zeigt das Bild der Hauptanzeige herunterskaliert; die UI-Skalierung bleibt erhalten.
# Solange gespiegelt ist, läuft ein Wächter im Hintergrund: Meldet sich eine Anzeige ab und wieder an
# (z. B. Fernseher im Tiefschlaf), stellt Cinnamon den erweiterten Desktop wieder her – der Wächter
# schaltet dann automatisch zurück auf Spiegeln.
. "$(dirname "$(readlink -f "$0")")/lade-einstellungen.sh"

H_W=${HAUPT_MODUS%x*}
WAECHTER_PID="${XDG_RUNTIME_DIR:-/tmp}/bildschirm-spiegeln-waechter.pid"
SELBST="$(readlink -f "$0")"

verbunden() { xrandr --current | grep -q "^$1 connected"; }
beide_verbunden() { verbunden "$HAUPT_ANZEIGE" && verbunden "$ZWEIT_ANZEIGE"; }
ist_gespiegelt() { xrandr --current | grep -q "^$ZWEIT_ANZEIGE connected \(primary \)\?[0-9x]*+0+0"; }
angemeldet() { xrandr --current | awk '/ connected/ {print $1}' | tr '\n' ' '; }

spiegeln() {
    # Skalierung fest vorgeben, sonst fällt Cinnamon beim Spiegeln auf 1x zurück
    gsettings set org.cinnamon.desktop.interface scaling-factor "$UI_SKALIERUNG"
    xrandr --output "$HAUPT_ANZEIGE" --primary --mode "$HAUPT_MODUS" --pos 0x0 \
           --output "$ZWEIT_ANZEIGE" --mode "$ZWEIT_MODUS" --scale-from "$HAUPT_MODUS" --same-as "$HAUPT_ANZEIGE"
}

erweitern() {
    # Über Cinnamon zurück auf erweiterten Desktop (Zweitanzeige rechts daneben)
    python3 - "$HAUPT_ANZEIGE" "$HAUPT_MODUS" "$ZWEIT_ANZEIGE" "$ZWEIT_MODUS" "$UI_SKALIERUNG" "$H_W" <<'PY'
import sys, gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib
main, main_mode, second, second_mode, scale, x2 = sys.argv[1:7]
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
def call(name, args=None):
    return bus.call_sync('org.cinnamon.Muffin.DisplayConfig', '/org/cinnamon/Muffin/DisplayConfig',
                         'org.cinnamon.Muffin.DisplayConfig', name, args, None, 0, -1, None).unpack()
serial = call('GetCurrentState')[0]
layout = [(0, 0, float(scale), 0, True,  [(main,   main_mode + '@60', {})]),
          (int(x2), 0, float(scale), 0, False, [(second, second_mode + '@60', {})])]
call('ApplyMonitorsConfig', GLib.Variant('(uua(iiduba(ssa{sv}))a{sv})', (serial, 1, layout, {})))
PY
}

# Läuft unter der PID aus der PID-Datei wirklich unser Wächter? (Schutz gegen wiederverwendete PIDs)
waechter_laeuft() {
    local pid
    pid=$(cat "$WAECHTER_PID" 2>/dev/null) || return 1
    [ -n "$pid" ] && tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q "bildschirm-spiegeln.sh --waechter"
}

waechter_stoppen() {
    waechter_laeuft && kill "$(cat "$WAECHTER_PID")" 2>/dev/null
    rm -f "$WAECHTER_PID"
}

waechter_starten() {
    waechter_stoppen
    setsid "$SELBST" --waechter >/dev/null 2>&1 < /dev/null &
}

# Hintergrund-Wächter: prüft alle 2 s, ob sich eine Anzeige an- oder abgemeldet hat.
# Nur nach so einem Wechsel wird neu gespiegelt – Änderungen von Hand in den
# Cinnamon-Einstellungen bleiben unangetastet.
waechter() {
    local vorher jetzt
    vorher=$(angemeldet)
    while sleep 2; do
        # Grafiksitzung weg (Abmelden)? Dann beendet sich der Wächter, statt ins Leere weiterzulaufen.
        xrandr --current >/dev/null 2>&1 || break
        jetzt=$(angemeldet)
        [ "$jetzt" = "$vorher" ] && continue
        vorher=$jetzt
        beide_verbunden || continue
        # Cinnamon stellt nach dem Anmelden mit kurzer Verzögerung sein eigenes Layout her:
        # abwarten und danach ein paar Mal nachsehen, ob die Spiegelung (wieder) steht.
        sleep 3
        for _ in 1 2 3 4 5; do
            beide_verbunden || break
            ist_gespiegelt || spiegeln
            sleep 2
        done
        vorher=$(angemeldet)
    done
}

if [ "$1" = "--waechter" ]; then
    waechter_laeuft && exit 0   # es läuft schon einer -> nie zwei gleichzeitig
    echo $$ > "$WAECHTER_PID"
    # PID-Datei nur löschen, wenn sie noch zu diesem Wächter gehört
    trap '[ "$(cat "$WAECHTER_PID" 2>/dev/null)" = "$$" ] && rm -f "$WAECHTER_PID"' EXIT
    waechter
    exit 0
fi

for a in "$HAUPT_ANZEIGE" "$ZWEIT_ANZEIGE"; do
    if ! verbunden "$a"; then
        notify-send "Anzeige" "Anzeige $a ist nicht verbunden oder ausgeschaltet." 2>/dev/null
        echo "Anzeige $a ist nicht verbunden oder ausgeschaltet." >&2
        exit 1
    fi
done

if ist_gespiegelt; then
    waechter_stoppen
    erweitern
    notify-send "Anzeige" "Erweiterter Modus" 2>/dev/null
else
    spiegeln
    waechter_starten
    notify-send "Anzeige" "Spiegelung aktiv – bleibt auch, wenn ein Fernseher in den Tiefschlaf geht" 2>/dev/null
fi
