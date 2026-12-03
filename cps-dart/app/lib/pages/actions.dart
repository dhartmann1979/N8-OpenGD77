// Aktionen, die von mehreren Seiten aus erreichbar sind.
import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../state.dart';
import '../widgets/pick_dialog.dart';

Future<void> readDevice(BuildContext context) async {
  final s = AppScope.read(context);
  if (s.cp.channels.isNotEmpty &&
      !await confirm(context, 'Vom Gerät lesen', 'Der Codeplug im CPS wird durch den Inhalt des Geräts ersetzt. Weiter?', warn: true)) {
    return;
  }
  await s.run(s.readDevice);
}

Future<void> writeDevice(BuildContext context) async {
  final s = AppScope.read(context);
  s.flush();
  final n = s.notes.values.fold(0, (a, l) => a + l.length);
  if (!await confirm(
      context,
      'Codeplug schreiben',
      'Codeplug aufs Gerät schreiben?${n > 0 ? '\n\n$n Hinweise der Freifunk-Regeln werden dabei angewendet.' : ''}\n'
          'Das Gerät startet danach neu.',
      warn: true)) {
    return;
  }
  await s.run(s.writeDevice);
}

Future<void> updateLists(BuildContext context) => AppScope.read(context).run(AppScope.read(context).updateLists);

Future<void> writeIds(BuildContext context) async {
  final s = AppScope.read(context);
  if (!await confirm(context, 'DMR-IDs schreiben', 'DMR-IDs aufs Gerät schreiben? Das Gerät startet danach neu.', warn: true)) {
    return;
  }
  await s.run(s.writeDmrIds);
}

Future<void> pickFromPresets(BuildContext context) async {
  final s = AppScope.read(context);
  s.reloadLists();
  final lists = s.presets.map((p) => p.list).toSet().toList();
  await showPickDialog<Preset>(
    context,
    PickConfig(
      title: 'Aus Frequenzliste',
      lists: lists,
      head: const ['Name', 'RX MHz', 'TX MHz', 'Art', 'Hinweis'],
      items: (list, q, _, _) async =>
          s.presets.where((p) => p.list == list && (q.isEmpty || p.name.toLowerCase().contains(q.toLowerCase()))).toList(),
      row: (p) => [p.name, mhzText(p.rxHz), mhzText(p.txHz), p.dmr ? 'DMR' : 'FM', p.note],
      zoneName: (list, _) => list,
      add: (items, zone) => s.toast(s.addChannels([for (final p in items) s.channelFromPreset(p)], zone)),
    ),
  );
}

Future<void> pickFromRepeaters(BuildContext context) async {
  final s = AppScope.read(context);
  final bands = <String, (int, int)>{};
  for (final b in s.bands.where((b) => b.tx == 'afu')) {
    final name = b.name.split(':').first.trim();
    final g = bands[name];
    bands[name] = g == null ? (b.fromHz, b.toHz) : (g.$1 < b.fromHz ? g.$1 : b.fromHz, g.$2 > b.toHz ? g.$2 : b.toHz);
  }
  const all = 'Alle Bänder';
  final loc = s.setting('locator');
  final near = loc.isEmpty ? null : locatorToLatLon(loc);
  await showPickDialog<Repeater>(
    context,
    PickConfig(
      title: near != null ? 'Aus Relaisliste (Umkreis um $loc)' : 'Aus Relaisliste (Rufzeichen, Ort, Land oder Netz)',
      lists: [all, ...bands.keys],
      modeFilter: true,
      radius: near != null,
      head: ['Rufzeichen', 'Ort', 'Art', 'RX MHz', 'TX MHz', 'Ton / CC', 'Band', if (near != null) 'km', 'Quelle'],
      items: (list, q, mode, radius) async {
        final r = s.store.findRepeaters(RepeaterQuery(text: q, mode: mode, near: near, radiusKm: near != null ? radius : 0));
        final b = bands[list];
        return b == null ? r : r.where((x) => x.rxHz >= b.$1 && x.rxHz <= b.$2).toList();
      },
      row: (r) => [
        r.callsign,
        r.city.isNotEmpty ? r.city : r.country,
        r.mode.toUpperCase(),
        mhzText(r.rxHz),
        mhzText(r.txHz),
        r.mode == 'dmr' ? 'CC${r.colorCode}' : (r.tone.isEmpty ? '–' : r.tone),
        s.bandGroup(r.rxHz),
        if (near != null) r.distanceKm == null ? '?' : '${r.distanceKm!.round()}',
        r.network.isNotEmpty ? '${r.network} (${r.source})' : r.source,
      ],
      zoneName: (list, q) => q.isNotEmpty ? q : (list == all ? 'Relais' : 'Relais $list'),
      add: (items, zone) => s.toast(s.addChannels([
        for (final r in items)
          Channel(
            name: cut('${r.callsign} ${r.city}', 16).trim(),
            rxHz: r.rxHz,
            txHz: r.txHz,
            mode: r.mode == 'fm' ? Mode.fm : Mode.dmr,
            txTone: r.mode == 'fm' ? r.tone : '',
            colorCode: r.colorCode,
            timeslot: 1,
            power: ffBandName(r.txHz) != null ? 3 : 0,
          )
      ], zone)),
    ),
  );
}

Future<void> pickFromBandplan(BuildContext context) async {
  final s = AppScope.read(context);
  await showPickDialog<Band>(
    context,
    PickConfig(
      title: 'Aus Bandplan (je Band ein Kanal am Bandanfang)',
      head: const ['Band', 'von MHz', 'bis MHz', 'Senden', 'Hinweis'],
      items: (_, q, _, _) async => s.bands.where((b) => q.isEmpty || b.name.toLowerCase().contains(q.toLowerCase())).toList(),
      row: (b) => [b.name, mhzText(b.fromHz), mhzText(b.toHz), bandTx[b.tx] ?? b.tx, b.note],
      zoneName: (_, _) => 'Bänder',
      add: (items, zone) => s.toast(s.addChannels([
        for (final b in items)
          Channel(
            name: cut(b.name, 16),
            rxHz: b.fromHz,
            txHz: b.fromHz,
            rxOnly: b.tx == 'nein' || (s.freifunk && ffChannelName(b.fromHz) == null),
            power: ffBandName(b.fromHz) != null ? 3 : 0,
            colorCode: 1,
            timeslot: 1,
          )
      ], zone)),
    ),
  );
}
