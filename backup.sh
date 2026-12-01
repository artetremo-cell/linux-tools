#!/bin/bash
# Backup auf Knopfdruck:
#   1. Timeshift-Snapshot des Systems (interne Platte)
#   2. Komprimiertes Archiv des Home-Ordners auf eine externe Platte
. "$(dirname "$(readlink -f "$0")")/lade-einstellungen.sh"

ZIEL_LABEL="$BACKUP_LABEL"
ZIEL_ORDNER="${BACKUP_ORDNER:-Linux-Backups}"
BEHALTEN="${BACKUP_BEHALTEN:-5}"   # so viele Home-Archive bleiben erhalten, ältere werden gelöscht

LOG="${XDG_RUNTIME_DIR:-/tmp}/backup-letzter-lauf.log"
STEMPEL=$(date +%Y-%m-%d_%H-%M)
: > "$LOG"

fehler() {
    zenity --error --title="Backup" --width=380 --text="$1\n\nDetails: $LOG" 2>/dev/null
    exit 1
}

zenity --question --title="Backup" --width=380 \
    --text="Backup jetzt starten?\n\n• System-Snapshot (Timeshift)\n• Home-Ordner → $ZIEL_LABEL\n\nDas kann einige Minuten dauern." 2>/dev/null || exit 0

# --- Backup-Platte finden/einhängen ---
MNT=$(lsblk -no MOUNTPOINT "/dev/disk/by-label/$ZIEL_LABEL" 2>/dev/null | head -1)
if [ -z "$MNT" ]; then
    [ -e "/dev/disk/by-label/$ZIEL_LABEL" ] || fehler "Die externe Platte „$ZIEL_LABEL“ ist nicht angeschlossen."
    udisksctl mount -b "/dev/disk/by-label/$ZIEL_LABEL" >>"$LOG" 2>&1
    MNT=$(lsblk -no MOUNTPOINT "/dev/disk/by-label/$ZIEL_LABEL" | head -1)
    [ -n "$MNT" ] || fehler "„$ZIEL_LABEL“ konnte nicht eingehängt werden."
fi
mkdir -p "$MNT/$ZIEL_ORDNER" || fehler "Kann auf „$ZIEL_LABEL“ nicht schreiben."
ARCHIV="$MNT/$ZIEL_ORDNER/home-$STEMPEL.tar.zst"

(
    # --- 1. Timeshift (fragt einmal nach dem Passwort) ---
    echo "# Schritt 1/2: System-Snapshot mit Timeshift …"
    if ! pkexec timeshift --create --comments "Backup-Script $STEMPEL" --tags O >>"$LOG" 2>&1; then
        echo "TIMESHIFT_FEHLER" >>"$LOG"
    fi

    # --- 2. Home-Archiv ---
    echo "# Schritt 2/2: Home-Ordner wird auf $ZIEL_LABEL gesichert …"
    tar -C /home --zstd -cf "$ARCHIV.teil" \
        --exclude="$USER/.cache" \
        --exclude="$USER/.local/share/Trash" \
        --exclude="$USER/.var/app/*/cache" \
        --exclude="$USER/.mozilla/firefox/*/cache2" \
        "$USER" >>"$LOG" 2>&1
    rc=$?
    # tar-Exit 1 = Dateien haben sich während der Sicherung geändert -> trotzdem gültig
    if [ $rc -le 1 ]; then mv "$ARCHIV.teil" "$ARCHIV"; else rm -f "$ARCHIV.teil"; echo "TAR_FEHLER" >>"$LOG"; fi

    # alte Archive aufräumen
    ls -1t "$MNT/$ZIEL_ORDNER"/home-*.tar.zst 2>/dev/null | tail -n +$((BEHALTEN+1)) | while read -r alt; do rm -f "$alt"; done
    echo "100"
) | zenity --progress --pulsate --auto-close --no-cancel --title="Backup" --width=420 --text="Backup läuft …" 2>/dev/null

T_OK=1; A_OK=1
grep -q TIMESHIFT_FEHLER "$LOG" && T_OK=0
grep -q TAR_FEHLER "$LOG" && A_OK=0
[ -f "$ARCHIV" ] || A_OK=0

if [ $T_OK = 1 ] && [ $A_OK = 1 ]; then
    zenity --info --title="Backup" --width=420 \
        --text="Backup erfolgreich ✔\n\n• System-Snapshot: in Timeshift\n• Home-Archiv: $ARCHIV ($(du -h "$ARCHIV" | cut -f1))" 2>/dev/null
else
    MSG="Backup nicht vollständig:\n"
    [ $T_OK = 1 ] && MSG+="\n✔ System-Snapshot" || MSG+="\n✘ System-Snapshot fehlgeschlagen (oder Passwort abgebrochen)"
    [ $A_OK = 1 ] && MSG+="\n✔ Home-Archiv" || MSG+="\n✘ Home-Archiv fehlgeschlagen"
    fehler "$MSG"
fi
