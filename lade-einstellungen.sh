# Wird von den Scripten eingebunden: lädt einstellungen.conf aus dem Script-Ordner.
TOOLS_DIR="$(dirname "$(readlink -f "$0")")"
if [ ! -f "$TOOLS_DIR/einstellungen.conf" ]; then
    msg="einstellungen.conf fehlt.\nBitte install.sh ausführen oder einstellungen.beispiel.conf nach einstellungen.conf kopieren und anpassen."
    zenity --error --width=380 --text="$msg" 2>/dev/null || echo -e "$msg" >&2
    exit 1
fi
. "$TOOLS_DIR/einstellungen.conf"
