// OpenN8-CPS – Codeplug, Firmware und DMR-IDs für GD-77, DM-1801, RD-5R, DM-1701, RT3S.
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'pages/about.dart';
import 'pages/channels.dart';
import 'pages/contacts.dart';
import 'pages/device.dart';
import 'pages/firmware.dart';
import 'pages/groups.dart';
import 'pages/home.dart';
import 'pages/lists.dart';
import 'pages/zones.dart';
import 'state.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  runApp(AppScope(state: state, child: const N8App()));
  state.init();
}

class N8App extends StatelessWidget {
  const N8App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'OpenN8-CPS',
        debugShowCheckedModeBanner: false,
        theme: N8.theme(),
        home: const Shell(),
      );
}

class _Tab {
  final String id, label, icon;
  final bool expert;
  final Widget Function() page;
  const _Tab(this.id, this.label, this.icon, this.page, {this.expert = false});
}

final _tabs = <_Tab>[
  _Tab('home', 'Start', 'home', () => const HomePage()),
  _Tab('device', 'Gerät', 'radio', () => const DevicePage(), expert: true),
  _Tab('channels', 'Kanäle', 'channels', () => const ChannelsPage()),
  _Tab('zones', 'Zonen', 'zones', () => const ZonesPage(), expert: true),
  _Tab('contacts', 'Kontakte', 'contacts', () => const ContactsPage(), expert: true),
  _Tab('groups', 'RX-Gruppen', 'groups', () => const GroupsPage(), expert: true),
  _Tab('lists', 'Listen & IDs', 'lists', () => const ListsPage(), expert: true),
  _Tab('firmware', 'Firmware', 'firmware', () => const FirmwarePage()),
  _Tab('about', 'Info', 'info', () => const AboutPage()),
];

/// Wechselt den Reiter von überall (z. B. „Relais in meiner Nähe“ auf der Startseite).
final tabRequest = ValueNotifier<String?>(null);

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  // N8_TAB=<reiter> öffnet beim Start einen bestimmten Reiter (für Handbuch-Bilder).
  String tab = Platform.environment['N8_TAB'] ?? 'home';
  StreamSubscription<AppMessage>? sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sub ??= AppScope.read(context).messages.stream.listen((m) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: Duration(seconds: m.bad ? 9 : 4),
          backgroundColor: m.bad ? const Color(0xF0471A22) : const Color(0xF0163A2A),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: (m.bad ? N8.red : N8.green).withValues(alpha: 0.55))),
          content: Text(m.text, style: const TextStyle(color: N8.text)),
        ));
    });
    tabRequest.addListener(_onTabRequest);
  }

  void _onTabRequest() {
    final t = tabRequest.value;
    if (t != null) {
      setState(() => tab = t);
      tabRequest.value = null;
    }
  }

  @override
  void dispose() {
    sub?.cancel();
    tabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final tabs = _tabs.where((t) => s.expert || !t.expert).toList();
    if (s.ready && !tabs.any((t) => t.id == tab)) tab = 'home';
    final narrow = MediaQuery.sizeOf(context).width < 760;
    return N8Background(
      child: Scaffold(
        body: SafeArea(
          child: !s.ready
              ? Center(child: s.startError != null ? Dim('Start fehlgeschlagen: ${s.startError}', small: false) : const CircularProgressIndicator())
              : Stack(children: [
                  Column(children: [
                    Padding(padding: EdgeInsets.fromLTRB(narrow ? 10 : 16, 12, narrow ? 10 : 16, 0), child: Header(narrow: narrow)),
                    const SizedBox(height: 12),
                    _TabBar(tabs: tabs, current: tab, onTap: (t) => setState(() => tab = t)),
                    const SizedBox(height: 12),
                    Expanded(
                      child: KeyedSubtree(key: ValueKey(tab), child: tabs.firstWhere((t) => t.id == tab).page()),
                    ),
                  ]),
                  if (s.busy) const _ProgressPanel(),
                ]),
        ),
      ),
    );
  }
}

