# linux-tools

**[🇬🇧 English version](README.md)**

Kleine Desktop-Werkzeuge auf Knopfdruck für **Linux Mint / Cinnamon** (X11, PipeWire).
Jedes Tool bekommt einen Starter auf dem Schreibtisch. Doppelklick, ein kleines Fenster, fertig. Ein Terminal brauchst du nicht.

| Tool | Was es macht |
|---|---|
| **Bildschirm spiegeln** (`bildschirm-spiegeln.sh`) | Schaltet um zwischen „4K-Hauptanzeige auf 1080p-Zweitanzeige spiegeln“ und erweitertem Desktop. Die UI-Skalierung (z. B. 200 %) bleibt dabei erhalten. Solange gespiegelt ist, stellt ein Wächter im Hintergrund die Spiegelung automatisch wieder her, wenn sich eine Anzeige ab- und wieder anmeldet (z. B. Fernseher im Tiefschlaf). |
| **Audio kombinieren** (`audio-kombinieren.sh`) | Spielt Ton auf mehreren Ausgängen gleichzeitig, z. B. zwei Bluetooth-Boxen oder Kabel-Kopfhörer + Bluetooth-Box mit Laufzeitausgleich. Ein Wächter im Hintergrund räumt automatisch auf, wenn sich ein Gerät trennt. |
| **Backup** (`backup.sh`) | Backup auf Knopfdruck: Timeshift-Snapshot des Systems + komprimiertes Archiv (`.tar.zst`) des Home-Ordners auf eine externe Platte (klappt auch mit NTFS). Alte Archive werden automatisch gelöscht. |
| **Maustasten** (`mx-tasten.py`) | Einfache Oberfläche zum Umbelegen der Tasten einer **Logitech MX Master 3S** (Mitteltaste, Zurück, Vorwärts, Gesten-Taste, Taste hinter dem Rad). Baut auf [Solaar](https://github.com/pwr-Solaar/Solaar) auf. |
| *Extra:* Bluetooth-Freisprechen aus | WirePlumber-Einstellung, die HFP/HSP (Freisprechen/Headset) abschaltet. Hilft bei Boxen, die stumm bleiben, weil die Freisprechfunktion dazwischenfunkt. |

## Voraussetzungen

- Linux Mint 21/22 (Cinnamon, X11) oder ein ähnliches Ubuntu-basiertes System
- PipeWire mit `pipewire-pulse` und WirePlumber 0.4
- Pakete:

```bash
sudo apt install zenity x11-xserver-utils pulseaudio-utils bluez libnotify-bin \
                 python3-gi python3-yaml timeshift zstd solaar
```

## Installation

```bash
git clone https://github.com/artetremo-cell/linux-tools.git
cd linux-tools
./install.sh                       # legt einstellungen.conf + Desktop-Starter an
./install.sh --ohne-freisprechen   # optional: Bluetooth-Freisprechen zusätzlich abschalten
```

Danach **`einstellungen.conf`** öffnen und deine eigenen Geräte eintragen. Die Datei ist deine persönliche Konfiguration und wird von Git nicht erfasst.

| Einstellung | So findest du den Wert |
|---|---|
| `HAUPT_ANZEIGE`, `ZWEIT_ANZEIGE`, `*_MODUS` | `xrandr --query`, Zeilen mit `connected` |
| `BOX1_MAC`, `BOX2_MAC` | `bluetoothctl devices` |
| `KOPFHOERER_SINK` / `_KARTE` / `_PORT` | `pactl list short sinks`, `pactl list short cards`, `pactl list sinks` |
| `BACKUP_LABEL` | `lsblk -o NAME,LABEL`, die Bezeichnung deiner externen Platte |

Für die **Maustasten** muss Solaar installiert sein. Danach den Empfänger einmal neu einstecken oder neu starten. Solaar startet automatisch mit dem System und muss laufen, damit die Belegung wirkt.

## Benutzung

- **Bildschirm spiegeln:** Doppelklick schaltet zwischen *gespiegelt* und *erweitert* um.
  - Solange gespiegelt ist, hält ein kleiner Wächter im Hintergrund die Spiegelung aufrecht: Meldet sich eine Anzeige ab (z. B. Fernseher im Tiefschlaf) und wieder an, stellt Cinnamon kurz den erweiterten Desktop her, und der Wächter schaltet nach ein paar Sekunden zurück auf Spiegeln. Umschalten auf *erweitert* beendet den Wächter.
- **Audio kombinieren:** Option im Fenster wählen. *Kombination aufheben* geht zurück auf ein einzelnes Gerät.
- **Backup:** Bestätigen, einmal das Passwort eingeben (für Timeshift), auf das Ergebnis-Fenster warten.
  - System wiederherstellen: mit der Timeshift-App.
  - Dateien wiederherstellen: Archiv per Doppelklick öffnen, oder mit `tar --zstd -xf <Archiv> -C /home`.
- **Maustasten:** Für jede Taste eine Aktion wählen und *Übernehmen* klicken. Eigene Tastenkombinationen lassen sich aufnehmen, und jedes Programm lässt sich starten.

## Erweitern

Alles ist einfaches Bash bzw. Python und leicht anzupassen. Für eine weitere Kombination in *Audio kombinieren* fügst du zum Beispiel eine Zeile in der `zenity`-Liste und einen passenden `case`-Block hinzu. Der interne Name muss mit `kombi_` beginnen, damit das automatische Aufräumen ihn findet.

## Entstehung

Diese Tools sind zusammen mit **Claude** (KI-Assistent von Anthropic) in [Claude Code](https://claude.com/claude-code) entstanden. Ich habe beschrieben, was ich brauche, Claude hat die Scripte geschrieben und auf meinem System getestet, und ich habe sie ausprobiert und Rückmeldung gegeben.

## Lizenz

**[PolyForm Noncommercial 1.0.0](LICENSE.md)**: Nutzen, Ändern und Weitergeben ist für **nicht-kommerzielle** Zwecke frei. Bei der Weitergabe den Lizenztext (oder dessen URL) und die Zeile `Required Notice` beilegen.

**Kommerzielle Nutzung** braucht eine eigene Lizenz. Kontakt: **artetremo@gmail.com**

© 2026 yingasamo
