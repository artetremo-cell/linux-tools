#!/usr/bin/env python3
# MX Master 3S – Tasten belegen
# Einfache Oberfläche für Solaar: schreibt die Tasten-Umleitung in
# ~/.config/solaar/config.yaml und die Aktionen in ~/.config/solaar/rules.yaml.

import json, os, shutil, subprocess, time
import yaml
import gi
gi.require_version('Gtk', '3.0')
gi.require_version('Gdk', '3.0')
from gi.repository import Gtk, Gdk

GERAET = 'MX Master 3S'
CFG_DIR = os.path.expanduser('~/.config/solaar')
SOLAAR_CFG = os.path.join(CFG_DIR, 'config.yaml')
SOLAAR_RULES = os.path.join(CFG_DIR, 'rules.yaml')
EIGENE_CFG = os.path.expanduser('~/.config/mx-tasten/belegung.json')

# (Solaar-Name, Solaar-ID für divert-keys, Anzeigename)
TASTEN = [
    ('Middle Button',        0x52, 'Mittlere Taste (Mausrad drücken)'),
    ('Smart Shift',          0xc4, 'Taste hinter dem Mausrad'),
    ('Back Button',          0x53, 'Zurück (Daumen, hinten)'),
    ('Forward Button',       0x56, 'Vorwärts (Daumen, vorne)'),
    ('Mouse Gesture Button', 0xc3, 'Daumentaste (Gesten-Taste unten)'),
]

# (ID, Anzeige, Regel-Aktion oder None)
AKTIONEN = [
    ('standard', 'Standard (wie ab Werk)', None),
    ('aus', 'Nichts (Taste deaktivieren)', None),
    ('-', '', None),
    ('kopieren', 'Kopieren (Strg+C)', {'KeyPress': [['Control_L', 'c'], 'click']}),
    ('einfuegen', 'Einfügen (Strg+V)', {'KeyPress': [['Control_L', 'v'], 'click']}),
    ('ausschneiden', 'Ausschneiden (Strg+X)', {'KeyPress': [['Control_L', 'x'], 'click']}),
    ('rueckgaengig', 'Rückgängig (Strg+Z)', {'KeyPress': [['Control_L', 'z'], 'click']}),
    ('wiederholen', 'Wiederholen (Strg+Y)', {'KeyPress': [['Control_L', 'y'], 'click']}),
    ('-', '', None),
    ('zurueck', 'Zurück im Browser (Alt+←)', {'KeyPress': [['Alt_L', 'Left'], 'click']}),
    ('vor', 'Vorwärts im Browser (Alt+→)', {'KeyPress': [['Alt_L', 'Right'], 'click']}),
    ('neuer_tab', 'Neuer Tab (Strg+T)', {'KeyPress': [['Control_L', 't'], 'click']}),
    ('tab_zu', 'Tab schließen (Strg+W)', {'KeyPress': [['Control_L', 'w'], 'click']}),
    ('tab_wieder', 'Geschlossenen Tab öffnen (Strg+Umschalt+T)', {'KeyPress': [['Control_L', 'Shift_L', 't'], 'click']}),
    ('-', '', None),
    ('play', 'Wiedergabe / Pause', {'KeyPress': [['XF86AudioPlay'], 'click']}),
    ('naechster', 'Nächster Titel', {'KeyPress': [['XF86AudioNext'], 'click']}),
    ('vorheriger', 'Vorheriger Titel', {'KeyPress': [['XF86AudioPrev'], 'click']}),
    ('lauter', 'Lauter', {'KeyPress': [['XF86AudioRaiseVolume'], 'click']}),
    ('leiser', 'Leiser', {'KeyPress': [['XF86AudioLowerVolume'], 'click']}),
    ('stumm', 'Ton aus/an', {'KeyPress': [['XF86AudioMute'], 'click']}),
    ('-', '', None),
    ('fenster', 'Alle Fenster zeigen', {'KeyPress': [['Control_L', 'Alt_L', 'Down'], 'click']}),
    ('arbeitsflaechen', 'Arbeitsflächen zeigen', {'KeyPress': [['Control_L', 'Alt_L', 'Up'], 'click']}),
    ('desktop', 'Schreibtisch zeigen (Super+D)', {'KeyPress': [['Super_L', 'd'], 'click']}),
    ('screenshot', 'Bildschirmfoto (Druck)', {'KeyPress': [['Print'], 'click']}),
    ('sperren', 'Bildschirm sperren (Strg+Alt+L)', {'KeyPress': [['Control_L', 'Alt_L', 'l'], 'click']}),
    ('-', '', None),
    ('klick_mitte', 'Mittlere Maustaste', {'MouseClick': ['middle', 1]}),
    ('klick_zurueck', 'Maustaste „Zurück“', {'MouseClick': ['button8', 1]}),
    ('klick_vor', 'Maustaste „Vorwärts“', {'MouseClick': ['button9', 1]}),
    ('-', '', None),
    ('eigene_tasten', 'Eigene Tastenkombination …', None),
    ('befehl', 'Programm / Befehl starten …', None),
]
AKTION = {a[0]: a for a in AKTIONEN if a[0] != '-'}

