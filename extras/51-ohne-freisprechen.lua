-- Freisprechfunktion (HFP/HSP) für Bluetooth deaktivieren, nur Musik-Modus (A2DP).
-- Rückgängig machen: diese Datei löschen und "systemctl --user restart wireplumber".
bluez_monitor.properties["bluez5.roles"] = "[ a2dp_sink a2dp_source ]"
bluez_monitor.properties["bluez5.hfphsp-backend"] = "none"
