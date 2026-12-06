// Firmware: N8-Firmware flashen – GD-77-Familie über den HID-Bootloader, STM32-Geräte über USB-DFU.
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' hide Radio;
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../io/devices.dart';
import '../main.dart';
import '../state.dart';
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
  // Codec-Spender für RT3S/DM-1701 (Original-Firmware .bin, z. B. TYT MD-9600 v26.45 für die DM-1701)
  (String, Uint8List)? stmDonor;

  // Neueste Firmware aus GitHub
  FlashTarget target = FlashTarget.gd77;
  Release? release;
  String? releaseError;
  bool loadingRelease = false;
  FirmwareLine? line;

  @override
  void initState() {
    super.initState();
    _loadRelease();
  }

  Future<void> _loadRelease() async {
    setState(() {
      loadingRelease = true;
      releaseError = null;
    });
    try {
      final r = await latestRelease();
      if (!mounted) return;
      setState(() {
        release = r;
        _pickLine();
      });
    } catch (e) {
      if (mounted) setState(() => releaseError = '$e');
    } finally {
      if (mounted) setState(() => loadingRelease = false);
    }
  }

  void _pickLine() {
    final lines = release?.linesFor(target) ?? const <FirmwareLine>[];
    if (line == null || !lines.contains(line)) line = lines.isEmpty ? null : lines.first;
  }

  /// Lokal gemerkte offizielle Firmware (nur auf diesem Rechner, nie hochgeladen).
  Directory _donorDir(AppState s) => Directory('${s.dataDir}${Platform.pathSeparator}codec-spender');

  Future<void> _rememberDonor(AppState s, String name, Uint8List bytes) async {
    try {
      final layout = decryptOfficialFirmware(bytes).layout;
      final d = _donorDir(s);
      await d.create(recursive: true);
      await File('${d.path}${Platform.pathSeparator}${layout.name}.sgl').writeAsBytes(bytes, flush: true);
    } catch (_) {}
  }

  Future<OfficialFirmware?> _storedDonor(AppState s, Layout layout) async {
    final f = File('${_donorDir(s).path}${Platform.pathSeparator}${layout.name}.sgl');
    if (!await f.exists()) return null;
    try {
      final o = decryptOfficialFirmware(await f.readAsBytes());
      return o.layout == layout ? o : null;
    } catch (_) {
      return null;
    }
  }

  /// Codec lokal einsetzen, falls das Image ihn braucht.
  Future<Uint8List> _withCodec(AppState s, Uint8List img) async {
    if (!needsCodec(img)) return img;
    final layout = Layout.ofImage(img) ?? Layout.classic;
    OfficialFirmware? donor;
    final o = official;
    if (o != null) {
      donor = decryptOfficialFirmware(o.$2);
      if (donor.layout != layout) donor = null;
    }
    donor ??= await _storedDonor(s, layout);
    if (donor == null) {
      throw N8Exception(layout == Layout.next
          ? 'Für OpenN8 bitte einmal die offizielle GD-77-Firmware 4.3.6 (.sgl) unten bei „3 · Codec-Spender“ wählen. '
              'Der CPS merkt sie sich lokal und setzt daraus den Codec ein.'
          : 'Dieses Image braucht die offizielle GD-77-Firmware 3.1.1 (.sgl) als Codec-Spender. Der CPS merkt sie sich lokal.');
    }
    return patchCodec(img, donor);
  }

  File _md9600DonorFile(AppState s) => File('${_donorDir(s).path}${Platform.pathSeparator}MD9600-v26.45.bin');

  File _rfDonorFile(AppState s, String board) => File('${_donorDir(s).path}${Platform.pathSeparator}rf-$board.bin');

  /// Passt die Datei als Codec-Spender für dieses STM32-Gerät? Beschreibung oder null.
  String? _stmDonorName(Uint8List b, StmRadio r) {
    final n = rfDonorName(b, rfBoardFor(r.id));
    if (n != null) return n;
    return r == StmRadio.dm1701 && isMd9600Donor(b) ? md9600DonorLabel : null;
  }

  Future<void> _rememberStmDonor(AppState s, StmRadio r, Uint8List bytes) async {
    try {
      await _donorDir(s).create(recursive: true);
      if (rfDonorName(bytes, rfBoardFor(r.id)) != null) {
        await _rfDonorFile(s, rfBoardFor(r.id)).writeAsBytes(bytes, flush: true);
      }
      if (isMd9600Donor(bytes)) await _md9600DonorFile(s).writeAsBytes(bytes, flush: true);
    } catch (_) {}
  }

  /// STM32: Codec lokal aus der Original-Firmware einsetzen, falls das Image ihn braucht.
  /// N8-GD-88-Images (seit v0.10.0) über die Codec-Karten von RadioFoundry, ältere OpenGD77-Images wie bisher.
  Future<Uint8List> _withStmCodec(AppState s, Uint8List img, StmRadio r) async {
    if (isRfImage(img)) {
      final board = rfBoardFor(r.id);
      if (rfAppBase + img.length > 0x080C0000) return img; // enthält den Codec schon
      final cands = <Uint8List>[];
      final d = stmDonor;
      if (d != null) cands.add(d.$2);
      for (final f in [_rfDonorFile(s, board), if (r == StmRadio.dm1701) _md9600DonorFile(s)]) {
        if (await f.exists()) cands.add(await f.readAsBytes());
      }
      for (final c in cands) {
        if (rfDonorName(c, board) != null) return rfMerge(img, c, board);
      }
      throw N8Exception(r == StmRadio.dm1701
          ? 'OpenN8 braucht für DMR einmal eine Original-Firmware als Codec-Spender: die $md9600DonorLabel (.bin) oder '
              'die Baofeng/Radioddity DM-1701-Firmware (z. B. V02.06). Bitte unten bei „3 · Codec-Spender“ wählen. '
              'Der CPS merkt sie sich lokal, sie wird nie hochgeladen.'
          : 'OpenN8 braucht für DMR einmal die Original-Firmware des RT3S/MD-UV380 (.bin, z. B. RT3S(CSV)-V19.06 oder '
              'MD-UV380(CSV)-V19.26) als Codec-Spender. Bitte unten bei „3 · Codec-Spender“ wählen. '
              'Der CPS merkt sie sich lokal, sie wird nie hochgeladen.');
    }
    if (!isOpenN8(img) || !openN8NeedsCodec(img)) return img;
    Uint8List? donor;
    final d = stmDonor;
    if (d != null && isMd9600Donor(d.$2)) donor = d.$2;
    if (donor == null) {
      final f = _md9600DonorFile(s);
      if (await f.exists()) {
        final b = await f.readAsBytes();
        if (isMd9600Donor(b)) donor = b;
      }
    }
    if (donor == null) {
      throw const N8Exception('Dieses ältere OpenN8-Image braucht die offizielle $md9600DonorLabel (.bin) als Codec-Spender.');
    }
    return patchOpenN8Codec(img, donor);
  }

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
    final rel = release;
    final lines = rel?.linesFor(target) ?? const <FirmwareLine>[];
    final asset = rel != null && line != null ? rel.find(target, line!) : null;
    return PageBody(children: [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const N8Icon('download', size: 22, color: N8.accent),
            const SizedBox(width: 10),
            const Expanded(child: H2('Neueste Firmware direkt aus GitHub')),
            if (rel != null) Chip8(rel.tag, color: N8.green, icon: 'check'),
            const SizedBox(width: 8),
            PillButton('Neu laden', icon: 'refresh', small: true, onPressed: loadingRelease ? null : _loadRelease),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Select8<FlashTarget>(
              width: 300,
              label: 'Funkgerät',
              value: target,
              items: [for (final t in FlashTarget.values) (t, t.label)],
              onChanged: (v) => setState(() {
                target = v;
                _pickLine();
              }),
            ),
            if (lines.isNotEmpty)
              Select8<FirmwareLine>(
                width: 230,
                label: 'Firmware',
                value: line ?? lines.first,
                items: [for (final l in lines) (l, l.label)],
                onChanged: (v) => setState(() => line = v),
              ),
            PillButton('Herunterladen und flashen', icon: 'flash', primary: true,
                onPressed: asset == null || s.busy ? null : () => _flashFromGithub(context, asset)),
          ]),
          const SizedBox(height: 10),
          if (loadingRelease)
            const Dim('Frage GitHub nach dem neuesten Release …')
          else if (releaseError != null)
            Dim('GitHub nicht erreichbar: $releaseError. Die Firmware kann unten auch als Datei gewählt werden.')
          else if (rel != null && lines.isEmpty)
            Dim('Im Release ${rel.tag} gibt es noch keine Firmware für ${target.label}.')
          else if (line != null)
            Dim('${line!.note}. Datei: ${asset?.name ?? '–'}'
                '${asset != null && asset.size > 0 ? ' (${(asset.size / 1024).round()} KiB)' : ''}. '
                '${target.stm != null ? _stmHint : _mk22Hint}'),
        ]),
      ),
      const SizedBox(height: 16),
      const H2('Eigene Datei flashen'),
      const SizedBox(height: 10),
      Banner8(
        child: Text(stm
            ? 'OpenN8 für RT3S und DM-1701 (N8-GD-88-Basis) enthält keinen AMBE-Codec. Der CPS setzt ihn beim Flashen lokal aus '
                'einer Original-Firmware ein, die du selbst herunterlädst: DM-1701 aus der $md9600DonorLabel oder der '
                'DM-1701-Firmware, RT3S aus der RT3S-/MD-UV380-Firmware. Sie wird nie hochgeladen.'
            : 'OpenN8 enthält keinen AMBE-Codec. Er wird beim Flashen lokal aus der offiziellen GD-77-Firmware 4.3.6 (.sgl) '
                'eingesetzt, die du selbst bei Radioddity herunterlädst. Der CPS merkt sie sich, sie wird nie hochgeladen.'),
      ),
      CardGrid(children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('1 · Gerät'),
            const SizedBox(height: 10),
            Select8<String>(
              value: radio,
              items: [
                for (final r in Radio.values) (r.id, '${r.label} (MK22, USB-HID)'),
                for (final r in [StmRadio.mdUv380, StmRadio.dm1701]) ('stm:${r.id}', '${r.label} (STM32, USB-DFU)'),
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
                });
              }),
            ]),
          ]),
        ),
        if (stm)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const H2('3 · Codec-Spender'),
              const SizedBox(height: 10),
              fileBox(stmDonor?.$1 ?? 'Keine Datei gewählt – ein früher gewählter Spender wird lokal wiederverwendet'),
              const SizedBox(height: 10),
              Row(children: [
                PillButton('Original-Firmware .bin wählen …', icon: 'open', onPressed: () async {
                  final f = await pickBytes(['bin']);
                  if (f == null) return;
                  final r = StmRadio.parse(radio.substring(4));
                  final name = _stmDonorName(f.$2, r);
                  if (name == null) {
                    s.toast('Diese Datei ist keine bekannte Original-Firmware für ${r.label} – die Prüfsumme passt nicht',
                        bad: true);
                    return;
                  }
                  setState(() => stmDonor = f);
                  await _rememberStmDonor(s, r, f.$2);
                  s.toast('Codec-Spender erkannt: $name');
                }),
              ]),
            ]),
          ),
        if (!stm)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const H2('3 · Codec-Spender'),
              const SizedBox(height: 10),
              fileBox(official?.$1 ?? 'Keine Datei gewählt – ein früher gewählter Spender wird lokal wiederverwendet'),
              const SizedBox(height: 10),
              Row(children: [
                PillButton('GD-77 4.3.6 .sgl wählen …', icon: 'open', onPressed: () async {
                  final f = await pickBytes(['sgl']);
                  if (f == null) return;
                  setState(() => official = f);
                  await _rememberDonor(s, f.$1, f.$2);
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
        await runDeviceJob(flashStmJob(prepareStm(await _withStmCodec(s, image, r), r)), s.onProgress);
        return '${r.label} erfolgreich geflasht – Gerät aus- und wieder einschalten';
      }
      final r = Radio.parse(radio);
      final img = await _withCodec(s, image);
      await runDeviceJob(flashMk22Job(r, img), s.onProgress);
      return '${r.label} erfolgreich geflasht';
    });
  }

  Future<void> _flashFromGithub(BuildContext context, ReleaseAsset asset) async {
    final s = AppScope.read(context);
    final t = target;
    if (!await confirm(context, 'Firmware aus GitHub flashen',
        '${asset.name} (${release?.tag}) auf ${t.label} flashen?\nDas Gerät muss im Bootloader-Modus sein. Nicht trennen!',
        warn: true)) {
      return;
    }
    await s.run(() async {
      s.onProgress(0, 'Lade ${asset.name} …');
      final bytes = await downloadAsset(asset, progress: (f) => s.onProgress(f, 'Lade ${asset.name} …'));
      final stmRadio = t.stm;
      if (stmRadio != null) {
        await runDeviceJob(flashStmJob(prepareStm(await _withStmCodec(s, bytes, stmRadio), stmRadio)), s.onProgress);
        return '${t.label}: ${asset.name} geflasht – Gerät aus- und wieder einschalten';
      }
      final img = await _withCodec(s, bytes);
      await runDeviceJob(flashMk22Job(t.mk22!, img), s.onProgress);
      return '${t.label}: ${asset.name} geflasht';
    });
  }
}
