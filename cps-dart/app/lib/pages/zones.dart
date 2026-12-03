// Zonen: Kanäle in Gruppen ordnen (höchstens 68 Zonen mit je 80 Kanälen).
import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../main.dart';
import '../state.dart';
import '../theme.dart';

class ZonesPage extends StatefulWidget {
  const ZonesPage({super.key});
  @override
  State<ZonesPage> createState() => _ZonesPageState();
}

class _ZonesPageState extends State<ZonesPage> {
  int cur = 0;
  String q = '';

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final zones = s.cp.zones;
    cur = cur.clamp(0, zones.isEmpty ? 0 : zones.length - 1);
    final z = zones.isEmpty ? null : zones[cur];
    String chName(int n) {
      final c = s.cp.channels.where((x) => x.number == n).firstOrNull;
      return c == null ? '$n · (fehlt)' : '$n · ${c.name}';
    }

    return PageBody(children: [
      CardGrid(minWidth: 420, children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const H2('Zonen'),
              const Spacer(),
              PillButton('Neue Zone', icon: 'add', small: true, onPressed: () {
                if (zones.length >= 68) {
                  s.toast('Höchstens 68 Zonen', bad: true);
                  return;
                }
                zones.add(Zone(name: 'Zone ${zones.length + 1}'));
                cur = zones.length - 1;
                s.changed(now: true);
              }),
            ]),
            const SizedBox(height: 10),
            ListBox(empty: 'Noch keine Zonen', children: [
              for (var i = 0; i < zones.length; i++)
                ListRow(zones[i].name, trailing: '${zones[i].channels.length}', selected: i == cur, onTap: () => setState(() => cur = i)),
            ]),
            const SizedBox(height: 8),
            const Dim('Höchstens 68 Zonen mit je 80 Kanälen.'),
          ]),
        ),
        if (z != null)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: SyncField(
                    key: ValueKey('zone$cur'),
                    value: z.name,
                    label: 'Name der Zone',
                    maxLength: 16,
                    onChanged: (v) {
                      z.name = cut(v, 16);
                      s.changed();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                PillButton('Zone löschen', icon: 'delete', danger: true, small: true, onPressed: () {
                  zones.removeAt(cur);
                  s.changed(now: true);
                }),
              ]),
              const SizedBox(height: 12),
              CardGrid(minWidth: 220, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('In der Zone', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ListBox(empty: 'Kanäle rechts anklicken', children: [
                    for (var i = 0; i < z.channels.length; i++)
                      ListRow(chName(z.channels[i]), actions: [
                        iconBtn('up', i == 0 ? null : () => _swap(s, z.channels, i, i - 1)),
                        iconBtn('down', i == z.channels.length - 1 ? null : () => _swap(s, z.channels, i, i + 1)),
                        iconBtn('close', () {
                          z.channels.removeAt(i);
                          s.changed(now: true);
                        }),
                      ]),
                  ]),
                ]),
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Kanäle', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextField(decoration: const InputDecoration(hintText: 'Suchen …'), onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
                  const SizedBox(height: 6),
                  ListBox(height: 314, children: [
                    for (final c in s.cp.channels.where((c) => !z.channels.contains(c.number) && (q.isEmpty || c.name.toLowerCase().contains(q))))
                      ListRow('${c.number} · ${c.name}', trailing: mhzText(c.rxHz), onTap: () {
                        if (z.channels.length >= 80) {
                          s.toast('Höchstens 80 Kanäle je Zone', bad: true);
                          return;
                        }
                        z.channels.add(c.number);
                        s.changed(now: true);
                      }),
                  ]),
                ]),
              ]),
            ]),
          ),
      ]),
    ]);
  }

  void _swap(AppState s, List<int> l, int a, int b) {
    final t = l[a];
    l[a] = l[b];
    l[b] = t;
    s.changed(now: true);
  }
}
