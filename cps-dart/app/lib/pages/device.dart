// Gerät: Schnittstelle, Lesen/Schreiben, Datei, Rufzeichen und Übersicht.
import 'package:material_ui/material_ui.dart';

import '../common.dart';
import '../main.dart';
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
          child: Text('Freifunk-Modus ist an. Gesendet wird nur auf PMR446 (16 Kanäle, FM und DMR) und Freenet (6 Kanäle, nur FM) mit '
              'höchstens 500 mW. Alle anderen Kanäle werden beim Schreiben auf „nur Empfang“ gesetzt – auch die N8-Firmware sperrt dann '
              'das Senden außerhalb dieser Kanäle, selbst im VFO. Empfangen geht überall.'),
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
