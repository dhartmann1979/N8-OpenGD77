// Kanal-Editor mit Bandwahl und Live-Hinweisen der Freifunk-Regeln.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';
import 'package:n8gd77/freifunk.dart' as ff;

import '../common.dart';
import '../state.dart';
import '../theme.dart';

/// Öffnet den Editor. Liefert true, wenn etwas geändert wurde.
Future<void> editChannel(BuildContext context, Channel c, {bool isNew = false}) =>
    showDialog(context: context, builder: (_) => _ChannelDialog(c.copy(), c.number, isNew));

class _ChannelDialog extends StatefulWidget {
  final Channel c;
  final int oldNumber;
  final bool isNew;
  const _ChannelDialog(this.c, this.oldNumber, this.isNew);
  @override
  State<_ChannelDialog> createState() => _ChannelDialogState();
}

class _ChannelDialogState extends State<_ChannelDialog> {
  late final Channel c = widget.c;
  late final number = TextEditingController(text: '${c.number}');
  late final name = TextEditingController(text: c.name);
  late final rx = TextEditingController(text: mhzText(c.rxHz));
  late final tx = TextEditingController(text: mhzText(c.txHz));
  late final rxTone = TextEditingController(text: c.rxTone);
  late final txTone = TextEditingController(text: c.txTone);
  late final cc = TextEditingController(text: '${c.colorCode}');
  late final tot = TextEditingController(text: '${c.tot}');
  late final sq = TextEditingController(text: '${c.squelch}');

  int? get rxHz => toHz(rx.text);
  int? get txHz => toHz(tx.text);

  Channel _read() => c.copy()
    ..number = int.tryParse(number.text) ?? c.number
    ..name = name.text.trim()
    ..rxHz = rxHz ?? 0
    ..txHz = txHz ?? 0
    ..rxTone = normalizeTone(rxTone.text)
    ..txTone = normalizeTone(txTone.text)
    ..colorCode = (int.tryParse(cc.text) ?? 0).clamp(0, 15)
    ..tot = (int.tryParse(tot.text) ?? 0).clamp(0, 495)
    ..squelch = (int.tryParse(sq.text) ?? 0).clamp(0, 21);

  List<String> _notes(AppState s) {
    if (rxHz == null || txHz == null) return ['Frequenz bitte in MHz angeben, z. B. 145.500'];
    final r = _read();
    final out = [...ff.notes(r, s.freifunk)];
    final tb = s.bandOf(r.txHz);
    if (!r.rxOnly && (tb == null || tb.tx == 'nein')) {
      out.add('TX ${mhzText(r.txHz)} MHz liegt ${tb != null ? 'in „${tb.name}“ (nur Empfang)' : 'in keinem Sendeband'} – bitte „nur Empfang“ setzen');
    }
    if (tb != null && tb.tx == 'afu' && !r.rxOnly) out.add('${tb.name}: Senden nur mit Amateurfunk-Zulassung');
    return out;
  }