MOD_NAMEN = {'Control_L': 'Strg', 'Shift_L': 'Umschalt', 'Alt_L': 'Alt', 'Super_L': 'Super'}


def kombi_text(keys):
    teile = []
    for k in keys:
        if k in MOD_NAMEN:
            teile.append(MOD_NAMEN[k])
        else:
            teile.append(k.upper() if len(k) == 1 else k)
    return '+'.join(teile)


def lade_belegung():
    try:
        with open(EIGENE_CFG) as f:
            return json.load(f)
    except Exception:
        return {}


def solaar_laeuft():
    return subprocess.run(['pgrep', '-x', 'solaar'], capture_output=True).returncode == 0


def solaar_stoppen():
    subprocess.run(['pkill', '-x', 'solaar'])
    for _ in range(50):          # Solaar speichert beim Beenden seine config.yaml
        if not solaar_laeuft():
            return
        time.sleep(0.1)
    subprocess.run(['pkill', '-9', '-x', 'solaar'])


def solaar_starten():
    subprocess.Popen(['solaar', '--window=hide'], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class Aufnahme(Gtk.Dialog):
    """Fängt die nächste Tastenkombination ab."""
    def __init__(self, parent):
        super().__init__(title='Tastenkombination aufnehmen', transient_for=parent, modal=True)
        self.add_button('Abbrechen', Gtk.ResponseType.CANCEL)
        self.set_default_size(360, 120)
        lbl = Gtk.Label(label='Drück jetzt die gewünschte Tastenkombination\n(z. B. Strg + Umschalt + T)')
        lbl.set_justify(Gtk.Justification.CENTER)
        lbl.set_margin_top(20); lbl.set_margin_bottom(20)
        self.get_content_area().add(lbl)
        self.keys = None
        self.connect('key-press-event', self.taste)
        self.show_all()

    def taste(self, _w, ev):
        km = Gdk.Keymap.get_default()
        ok, eintraege, keyvals = km.get_entries_for_keycode(ev.hardware_keycode)
        kv = keyvals[0] if ok and keyvals else Gdk.keyval_to_lower(ev.keyval)
        name = Gdk.keyval_name(kv)
        if not name or name.startswith(('Control', 'Shift', 'Alt', 'Super', 'Meta', 'ISO_Level3', 'Hyper')):
            return True          # nur Modifier gedrückt -> weiter warten
        mods = []
        if ev.state & Gdk.ModifierType.CONTROL_MASK: mods.append('Control_L')
        if ev.state & Gdk.ModifierType.SHIFT_MASK: mods.append('Shift_L')
        if ev.state & Gdk.ModifierType.MOD1_MASK: mods.append('Alt_L')
        if ev.state & (Gdk.ModifierType.SUPER_MASK | Gdk.ModifierType.MOD4_MASK): mods.append('Super_L')
        self.keys = mods + [name]
        self.response(Gtk.ResponseType.OK)
        return True


class Fenster(Gtk.Window):
    def __init__(self):
        super().__init__(title='MX Master 3S – Tasten belegen')
        self.set_border_width(16)
        self.set_resizable(False)
        self.belegung = lade_belegung()
        self.zeilen = {}

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        self.add(box)
        titel = Gtk.Label(xalign=0)
        titel.set_markup('<b>Was soll welche Taste tun?</b>')
        box.add(titel)

        grid = Gtk.Grid(column_spacing=12, row_spacing=10)
        box.add(grid)

        for i, (sname, _id, anzeige) in enumerate(TASTEN):
            grid.attach(Gtk.Label(label=anzeige, xalign=0), 0, i, 1, 1)

            combo = Gtk.ComboBoxText()
            combo.set_row_separator_func(lambda m, it: m[it][0] == '-')
            for aid, text, _r in AKTIONEN:
                combo.append(aid, text)
            grid.attach(combo, 1, i, 1, 1)

            detail = Gtk.Button()
            detail.set_size_request(200, -1)
            grid.attach(detail, 2, i, 1, 1)

            eintrag = dict(self.belegung.get(sname, {}))
            self.zeilen[sname] = {'combo': combo, 'detail': detail, 'daten': eintrag}
            combo.set_active_id(eintrag.get('aktion', 'standard'))
            combo.connect('changed', self.aktion_geaendert, sname)
            detail.connect('clicked', self.detail_klick, sname)
            self.detail_aktualisieren(sname)

        hinweis = Gtk.Label(xalign=0)
        hinweis.set_markup('<small>Die Einstellungen gelten, solange Solaar im Hintergrund läuft (startet automatisch mit dem System).</small>')
        box.add(hinweis)

        knoepfe = Gtk.Box(spacing=8)
        box.add(knoepfe)
        reset = Gtk.Button(label='Alles auf Standard')
        reset.connect('clicked', self.alles_standard)
        knoepfe.pack_start(reset, False, False, 0)
        ok = Gtk.Button(label='Übernehmen')
        ok.get_style_context().add_class('suggested-action')
        ok.connect('clicked', self.uebernehmen)
        knoepfe.pack_end(ok, False, False, 0)

    # --- Oberfläche ---
    def detail_aktualisieren(self, sname):
        z = self.zeilen[sname]
        aid = z['combo'].get_active_id()
        d = z['detail']
        if aid == 'eigene_tasten':
            keys = z['daten'].get('keys')
            d.set_label(kombi_text(keys) if keys else 'Kombination aufnehmen …')
            d.set_sensitive(True); d.set_opacity(1)
        elif aid == 'befehl':
            d.set_label(z['daten'].get('befehl') or 'Befehl eingeben …')
            d.set_sensitive(True); d.set_opacity(1)
        else:
            d.set_label(''); d.set_sensitive(False); d.set_opacity(0)

    def aktion_geaendert(self, combo, sname):
        aid = combo.get_active_id()
        self.zeilen[sname]['daten']['aktion'] = aid
        self.detail_aktualisieren(sname)
        if aid == 'eigene_tasten' and not self.zeilen[sname]['daten'].get('keys'):
            self.detail_klick(None, sname)
        elif aid == 'befehl' and not self.zeilen[sname]['daten'].get('befehl'):
            self.detail_klick(None, sname)

    def detail_klick(self, _b, sname):
        z = self.zeilen[sname]
        aid = z['combo'].get_active_id()
        if aid == 'eigene_tasten':
            dlg = Aufnahme(self)
            if dlg.run() == Gtk.ResponseType.OK and dlg.keys:
                z['daten']['keys'] = dlg.keys
            dlg.destroy()
        elif aid == 'befehl':
            dlg = Gtk.Dialog(title='Programm / Befehl', transient_for=self, modal=True)
            dlg.add_buttons('Abbrechen', Gtk.ResponseType.CANCEL, 'OK', Gtk.ResponseType.OK)
            dlg.set_default_response(Gtk.ResponseType.OK)
            ca = dlg.get_content_area(); ca.set_spacing(8); ca.set_border_width(12)
            ca.add(Gtk.Label(label='Befehl, der beim Drücken ausgeführt wird\n(z. B. firefox, gnome-calculator, nemo):', xalign=0))
            e = Gtk.Entry(text=z['daten'].get('befehl', ''), activates_default=True)
            e.set_width_chars(40)
            ca.add(e)
            dlg.show_all()
            if dlg.run() == Gtk.ResponseType.OK and e.get_text().strip():
                z['daten']['befehl'] = e.get_text().strip()
            dlg.destroy()
        self.detail_aktualisieren(sname)

    def alles_standard(self, _b):
        for z in self.zeilen.values():
            z['combo'].set_active_id('standard')

    def meldung(self, text, typ=Gtk.MessageType.INFO):
        d = Gtk.MessageDialog(transient_for=self, modal=True, message_type=typ,
                              buttons=Gtk.ButtonsType.OK, text=text)
        d.run(); d.destroy()

    # --- Speichern ---
    def uebernehmen(self, _b):
        divert = {}
        regeln = []
        neue_belegung = {}
        for sname, sid, anzeige in TASTEN:
            z = self.zeilen[sname]
            aid = z['combo'].get_active_id() or 'standard'
            daten = dict(z['daten']); daten['aktion'] = aid
            neue_belegung[sname] = daten

            if aid == 'standard':
                divert[sid] = 0
                continue
            if aid == 'eigene_tasten' and not daten.get('keys'):
                self.meldung(f'„{anzeige}“: Bitte erst eine Tastenkombination aufnehmen.', Gtk.MessageType.WARNING); return
            if aid == 'befehl' and not daten.get('befehl'):
                self.meldung(f'„{anzeige}“: Bitte erst einen Befehl eingeben.', Gtk.MessageType.WARNING); return

            divert[sid] = 1
            if aid == 'aus':
                continue
            elif aid == 'eigene_tasten':
                aktion = {'KeyPress': [daten['keys'], 'click']}
            elif aid == 'befehl':
                aktion = {'Execute': ['sh', '-c', daten['befehl']]}
            else:
                aktion = AKTION[aid][2]
            regeln.append([{'Key': [sname, 'pressed']}, aktion])

        try:
            solaar_stoppen()

            with open(SOLAAR_CFG) as f:
                cfg = yaml.safe_load(f)
            geraet = next((g for g in cfg[1:] if isinstance(g, dict) and g.get('_NAME') == GERAET), None)
            if geraet is None:
                raise RuntimeError(f'„{GERAET}“ ist in Solaars Konfiguration nicht zu finden.\n'
                                   'Ist die Maus eingeschaltet? Starte Solaar einmal und versuch es erneut.')
            geraet.setdefault('divert-keys', {}).update(divert)
            shutil.copy2(SOLAAR_CFG, SOLAAR_CFG + '.bak')
            with open(SOLAAR_CFG, 'w') as f:
                yaml.safe_dump(cfg, f, default_flow_style=None, width=150, allow_unicode=True)

            with open(SOLAAR_RULES, 'w') as f:
                if regeln:
                    f.write('%YAML 1.3\n# Erzeugt von „MX Master 3S – Tasten belegen“. Änderungen hier werden überschrieben.\n')
                    yaml.safe_dump_all(regeln, f, explicit_start=True, default_flow_style=None, allow_unicode=True)

            os.makedirs(os.path.dirname(EIGENE_CFG), exist_ok=True)
            with open(EIGENE_CFG, 'w') as f:
                json.dump(neue_belegung, f, indent=2, ensure_ascii=False)
            self.belegung = neue_belegung
        except Exception as e:
            solaar_starten()
            self.meldung(f'Speichern fehlgeschlagen:\n{e}', Gtk.MessageType.ERROR)
            return

        solaar_starten()
        self.meldung('Gespeichert ✔\n\nDie neue Tastenbelegung ist in ein paar Sekunden aktiv.')


if __name__ == '__main__':
    w = Fenster()
    w.connect('destroy', Gtk.main_quit)
    w.show_all()
    Gtk.main()
