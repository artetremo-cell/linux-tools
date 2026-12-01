#!/bin/bash
# Umschalter: Hauptanzeige auf zweite Anzeige spiegeln / zurück auf erweiterten Desktop.
# Die zweite Anzeige zeigt das Bild der Hauptanzeige herunterskaliert; die UI-Skalierung bleibt erhalten.
. "$(dirname "$(readlink -f "$0")")/lade-einstellungen.sh"

H_W=${HAUPT_MODUS%x*}

for a in "$HAUPT_ANZEIGE" "$ZWEIT_ANZEIGE"; do
    if ! xrandr --query | grep -q "^$a connected"; then
        notify-send "Anzeige" "Anzeige $a ist nicht verbunden oder ausgeschaltet." 2>/dev/null
        echo "Anzeige $a ist nicht verbunden oder ausgeschaltet." >&2
        exit 1
    fi
done

if xrandr --query | grep -q "^$ZWEIT_ANZEIGE connected [0-9x]*+0+0"; then
    # Ist gerade gespiegelt -> über Cinnamon zurück auf erweiterten Desktop (rechts daneben)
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
    notify-send "Anzeige" "Erweiterter Modus" 2>/dev/null
else
    # Skalierung fest vorgeben, sonst fällt Cinnamon beim Spiegeln auf 1x zurück
    gsettings set org.cinnamon.desktop.interface scaling-factor "$UI_SKALIERUNG"
    xrandr --output "$HAUPT_ANZEIGE" --primary --mode "$HAUPT_MODUS" --pos 0x0 \
           --output "$ZWEIT_ANZEIGE" --mode "$ZWEIT_MODUS" --scale-from "$HAUPT_MODUS" --same-as "$HAUPT_ANZEIGE"
    notify-send "Anzeige" "Spiegelung aktiv" 2>/dev/null
fi