  void _save(AppState s) {
    final n = _read();
    if (n.name.isEmpty || rxHz == null || txHz == null) {
      s.toast('Name und Frequenzen fehlen', bad: true);
      return;
    }
    if (n.number < 1 || n.number > 1024) {
      s.toast('Kanalnummer 1 bis 1024', bad: true);
      return;
    }
    if (n.number != widget.oldNumber && s.cp.channels.any((x) => x.number == n.number)) {
      s.toast('Kanal ${n.number} gibt es schon', bad: true);
      return;
    }
    s.cp.channels
      ..removeWhere((x) => x.number == widget.oldNumber && !widget.isNew)
      ..add(n)
      ..sort((a, b) => a.number.compareTo(b.number));
    if (!widget.isNew && n.number != widget.oldNumber) {
      for (final z in s.cp.zones) {
        for (var i = 0; i < z.channels.length; i++) {
          if (z.channels[i] == widget.oldNumber) z.channels[i] = n.number;
        }
      }
    }
    s.changed(now: true);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final txh = txHz ?? 0;
    final chName = ffChannelName(txh) ?? ffBandName(txh);
    final rb = rxHz == null ? null : s.bandOf(rxHz!);
    final dmr = c.mode == Mode.dmr;
    final notes = _notes(s);
    Widget f(String label, TextEditingController t, {double w = 150, bool num = false, String? hint, int? max}) => SizedBox(
          width: w,
          child: TextField(
            controller: t,
            maxLength: max,
            keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : null,
            inputFormatters: num ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))] : null,
            decoration: InputDecoration(labelText: label, hintText: hint, counterText: ''),
            onChanged: (_) => setState(() {}),
          ),
        );
    Widget check(String label, bool v, ValueChanged<bool> on) => Row(mainAxisSize: MainAxisSize.min, children: [
          Checkbox(value: v, onChanged: (x) => setState(() => on(x ?? false))),
          Text(label, style: const TextStyle(fontSize: 13)),
        ]);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              H2(widget.isNew ? 'Neuer Kanal' : 'Kanal ${widget.oldNumber}'),
              const Spacer(),
              if (chName != null) Chip8(chName, color: ffChannelName(txh) != null ? N8.green : null, icon: 'freifunk'),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 12, children: [
              f('Nummer', number, w: 90, num: true),
              f('Name', name, w: 220, max: 16),
              Select8<int>(
                width: 340,
                label: 'Band',
                value: rb == null ? -1 : s.bands.indexOf(rb),
                items: [(-1, '– frei –'), for (var i = 0; i < s.bands.length; i++) (i, '${s.bands[i].name} · ${mhzText(s.bands[i].fromHz)}–${mhzText(s.bands[i].toHz)}')],
                onChanged: (i) {
                  if (i < 0) return;
                  final b = s.bands[i];
                  final r = rxHz;
                  setState(() {
                    if (r == null || r < b.fromHz || r > b.toHz) {
                      rx.text = mhzText(b.fromHz);
                      tx.text = mhzText(b.fromHz);
                    }
                    if (b.tx == 'nein') c.rxOnly = true;
                  });
                },
              ),
              f('RX MHz', rx, num: true),
              f('TX MHz', tx, num: true),
              Select8<Mode>(width: 110, label: 'Art', value: c.mode, items: const [(Mode.fm, 'FM'), (Mode.dmr, 'DMR')], onChanged: (v) => setState(() => c.mode = v)),
              Select8<int>(
                width: 170,
                label: 'Leistung',
                value: c.power,
                items: [(0, 'Grundeinstellung'), for (var i = 0; i < powerLevels.length; i++) (i + 1, powerLevels[i])],
                onChanged: (v) => setState(() => c.power = v),
              ),
              if (!dmr) ...[
                Select8<bool>(width: 140, label: 'Bandbreite', value: c.wide, items: const [(false, '12,5 kHz'), (true, '25 kHz')], onChanged: (v) => setState(() => c.wide = v)),
                f('RX-Ton', rxTone, hint: '88.5 oder D023N'),
                f('TX-Ton', txTone, hint: '88.5 oder D023N'),
              ],
              if (dmr) ...[
                f('Colorcode', cc, w: 110, num: true),
                Select8<int>(width: 120, label: 'Zeitschlitz', value: c.timeslot, items: const [(1, 'TS 1'), (2, 'TS 2')], onChanged: (v) => setState(() => c.timeslot = v)),
                Select8<int>(
                  width: 220,
                  label: 'Kontakt',
                  value: c.contact,
                  items: [(0, '–'), for (final k in s.cp.contacts) (k.number, '${k.name} (${k.id})')],
                  onChanged: (v) => setState(() => c.contact = v),
                ),
                Select8<int>(
                  width: 200,
                  label: 'RX-Gruppe',
                  value: c.rxGroup,
                  items: [(0, '–'), for (final g in s.cp.rxGroups) (g.number, g.name)],
                  onChanged: (v) => setState(() => c.rxGroup = v),
                ),
              ],
              f('Sendezeit max. (s)', tot, w: 150, num: true),
              f('Rauschsperre', sq, w: 120, num: true),
            ]),
            const SizedBox(height: 6),
            Wrap(children: [
              check('nur Empfang', c.rxOnly, (v) => c.rxOnly = v),
              check('Suchlauf: in Zone überspringen', c.skipZone, (v) => c.skipZone = v),
              check('Suchlauf: überall überspringen', c.skipAll, (v) => c.skipAll = v),
            ]),
            if (notes.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x1FFFD60A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0x59FFD60A)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final n in notes) Text('• $n', style: const TextStyle(fontSize: 13, color: Color(0xFFFFE36A), height: 1.4)),
                ]),
              ),
            const SizedBox(height: 16),
            Row(children: [
              if (!widget.isNew)
                PillButton('Löschen', icon: 'delete', danger: true, onPressed: () {
                  s.removeChannels({widget.oldNumber});
                  Navigator.pop(context);
                }),
              const Spacer(),
              PillButton('Abbrechen', onPressed: () => Navigator.pop(context)),
              const SizedBox(width: 8),
              PillButton('Übernehmen', icon: 'check', primary: true, onPressed: () => _save(s)),
            ]),
          ]),
        ),
      ),
    );
  }
}
