#!/bin/bash
# Mehrere Audioausgänge zu einem zusammenschließen (PipeWire/PulseAudio combine-sink)
# Mit automatischem Aufräumen: Trennt sich ein Gerät, wird die Kombination aufgelöst
# und der Ton auf ein noch verbundenes Gerät umgeleitet.

. "$(dirname "$(readlink -f "$0")")/lade-einstellungen.sh"

BOX1="bluez_output.${BOX1_MAC//:/_}.1"
BOX2="bluez_output.${BOX2_MAC//:/_}.1"
KOPFHOERER="$KOPFHOERER_SINK"

WAECHTER_PID="${XDG_RUNTIME_DIR:-/tmp}/audio-kombi-waechter.pid"
SELBST="$(readlink -f "$0")"

melde() { notify-send "Audio" "$1" 2>/dev/null; echo "$1"; }

sink_da() { pactl list short sinks | awk '{print $2}' | grep -qx "$1"; }
sink_id() { pactl list short sinks | awk -v n="$1" '$2==n {print $1}'; }
kombi_module() { pactl list short modules | awk '/module-combine-sink/ && /sink_name=kombi_/ {print $1}'; }

bt_verbinden() {   # $1 = MAC, $2 = Sink-Name
    sink_da "$2" && return 0
    bluetoothctl connect "$1" >/dev/null 2>&1
    for _ in $(seq 1 15); do sink_da "$2" && return 0; sleep 1; done
    return 1
}

waechter_stoppen() {
    [ -f "$WAECHTER_PID" ] && kill "$(cat "$WAECHTER_PID")" 2>/dev/null
    rm -f "$WAECHTER_PID"
}

kombi_entfernen() {
    for id in $(kombi_module); do pactl unload-module "$id"; done
    pactl set-port-latency-offset "$KOPFHOERER_KARTE" "$KOPFHOERER_PORT" 0 2>/dev/null
}

alles_umleiten() {   # $1 = Ziel-Sink
    pactl set-default-sink "$1"
    for s in $(pactl list short sink-inputs | awk '{print $1}'); do
        pactl move-sink-input "$s" "$1" 2>/dev/null
    done
}

auf_einzelgeraet() {   # Ton auf das erste noch vorhandene Gerät legen
    for z in "$@" "$BOX1" "$BOX2" "$KOPFHOERER"; do
        sink_da "$z" && { alles_umleiten "$z"; return; }
    done
}

# Hängende Kombinationen aus früheren Läufen finden (Teilgerät fehlt) und entfernen
alte_aufraeumen() {
    local id slaves s kaputt=0
    for id in $(kombi_module); do
        slaves=$(pactl list short modules | awk -v i="$id" '$1==i' | grep -oP 'slaves=\K[^ \t]+')
        for s in ${slaves//,/ }; do sink_da "$s" || kaputt=1; done
    done
    if [ "$kaputt" = 1 ] || { [ -n "$(kombi_module)" ] && [ ! -f "$WAECHTER_PID" ]; }; then
        waechter_stoppen; kombi_entfernen; auf_einzelgeraet
        [ "$kaputt" = 1 ] && melde "Hängende Kombination gefunden und aufgeräumt"
    fi
}

# Hintergrund-Wächter: prüft alle 2 s, ob alle Teilgeräte noch dieselben sind.
# Ein neu verbundenes Gerät bekommt eine neue ID -> die alte Kombination wäre hängend.
waechter() {   # $1.. = "name=id"
    while sleep 2; do
        [ -z "$(kombi_module)" ] && break           # Kombination wurde anderweitig entfernt
        local ok=1 rest=()
        for paar in "$@"; do
            local n=${paar%%=*} i=${paar#*=}
            if [ "$(sink_id "$n")" = "$i" ]; then rest+=("$n"); else ok=0; fi
        done
        if [ "$ok" = 0 ]; then
            kombi_entfernen
            auf_einzelgeraet "${rest[@]}"
            melde "Ein Gerät wurde getrennt – Kombination aufgelöst, Ausgabe: $(pactl get-default-sink)"
            break
        fi
    done
    rm -f "$WAECHTER_PID"
}

if [ "$1" = "--waechter" ]; then shift; echo $$ > "$WAECHTER_PID"; waechter "$@"; exit 0; fi

kombinieren() {   # $1 = Name, $2 = Beschreibung, $3.. = Sinks
    local name=$1 beschr=$2; shift 2
    local slaves; slaves=$(IFS=,; echo "$*")
    waechter_stoppen
    kombi_entfernen
    pactl load-module module-combine-sink sink_name="$name" slaves="$slaves" \
        sink_properties=device.description="${beschr// /_}" >/dev/null || { melde "Fehler beim Kombinieren"; exit 1; }
    sleep 1
    alles_umleiten "$name"
    local paare=(); for s in "$@"; do paare+=("$s=$(sink_id "$s")"); done
    setsid nohup "$SELBST" --waechter "${paare[@]}" >/dev/null 2>&1 &
    melde "Aktiv: $beschr"
}

alte_aufraeumen

WAHL=$(zenity --list --radiolist --title="Audio kombinieren" --width=420 --height=260 \
    --text="Welche Ausgänge sollen zusammen spielen?" \
    --column="" --column="Option" \
    TRUE  "Beide Bluetooth-Boxen ($BOX1_NAME + $BOX2_NAME)" \
    FALSE "Kopfhörer + $BOX2_NAME" \
    FALSE "Kombination aufheben" 2>/dev/null) || exit 0

case "$WAHL" in
    "Beide Bluetooth-Boxen"*)
        bt_verbinden "$BOX1_MAC" "$BOX1" || { melde "$BOX1_NAME nicht erreichbar"; exit 1; }
        bt_verbinden "$BOX2_MAC" "$BOX2" || { melde "$BOX2_NAME nicht erreichbar"; exit 1; }
        kombinieren kombi_boxen "$BOX1_NAME + $BOX2_NAME" "$BOX1" "$BOX2"
        ;;
    "Kopfhörer + "*)
        bt_verbinden "$BOX2_MAC" "$BOX2" || { melde "$BOX2_NAME nicht erreichbar"; exit 1; }
        kombinieren kombi_kopfhoerer "Kopfhörer + $BOX2_NAME" "$KOPFHOERER" "$BOX2"
        pactl set-port-latency-offset "$KOPFHOERER_KARTE" "$KOPFHOERER_PORT" "$KOPFHOERER_DELAY"
        ;;
    "Kombination aufheben")
        waechter_stoppen
        kombi_entfernen
        auf_einzelgeraet
        melde "Kombination aufgehoben – Ausgabe: $(pactl get-default-sink)"
        ;;
esac
