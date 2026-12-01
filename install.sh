#!/bin/bash
# Einrichtung von linux-tools: Einstellungen anlegen und Desktop-Starter erzeugen.
set -e
DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
DESKTOP="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"

echo "linux-tools wird eingerichtet in: $DIR"

# 1. Abhängigkeiten prüfen
fehlt=()
for p in zenity xrandr pactl bluetoothctl python3 timeshift zstd solaar notify-send; do
    command -v "$p" >/dev/null || fehlt+=("$p")
done
python3 -c "import gi, yaml" 2>/dev/null || fehlt+=("python3-gi python3-yaml")
if [ ${#fehlt[@]} -gt 0 ]; then
    echo "Hinweis – nicht gefunden: ${fehlt[*]}"
    echo "Installieren mit: sudo apt install zenity x11-xserver-utils pulseaudio-utils bluez python3-gi python3-yaml timeshift zstd solaar libnotify-bin"
fi

# 2. Einstellungen
if [ ! -f "$DIR/einstellungen.conf" ]; then
    cp "$DIR/einstellungen.beispiel.conf" "$DIR/einstellungen.conf"
    echo "→ einstellungen.conf angelegt. Bitte deine Geräte darin eintragen!"
fi

# 3. Rechte
chmod +x "$DIR"/*.sh "$DIR"/*.py

# 4. Desktop-Starter
starter() {   # Datei, Name, Script, Icon
    cat > "$DESKTOP/$1" <<DESK
[Desktop Entry]
Type=Application
Name=$2
Exec=$DIR/$3
Icon=$4
Terminal=false
DESK
    chmod +x "$DESKTOP/$1"
    gio set "$DESKTOP/$1" metadata::trusted true 2>/dev/null || true
}
starter "Bildschirm spiegeln.desktop" "Bildschirm spiegeln (an/aus)" bildschirm-spiegeln.sh video-display
starter "Audio kombinieren.desktop"   "Audio kombinieren"            audio-kombinieren.sh  audio-speakers
starter "Backup.desktop"              "Backup erstellen"             backup.sh             deja-dup
starter "Maustasten.desktop"          "Maustasten (MX Master 3S)"    mx-tasten.py          input-mouse
echo "→ Desktop-Starter angelegt in $DESKTOP"

# 5. Optional: Bluetooth-Freisprechfunktion abschalten
if [ "$1" = "--ohne-freisprechen" ]; then
    mkdir -p "$HOME/.config/wireplumber/bluetooth.lua.d"
    cp "$DIR/extras/51-ohne-freisprechen.lua" "$HOME/.config/wireplumber/bluetooth.lua.d/"
    systemctl --user restart wireplumber
    echo "→ Bluetooth-Freisprechfunktion (HFP/HSP) deaktiviert."
fi
echo "Fertig."
