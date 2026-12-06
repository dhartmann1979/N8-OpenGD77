// Gerät: Schnittstelle, Lesen/Schreiben, Datei, Rufzeichen, Betriebsart, Grundeinstellungen und Übersicht.
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../main.dart';
import '../state.dart';
import '../theme.dart';
import 'actions.dart';

class DevicePage extends StatelessWidget {
  const DevicePage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [Expanded(child: Dim(k, small: false)), Text(v, style: const TextStyle(fontWeight: FontWeight.w700))]),
        );
    return PageBody(children: [
      if (s.freifunk)
        const Banner8(
          color: N8.green,
          child: Text('Betriebsart Freifunk. Gesendet wird nur auf PMR446 (16 Kanäle, FM und DMR, höchstens 500 mW) und Freenet (6 Kanäle, FM und DMR, höchstens 1 W). Die OpenN8-Firmware sperrt das Senden auf allen anderen '
              'Kanälen, selbst im VFO; die Kanäle bleiben aber im Codeplug, so dass das Gerät nach dem Umschalten auf AFU wieder überall '
              'senden darf. Empfangen geht überall.'),
        ),
      CardGrid(children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('Funkgerät'),
            const SizedBox(height: 6),
            const Dim('Gerät normal einschalten und per USB verbinden. Beim Lesen wird automatisch eine Sicherung (.g77) abgelegt. '
                'Beim Schreiben überträgt das CPS nur die Teile, die sich seit dem Lesen geändert haben.'),
            const SizedBox(height: 12),
            Select8<String>(
              label: 'Schnittstelle',
              value: s.port ?? '',
              items: [('', 'automatisch'), for (final p in s.scan.cpsPorts) (p, p)],
              onChanged: (v) => s.setPort(v.isEmpty ? null : v),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              PillButton('Vom Gerät lesen', icon: 'read', onPressed: s.busy ? null : () => readDevice(context)),
              PillButton('Aufs Gerät schreiben', icon: 'write', primary: true, onPressed: s.busy ? null : () => writeDevice(context)),
            ]),
          ]),
        ),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('Datei'),
            const SizedBox(height: 6),
            const Dim('Codeplug im bekannten GD-77-Format (.g77, 128 KiB) öffnen oder speichern.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              PillButton('Datei öffnen …', icon: 'open', onPressed: s.busy
                  ? null
                  : () => s.run(() async {
                        final f = await pickBytes(['g77', 'bin']);
                        return f == null ? null : s.importFile(f.$2);
                      })),
              PillButton('Speichern unter …', icon: 'save', onPressed: s.busy
                  ? null
                  : () => s.run(() async {
                        final p = await saveBytes('${s.cp.callsign.isEmpty ? 'codeplug' : s.cp.callsign}.g77', s.exportImage());
                        return p == null ? null : 'Gespeichert: $p';
                      })),
            ]),
          ]),
        ),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('Codeplug'),
            const SizedBox(height: 10),
            SyncField(label: 'Rufzeichen', value: s.cp.callsign, maxLength: 8, upper: true, onChanged: (v) {
              s.cp.callsign = v.toUpperCase().length > 8 ? v.toUpperCase().substring(0, 8) : v.toUpperCase();
              s.changed();
            }),
            const SizedBox(height: 10),
            SyncField(label: 'DMR-ID', value: s.cp.dmrId == 0 ? '' : '${s.cp.dmrId}', number: true, onChanged: (v) {
              s.cp.dmrId = (int.tryParse(v) ?? 0).clamp(0, 16777215);
              s.changed();
            }),
            const SizedBox(height: 10),
            kv('Kanäle', '${s.cp.channels.length}'),
            kv('Zonen', '${s.cp.zones.length}'),
            kv('Kontakte', '${s.cp.contacts.length}'),
            kv('RX-Gruppen', '${s.cp.rxGroups.length}'),
            kv('Vorlage', s.hasDeviceImage ? 'vom Gerät' : 'leer (noch nicht gelesen)'),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      const _BaseCard(),
      const SizedBox(height: 14),
      const Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H2('So geht\'s am schnellsten'),
          SizedBox(height: 8),
          Dim('1. Codeplug vom Gerät lesen (das sichert gleichzeitig den alten Stand).\n'
              '2. Unter „Kanäle“ mit „Aus Frequenzliste“ oder „Aus Relaisliste“ Kanäle hinzufügen – PMR446, Freenet, Simplex, Relais.\n'
              '3. Unter „Zonen“ die Kanäle in Gruppen ordnen, unter „Kontakte“ Talkgroups hinzufügen.\n'
              '4. Aufs Gerät schreiben. Die Freifunk-Regeln werden dabei immer angewendet.',
              small: false),
        ]),
      ),
    ]);
  }
}