class Header extends StatelessWidget {
  final bool narrow;
  const Header({super.key, required this.narrow});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final brand = Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x595AC8FA), blurRadius: 14, offset: Offset(0, 4))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset('assets/brand/logo-256.png', width: narrow ? 44 : 56, height: narrow ? 44 : 56),
        ),
      ),
      const SizedBox(width: 14),
      Flexible(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          GradientText('OpenN8-CPS',
              style: TextStyle(fontSize: narrow ? 20 : 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
              gradient: const LinearGradient(colors: [Colors.white, Color(0xFF9BD8FF)])),
          if (!narrow)
            const Dim('Die N8schicht · Codeplug & Firmware für GD-77, DM-1801, RD-5R, DM-1701, RT3S'),
        ]),
      ),
    ]);
    final cps = s.scan.cpsPorts;
    final boot = [s.scan.bootloader, s.scan.dfu].whereType<String>().join(' · ');
    final chips = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Chip8('Betriebsart: ${s.freifunk ? 'Freifunk' : 'AFU'}',
          icon: 'freifunk',
          color: s.freifunk ? N8.green : null,
          tooltip: 'AFU: alle Amateurfunkbänder frei. Freifunk: nur auf PMR446 (500 mW) und Freenet (1 W) senden. '
              'Empfangen geht überall. Antippen zum Umschalten, am Gerät unter Optionen > Radio Optionen > Betriebsart.',
          onTap: s.busy ? null : () => _toggleFreifunk(context, s)),
      Chip8(cps.isEmpty ? 'CPS: kein Gerät' : 'CPS: ${cps.join(', ')}', icon: 'usb', color: cps.isEmpty ? null : N8.green),
      if (boot.isNotEmpty) Chip8('Bootloader: $boot', icon: 'flash', color: N8.amber),
      PillButton('Geräte suchen', icon: 'refresh', small: true, onPressed: s.busy ? null : () => s.run(() async {
            await s.rescan();
            return null;
          })),
      Chip8('Experte: ${s.expert ? 'an' : 'aus'}',
          icon: 'expert',
          color: s.expert ? N8.violet : null,
          tooltip: 'Alle Funktionen zeigen: Zonen, RX-Gruppen, Sammelbearbeitung, Austausch, eigene Relaislisten',
          onTap: () => s.setExpert(!s.expert)),
    ]);
    return Glass(
      blur: true,
      radius: 22,
      tint: const Color(0x8C141A2D),
      padding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 16, vertical: 10),
      child: narrow
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [brand, const SizedBox(height: 10), chips])
          : Row(children: [Flexible(child: brand), const SizedBox(width: 16), Flexible(child: Align(alignment: Alignment.centerRight, child: chips))]),
    );
  }

  Future<void> _toggleFreifunk(BuildContext context, AppState s) async {
    final on = !s.freifunk;
    if (on &&
        !await confirm(
            context,
            'Auf Freifunk umschalten?',
            'Gesendet wird dann nur noch auf PMR446 (16 Kanäle, FM und DMR, höchstens 500 mW) und Freenet (6 Kanäle, FM und DMR, höchstens 1 W). Die OpenN8-Firmware sperrt das Senden außerhalb dieser Kanäle, '
                'auch im VFO. Am Gerät lässt sich unter Optionen > Radio Optionen > Betriebsart jederzeit wieder auf AFU stellen.',
            warn: true)) {
      return;
    }
    s.setFreifunk(on);
    s.toast(on ? 'Betriebsart Freifunk – wird beim nächsten Schreiben übertragen' : 'Betriebsart AFU – wird beim nächsten Schreiben übertragen');
  }
}

class _TabBar extends StatelessWidget {
  final List<_Tab> tabs;
  final String current;
  final ValueChanged<String> onTap;
  const _TabBar({required this.tabs, required this.current, required this.onTap});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Glass(
          radius: 999,
          padding: const EdgeInsets.all(4),
          child: Row(children: [
            for (final t in tabs)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Material(
                  color: t.id == current ? const Color(0x2E5AC8FA) : Colors.transparent,
                  shape: StadiumBorder(side: BorderSide(color: t.id == current ? const Color(0x595AC8FA) : Colors.transparent)),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => onTap(t.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(children: [
                        N8Icon(t.icon, size: 17, color: t.id == current ? N8.accent : N8.dim),
                        const SizedBox(width: 7),
                        Text(t.label,
                            style: TextStyle(fontWeight: FontWeight.w600, color: t.id == current ? N8.text : N8.dim)),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final p = s.progress;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 20,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Glass(
              blur: true,
              tint: const Color(0xCC141A2D),
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 8,
                    child: p == null
                        ? const LinearProgressIndicator(backgroundColor: Color(0x14FFFFFF), color: N8.accent)
                        : Stack(children: [
                            const Positioned.fill(child: ColoredBox(color: Color(0x14FFFFFF))),
                            FractionallySizedBox(
                              widthFactor: p,
                              child: const DecoratedBox(
                                  decoration: BoxDecoration(gradient: LinearGradient(colors: [N8.accent, N8.blue]))),
                            ),
                          ]),
                  ),
                ),
                const SizedBox(height: 8),
                Text(p == null ? (s.progressText.isEmpty ? 'Bitte warten …' : s.progressText) : '${s.progressText} · ${(p * 100).round()} %',
                    style: const TextStyle(fontSize: 13)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Seite mit Rand und Scrollen.
class PageBody extends StatelessWidget {
  final List<Widget> children;
  const PageBody({super.key, required this.children});
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 760;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(narrow ? 10 : 16, 0, narrow ? 10 : 16, 90),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

/// Karten nebeneinander, auf schmalen Bildschirmen untereinander.
class CardGrid extends StatelessWidget {
  final List<Widget> children;
  final double minWidth;
  const CardGrid({super.key, required this.children, this.minWidth = 300});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = (c.maxWidth / minWidth).floor().clamp(1, children.length);
        final w = (c.maxWidth - (cols - 1) * 14) / cols;
        return Wrap(spacing: 14, runSpacing: 14, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
      });
}
