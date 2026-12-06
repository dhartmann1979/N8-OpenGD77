// Kanäle: Tabelle mit Suche, Filtern, Sortierung, Mehrfachauswahl, Sammeländerung und Austausch.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/channel_dialog.dart';
import 'actions.dart';

class ChannelsPage extends StatefulWidget {
  const ChannelsPage({super.key});
  @override
  State<ChannelsPage> createState() => _ChannelsPageState();
}

class _ChannelsPageState extends State<ChannelsPage> {
  String q = '', mode = '', band = '', sortKey = 'number';
  int dir = 1;
  final sel = <int>{};
  int? lastPicked;

  @override
  void initState() {
    super.initState();
    // N8_EDIT=<kanal> öffnet beim Start den Editor (für Handbuch-Bilder).
    final e = int.tryParse(Platform.environment['N8_EDIT'] ?? '');
    if (e != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final s = AppScope.read(context);
        final c = s.cp.channels.where((x) => x.number == e).firstOrNull;
        if (c != null) editChannel(context, c);
      });
    }
  }

  List<Channel> _visible(AppState s) {
    final ql = q.toLowerCase();
    Comparable val(Channel c) => switch (sortKey) {
          'name' => c.name.toLowerCase(),
          'rx' => c.rxHz,
          'tx' => c.txHz,
          'band' => s.bandGroup(c.rxHz),
          'mode' => c.mode.name,
          'power' => c.power,
          _ => c.number,
        };
    final l = s.cp.channels
        .where((c) =>
            (ql.isEmpty || c.name.toLowerCase().contains(ql) || mhzText(c.rxHz).contains(ql) || mhzText(c.txHz).contains(ql)) &&
            (mode.isEmpty || c.mode.name == mode) &&
            (band.isEmpty || s.bandGroup(c.rxHz) == band))
        .toList();
    l.sort((a, b) {
      final r = val(a).compareTo(val(b));
      return (r != 0 ? r : a.number.compareTo(b.number)) * dir;
    });
    return l;
  }

  String _tone(Channel c) {
    if (c.mode == Mode.dmr) return 'CC${c.colorCode} · TS${c.timeslot}';
    final t = [if (c.rxTone.isNotEmpty) 'RX ${c.rxTone}', if (c.txTone.isNotEmpty) 'TX ${c.txTone}'].join(' · ');
    return t.isEmpty ? '–' : t;
  }

  String _power(int p) => p == 0 ? 'Grundeinst.' : powerLevels[(p - 1).clamp(0, powerLevels.length - 1)];

  List<Channel> _selected(AppState s) => s.cp.channels.where((c) => sel.contains(c.number)).toList();

  void _bulk(AppState s, void Function(Channel) f) {
    for (final c in _selected(s)) {
      f(c);
    }
    s.changed(now: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    sel.retainAll(s.cp.channels.map((c) => c.number));
    final rows = _visible(s);
    final groups = s.cp.channels.map((c) => s.bandGroup(c.rxHz)).where((g) => g.isNotEmpty).toSet().toList()..sort();
    if (!groups.contains(band)) band = '';
    final narrow = MediaQuery.sizeOf(context).width < 900;
    return Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 10 : 16, 0, narrow ? 10 : 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 220,
            child: TextField(
              decoration: const InputDecoration(
                  hintText: 'Suchen …', prefixIcon: Padding(padding: EdgeInsets.all(10), child: N8Icon('search', size: 16, color: N8.dim))),
              onChanged: (v) => setState(() => q = v.trim()),
            ),
          ),
          if (s.expert) ...[
            Select8<String>(
                width: 140, value: mode, items: const [('', 'FM + DMR'), ('fm', 'nur FM'), ('dmr', 'nur DMR')], onChanged: (v) => setState(() => mode = v)),
            Select8<String>(
                width: 160, value: band, items: [('', 'Alle Bänder'), for (final g in groups) (g, g)], onChanged: (v) => setState(() => band = v)),
          ],
          PillButton('Aus Frequenzliste', icon: 'freq', onPressed: () => pickFromPresets(context)),
          PillButton('Aus Relaisliste', icon: 'repeater', onPressed: () => pickFromRepeaters(context)),
          if (s.expert) PillButton('Aus Bandplan', icon: 'band', onPressed: () => pickFromBandplan(context)),
          PillButton('Neuer Kanal', icon: 'add', primary: true, onPressed: () {
            final n = s.freeChannelNumber();
            if (n == null) {
              s.toast('Alle 1024 Kanäle sind belegt', bad: true);
              return;
            }
            editChannel(context, Channel(number: n, name: '', rxHz: 145500000, txHz: 145500000, power: s.defaultPower(145500000), colorCode: s.defaultColorCode, timeslot: s.defaultTimeslot), isNew: true);
          }),
          if (s.expert) _exchangeMenu(context, s),
        ]),
        if (s.expert && sel.isNotEmpty) ...[const SizedBox(height: 10), _bulkBar(context, s)],
        const SizedBox(height: 10),
        Expanded(
          child: Glass(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            child: Column(children: [
              _header(rows, narrow),
              const Divider(height: 1),
              Expanded(
                child: s.cp.channels.isEmpty
                    ? const Center(child: Dim('Noch keine Kanäle. Lies das Gerät aus oder füge Kanäle aus den Frequenzlisten hinzu.'))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemExtent: narrow ? 52 : 40,
                        itemBuilder: (_, i) => _row(context, s, rows[i], rows, narrow),
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 4, 0),
                child: Row(children: [
                  Dim('${rows.length} von ${s.cp.channels.length} Kanälen · ${1024 - s.cp.channels.length} frei'),
                  const Spacer(),
                  if (s.expert)
                    PillButton('Neu nummerieren', small: true, tooltip: 'Kanäle lückenlos ab 1 nummerieren, Zonen werden angepasst',
                        onPressed: () => _renumber(context, s)),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _cell(String t, int flex, {Color? color, bool mono = false, FontWeight? w}) => Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(t,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: color, fontWeight: w, fontFeatures: mono ? const [FontFeature.tabularFigures()] : null)),
        ),
      );

  Widget _header(List<Channel> rows, bool narrow) {
    Widget h(String label, String key, int flex) => Expanded(
          flex: flex,
          child: InkWell(
            onTap: () => setState(() {
              dir = sortKey == key ? -dir : 1;
              sortKey = key;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(children: [
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: N8.dim, fontWeight: FontWeight.w600))),
                if (sortKey == key) N8Icon(dir > 0 ? 'up' : 'down', size: 12, color: N8.accent),
              ]),
            ),
          ),
        );
    return Row(children: [
      SizedBox(
        width: 40,
        child: Checkbox(
          value: rows.isNotEmpty && rows.every((c) => sel.contains(c.number)),
          onChanged: (v) => setState(() => v == true ? sel.addAll(rows.map((c) => c.number)) : sel.removeAll(rows.map((c) => c.number))),
        ),
      ),
      h('Nr.', 'number', 2),
      h('Name', 'name', 5),
      h('RX MHz', 'rx', 4),
      if (!narrow) h('TX MHz', 'tx', 4),
      if (!narrow) h('Band', 'band', 5),
      h('Art', 'mode', 2),
      if (!narrow) h('Leistung', 'power', 3),
      if (!narrow) const Expanded(flex: 4, child: Padding(padding: EdgeInsets.all(6), child: Text('Ton / CC·TS', style: TextStyle(fontSize: 12.5, color: N8.dim, fontWeight: FontWeight.w600)))),
      const Expanded(flex: 5, child: Padding(padding: EdgeInsets.all(6), child: Text('Hinweis', style: TextStyle(fontSize: 12.5, color: N8.dim, fontWeight: FontWeight.w600)))),
    ]);
  }

  Widget _row(BuildContext context, AppState s, Channel c, List<Channel> rows, bool narrow) {
    final notes = s.notes[c.number] ?? const [];
    final picked = sel.contains(c.number);
    void toggle({bool range = false}) => setState(() {
          if (range && lastPicked != null) {
            final vis = rows.map((x) => x.number).toList();
            final a = vis.indexOf(lastPicked!), b = vis.indexOf(c.number);
            if (a >= 0 && b >= 0) sel.addAll(vis.sublist(a < b ? a : b, (a < b ? b : a) + 1));
          } else if (picked) {
            sel.remove(c.number);
          } else {
            sel.add(c.number);
          }
          lastPicked = c.number;
        });
    final hint = [if (c.rxOnly) 'nur RX', ...notes].join(' · ');
    return Material(
      color: picked ? const Color(0x245AC8FA) : (notes.isNotEmpty ? const Color(0x14FFD60A) : Colors.transparent),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          final k = HardwareKeyboard.instance;
          if (k.isControlPressed || k.isMetaPressed || k.isShiftPressed) {
            toggle(range: k.isShiftPressed);
          } else {
            editChannel(context, c);
          }
        },
        onLongPress: () => toggle(),
        child: Row(children: [
          SizedBox(width: 40, child: Checkbox(value: picked, onChanged: (_) => toggle())),
          _cell('${c.number}', 2, color: N8.dim, mono: true),
          _cell(c.name, 5, w: FontWeight.w600),
          _cell(mhzText(c.rxHz), 4, mono: true),
          if (!narrow) _cell(mhzText(c.txHz), 4, mono: true),
          if (!narrow) _cell(s.bandOf(c.rxHz)?.name ?? '', 5, color: N8.dim),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: (c.mode == Mode.dmr ? N8.violet : N8.accent).withValues(alpha: 0.2),
                ),
                child: Text(c.mode == Mode.dmr ? 'DMR' : 'FM',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.mode == Mode.dmr ? const Color(0xFFE0B0FF) : const Color(0xFFA6E4FF))),
              ),
            ),
          ),
          if (!narrow) _cell(_power(c.power), 3),
          if (!narrow) _cell(_tone(c), 4, color: N8.dim),
          _cell(hint, 5, color: notes.isNotEmpty ? const Color(0xFFFFE36A) : N8.dim),
        ]),
      ),
    );
  }

  Widget _bulkBar(BuildContext context, AppState s) {
    Widget menu<T>(String label, List<(T, String)> items, void Function(T) f) => PopupMenuButton<T>(
          onSelected: f,
          itemBuilder: (_) => [for (final (v, t) in items) PopupMenuItem(value: v, child: Text(t))],
          child: Chip8('$label …'),
        );
    return Glass(
      tint: const Color(0x1F5AC8FA),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('${sel.length} ausgewählt', style: const TextStyle(fontWeight: FontWeight.w700)),
        menu<int>('Leistung', [(0, 'Grundeinstellung'), for (var i = 0; i < powerLevels.length; i++) (i + 1, powerLevels[i])],
            (v) => _bulk(s, (c) => c.power = v)),
        menu<Mode>('Art', const [(Mode.fm, 'FM'), (Mode.dmr, 'DMR')], (v) => _bulk(s, (c) => c.mode = v)),
        menu<int>('Zeitschlitz', const [(1, 'TS 1'), (2, 'TS 2')], (v) => _bulk(s, (c) => c.timeslot = v)),
        menu<int>('Color Code', [for (var i = 0; i < 16; i++) (i, 'CC $i')], (v) => _bulk(s, (c) => c.colorCode = v)),
        menu<bool>('Nur Empfang', const [(true, 'an'), (false, 'aus')], (v) => _bulk(s, (c) => c.rxOnly = v)),
        menu<int>('In Zone', [for (var i = 0; i < s.cp.zones.length; i++) (i, s.cp.zones[i].name), (-1, 'Neue Zone …')], (v) => _toZone(s, v)),
        PillButton('Duplizieren', icon: 'copy', small: true, onPressed: () {
          final copies = [for (final c in _selected(s)) c.copy()..name = '${cut(c.name, 14)} 2'];
          sel.clear();
          s.toast(s.addChannels(copies, null));
        }),
        PillButton('Als eigene Liste', icon: 'lists', small: true, onPressed: () => _asList(context, s)),
        PillButton('Löschen', icon: 'delete', small: true, danger: true, onPressed: () async {
          final n = sel.length;
          if (!await confirm(context, 'Kanäle löschen', '$n Kanäle löschen? Sie werden auch aus allen Zonen entfernt.', warn: true)) return;
          s.removeChannels({...sel});
          setState(sel.clear);
          s.toast('$n Kanäle gelöscht');
        }),
        PillButton('Auswahl aufheben', small: true, onPressed: () => setState(sel.clear)),
      ]),
    );
  }

  void _toZone(AppState s, int v) {
    Zone z;
    if (v < 0) {
      if (s.cp.zones.length >= 68) {
        s.toast('Höchstens 68 Zonen', bad: true);
        return;
      }
      z = Zone(name: 'Zone ${s.cp.zones.length + 1}');
      s.cp.zones.add(z);
    } else {
      z = s.cp.zones[v];
    }
    final add = _selected(s).map((c) => c.number).where((n) => !z.channels.contains(n)).toList();
    final room = 80 - z.channels.length;
    z.channels.addAll(add.take(room));
    s.changed(now: true);
    s.toast(add.length > room ? 'Zone „${z.name}“ ist voll (80), ${add.length - room} nicht aufgenommen' : '${add.length} Kanäle in „${z.name}“',
        bad: add.length > room);
  }

  Future<void> _asList(BuildContext context, AppState s) async {
    final now = DateTime.now();
    final c = TextEditingController(text: 'Auswahl ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}');
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Als eigene Liste speichern'),
        content: SizedBox(width: 360, child: TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Name der Liste'))),
        actions: [
          PillButton('Abbrechen', onPressed: () => Navigator.pop(d)),
          PillButton('Speichern', primary: true, onPressed: () => Navigator.pop(d, c.text.trim())),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final items = [
      for (final ch in _selected(s))
        Preset(list: name, name: ch.name, rxHz: ch.rxHz, txHz: ch.txHz, dmr: ch.mode == Mode.dmr, tone: ch.txTone, rxOnly: ch.rxOnly)
    ];
    try {
      s.store.saveUserList(name, items);
      s.reloadLists();
      s.toast('Eigene Liste „$name“ mit ${items.length} Einträgen gespeichert');
    } catch (e) {
      s.toast('$e', bad: true);
    }
  }

  Future<void> _renumber(BuildContext context, AppState s) async {
    if (!await confirm(context, 'Neu nummerieren', 'Alle Kanäle lückenlos ab 1 nummerieren (Reihenfolge bleibt)? Zonen werden angepasst.')) return;
    final map = <int, int>{};
    s.cp.channels.sort((a, b) => a.number.compareTo(b.number));
    for (var i = 0; i < s.cp.channels.length; i++) {
      map[s.cp.channels[i].number] = i + 1;
      s.cp.channels[i].number = i + 1;
    }
    for (final z in s.cp.zones) {
      z.channels = [for (final n in z.channels) if (map[n] != null) map[n]!];
    }
    sel.clear();
    s.changed(now: true);
    s.toast('Kanäle neu nummeriert');
  }

  Widget _exchangeMenu(BuildContext context, AppState s) => PopupMenuButton<String>(
        onSelected: (v) => _exchange(context, s, v),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'csv-export', child: Text('Kanäle als CSV speichern')),
          PopupMenuItem(value: 'csv-import', child: Text('Kanäle aus CSV hinzufügen')),
          PopupMenuItem(value: 'qdmr', child: Text('Codeplug für qdmr (RT3S / MD-UV380) speichern')),
        ],
        child: const Chip8('Austausch …', icon: 'exchange'),
      );

  Future<void> _exchange(BuildContext context, AppState s, String v) async {
    s.flush();
    final call = s.cp.callsign.isEmpty ? null : s.cp.callsign;
    try {
      switch (v) {
        case 'csv-export':
          final p = await saveBytes('${call ?? 'kanaele'}.csv', Uint8List.fromList(utf8.encode(channelsToCsv(s.cp))));
          if (p != null) s.toast('Gespeichert: $p');
        case 'csv-import':
          final f = await pickBytes(['csv', 'txt']);
          if (f == null) return;
          final (list, notes) = channelsFromCsv(utf8.decode(f.$2, allowMalformed: true), s.cp);
          s.toast(s.addChannels(list, null));
          if (notes.isNotEmpty) {
            s.toast('${list.length} Kanäle übernommen, ${notes.length} Zeilen übersprungen: ${notes.take(3).join('; ')}', bad: true);
          }
        case 'qdmr':
          final p = await saveBytes('${call ?? 'codeplug'}-qdmr.yaml', Uint8List.fromList(utf8.encode(toQdmrYaml(s.cp, s.freifunk))));
          if (p != null) s.toast('Gespeichert: $p');
      }
    } catch (e) {
      s.toast('$e', bad: true);
    }
  }
}