/// Betriebsart und Grundeinstellungen: sichern, laden, beim Lesen übernehmen, Vorgaben für neue Kanäle.
class _BaseCard extends StatelessWidget {
  const _BaseCard();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return CardGrid(children: [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const H2('Betriebsart'),
          const SizedBox(height: 6),
          const Dim('AFU: alle Amateurfunkbänder sind frei (mit Zulassung). Freifunk: gesendet wird nur auf PMR446 (FM und DMR, '
              'höchstens 500 mW) und Freenet (FM und DMR, höchstens 1 W), empfangen überall. Die Grenzen auf PMR446 und Freenet gelten '
              'immer. Am Gerät: Optionen > Radio Optionen > Betriebsart.'),
          const SizedBox(height: 12),
          Select8<bool>(
            label: 'Betriebsart im Codeplug',
            value: s.freifunk,
            items: const [(false, 'AFU – alle Bänder frei'), (true, 'Freifunk – nur PMR446 und Freenet')],
            onChanged: (v) {
              s.setFreifunk(v);
              s.toast('Betriebsart ${v ? 'Freifunk' : 'AFU'} – wird beim nächsten Schreiben übertragen');
            },
          ),
          const SizedBox(height: 14),
          const H2('Vorgaben für neue Kanäle'),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 12, children: [
            Select8<String>(
              width: 200,
              label: 'Leistung',
              value: s.setting('def_power', '0'),
              items: [('0', 'wie am Gerät eingestellt'), for (var i = 1; i < powerMw.length; i++) ('$i', powerLevels[i - 1])],
              onChanged: (v) => s.setSetting('def_power', v),
            ),
            Select8<String>(
              width: 130,
              label: 'Farbcode',
              value: '${s.defaultColorCode}',
              items: [for (var i = 0; i < 16; i++) ('$i', 'CC $i')],
              onChanged: (v) => s.setSetting('def_cc', v),
            ),
            Select8<String>(
              width: 130,
              label: 'Zeitschlitz',
              value: '${s.defaultTimeslot}',
              items: const [('1', 'TS 1'), ('2', 'TS 2')],
              onChanged: (v) => s.setSetting('def_ts', v),
            ),
          ]),
          const SizedBox(height: 6),
          const Dim('Auf PMR446 und Freenet wird die Leistung immer auf 500 mW bzw. 1 W begrenzt.'),
        ]),
      ),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const H2('Grundeinstellungen'),
          const SizedBox(height: 6),
          const Dim('Eigene Daten, die bei jedem Codeplug gleich bleiben. Mit „Sichern“ landen sie samt Vorgaben, Bandplan und eigenen '
              'Frequenzlisten in einer Datei, die sich auf einem anderen Rechner oder nach einer Neuinstallation wieder laden lässt. '
              'Der API-Schlüssel für repeatermap.de wird nicht mitgesichert.'),
          const SizedBox(height: 12),
          SyncField(
            label: 'Rufzeichen',
            maxLength: 8,
            upper: true,
            value: s.setting('base_callsign'),
            commitOnBlur: true,
            onChanged: (_) {},
            onSubmitted: (v) => s.setSetting('base_callsign', v.trim().toUpperCase()),
          ),
          const SizedBox(height: 10),
          SyncField(
            label: 'DMR-ID',
            number: true,
            value: s.setting('base_dmr_id'),
            commitOnBlur: true,
            onChanged: (_) {},
            onSubmitted: (v) => s.setSetting('base_dmr_id', v.trim()),
          ),
          const SizedBox(height: 10),
          Select8<String>(
            label: 'Betriebsart beim Übernehmen',
            value: s.setting('base_mode'),
            items: const [('', 'wie im Codeplug'), ('afu', 'AFU'), ('freifunk', 'Freifunk')],
            onChanged: (v) => s.setSetting('base_mode', v),
          ),
          const SizedBox(height: 4),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: s.setting('base_apply') == '1',
            onChanged: (v) => s.setSetting('base_apply', v == true ? '1' : '0'),
            title: const Text('Beim Lesen oder Öffnen eines Codeplugs automatisch übernehmen'),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PillButton('Jetzt übernehmen', icon: 'write', onPressed: () => s.toast(s.applyBase(force: true) ?? 'Codeplug entspricht schon den Grundeinstellungen')),
            PillButton('Sichern …', icon: 'save', onPressed: () => _save(s)),
            PillButton('Laden …', icon: 'open', onPressed: () => _load(s)),
          ]),
        ]),
      ),
    ]);
  }

  Future<void> _save(AppState s) async {
    final p = await saveBytes('openn8-grundeinstellungen.json', Uint8List.fromList(utf8.encode(s.exportProfileJson())));
    if (p != null) s.toast('Grundeinstellungen gesichert: $p');
  }

  Future<void> _load(AppState s) async {
    final f = await pickBytes(['json']);
    if (f == null) return;
    try {
      s.toast(s.importProfileJson(utf8.decode(f.$2, allowMalformed: true)));
    } catch (e) {
      s.toast('$e', bad: true);
    }
  }
}
