// Firmware: N8-Firmware flashen – GD-77-Familie über den HID-Bootloader, STM32-Geräte über USB-DFU.
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' hide Radio;
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../io/devices.dart';
import '../main.dart';
import '../theme.dart';

class FirmwarePage extends StatefulWidget {
  const FirmwarePage({super.key});
  @override
  State<FirmwarePage> createState() => _FirmwarePageState();
}

class _FirmwarePageState extends State<FirmwarePage> {
  String radio = Radio.values.first.id;
  (String, Uint8List)? fw;
  (String, Uint8List)? official;
  bool officialNotNeeded = false;

  bool get stm => radio.startsWith('stm:');

  static const _stmHint = 'STM32-Bootloader: Gerät aus, PTT und die Taste darüber halten und einschalten (LED blinkt). '
      'Unter Windows einmalig den WinUSB-Treiber für „STM32 BOOTLOADER“ (0483:df11) mit Zadig installieren. '
      'Der Bootloader selbst wird nie überschrieben.';
  static const _mk22Hint = 'Bootloader-Modus: Gerät aus, Tastenkombination laut Handbuch halten (GD-77: die beiden Tasten unter '
      'der PTT) und einschalten.';

  String? _guess(String n) {
    final r = [
      (RegExp('GD77s', caseSensitive: false), 'GD77S'),
      (RegExp('GD77', caseSensitive: false), 'GD77'),
      (RegExp('DM1801', caseSensitive: false), 'DM1801'),
      (RegExp('RD5R', caseSensitive: false), 'RD5R'),
      (RegExp('DM-?1701', caseSensitive: false), 'stm:DM1701'),
      (RegExp('RT-?3S|MD-?UV3[89]0', caseSensitive: false), 'stm:MDUV380'),
      (RegExp('MD-?9600', caseSensitive: false), 'stm:MD9600'),
      (RegExp('MD-?3[89]0', caseSensitive: false), 'stm:MD380'),
    ];
    for (final (re, id) in r) {
      if (re.hasMatch(n)) return id;
    }
    return null;
  }

  String _label(String id) => id.startsWith('stm:') ? StmRadio.parse(id.substring(4)).label : Radio.parse(id).label;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    Widget fileBox(String text) => Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(12)),
          child: Text(text, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: N8.mono, fontSize: 12.5, color: N8.dim)),
        );
    return PageBody(children: [
      Banner8(
        child: Text(stm
            ? 'STM32-Geräte (DM-1701, MD-UV380/390, RT3S, MD-9600, MD-380/390) bekommen N8-DMR-RTX oder eine selbst gewählte '
                'OpenRTX-Firmware. Eine offizielle Firmware ist dafür nicht nötig.'
            : 'Die N8-Firmware enthält keinen AMBE-Codec. Er wird beim Flashen lokal aus der offiziellen GD-77-Firmware eingesetzt, '
                'die du selbst beim Hersteller herunterlädst: 3.1.1 für N8-OpenGD77, 4.3.6 für N8-OpenGD77-NEXT. '
                'N8-DMR-RTX bringt den freien N8-Vocoder mit und braucht keinen Codec.'),
      ),
      CardGrid(children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('1 · Gerät'),
            const SizedBox(height: 10),
            Select8<String>(
              value: radio,
              items: [
                for (final r in Radio.values) (r.id, '${r.label} (OpenGD77, USB-HID)'),
                for (final r in StmRadio.values) ('stm:${r.id}', '${r.label} (STM32, USB-DFU)'),
              ],
              onChanged: (v) => setState(() => radio = v),
            ),
            const SizedBox(height: 10),
            Dim(stm ? _stmHint : _mk22Hint),
          ]),
        ),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('2 · N8-Firmware'),
            const SizedBox(height: 10),
            fileBox(fw?.$1 ?? 'Keine Datei gewählt'),
            const SizedBox(height: 10),
            Row(children: [
              PillButton('Image wählen …', icon: 'open', onPressed: () async {
                final f = await pickBytes(['bin']);
                if (f == null) return;
                setState(() {
                  fw = f;
                  radio = _guess(f.$1) ?? radio;
                  officialNotNeeded = f.$1.toUpperCase().contains('N8-DMR-RTX') || isN8DmrRtx(f.$2);
                  if (officialNotNeeded) official = null;
                });
              }),
            ]),
          ]),
        ),
        if (!stm)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const H2('3 · Offizielle Firmware'),
              const SizedBox(height: 10),
              fileBox(officialNotNeeded ? 'nicht nötig – N8-DMR-RTX braucht keinen Codec' : (official?.$1 ?? 'Keine Datei gewählt')),
              const SizedBox(height: 10),
              Row(children: [
                PillButton('GD-77 .sgl wählen (3.1.1 / 4.3.6) …', icon: 'open', onPressed: officialNotNeeded
                    ? null
                    : () async {
                        final f = await pickBytes(['sgl']);
                        if (f != null) setState(() => official = f);
                      }),
              ]),
            ]),
          ),
      ]),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerRight,
        child: PillButton('Firmware flashen', icon: 'flash', primary: true, onPressed: fw == null || s.busy ? null : () => _flash(context)),
      ),
    ]);
  }

  Future<void> _flash(BuildContext context) async {
    final s = AppScope.read(context);
    if (!await confirm(context, 'Firmware flashen', 'Firmware auf ${_label(radio)} flashen?\nDas Gerät muss im Bootloader-Modus sein. Nicht trennen!',
        warn: true)) {
      return;
    }
    final image = fw!.$2;
    await s.run(() async {
      if (stm) {
        final r = StmRadio.parse(radio.substring(4));
        await runDeviceJob(flashStmJob(prepareStm(image, r)), s.onProgress);
        return '${r.label} erfolgreich geflasht – Gerät aus- und wieder einschalten';
      }
      final r = Radio.parse(radio);
      var img = image;
      if (needsCodec(img)) {
        final o = official;
        if (o == null) {
          throw const N8Exception('Bitte die offizielle GD-77-Firmware (.sgl) auswählen – 3.1.1, für NEXT-Images 4.3.6. '
              'Daraus wird der Codec lokal eingesetzt.');
        }
        img = patchCodec(img, decryptOfficialFirmware(o.$2));
      }
      await runDeviceJob(flashMk22Job(r, img), s.onProgress);
      return '${r.label} erfolgreich geflasht';
    });
  }
}
