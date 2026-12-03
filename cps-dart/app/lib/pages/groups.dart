// RX-Gruppen: welche Talkgroups ein DMR-Kanal hört (bis zu 76 Gruppen mit je 32 Kontakten).
import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../main.dart';
import '../state.dart';
import '../theme.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});
  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  int cur = 0;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final gs = s.cp.rxGroups;
    cur = cur.clamp(0, gs.isEmpty ? 0 : gs.length - 1);
    final g = gs.isEmpty ? null : gs[cur];
    String ctName(int n) {
      final c = s.cp.contacts.where((x) => x.number == n).firstOrNull;
      return c == null ? '$n (fehlt)' : '${c.name} (${c.id})';
    }

    return PageBody(children: [
      CardGrid(minWidth: 420, children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const H2('RX-Gruppen'),
              const Spacer(),
              PillButton('Neue Gruppe', icon: 'add', small: true, onPressed: () {
                final used = gs.map((g) => g.number).toSet();
                var n = 1;
                while (used.contains(n)) {
                  n++;
                }
                if (n > 76) {
                  s.toast('Höchstens 76 RX-Gruppen', bad: true);
                  return;
                }
                gs.add(RxGroup(number: n, name: 'Gruppe $n'));
                gs.sort((a, b) => a.number.compareTo(b.number));
                cur = gs.indexWhere((x) => x.number == n);
                s.changed(now: true);
              }),
            ]),
            const SizedBox(height: 10),
            ListBox(empty: 'Noch keine RX-Gruppen', children: [
              for (var i = 0; i < gs.length; i++)
                ListRow(gs[i].name, trailing: '${gs[i].contacts.length}', selected: i == cur, onTap: () => setState(() => cur = i)),
            ]),
            const SizedBox(height: 8),
            const Dim('Bis zu 76 Gruppen mit je 32 Kontakten. Ein DMR-Kanal hört alle Talkgroups seiner RX-Gruppe.'),
          ]),
        ),
        if (g != null)
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: SyncField(
                    key: ValueKey('grp$cur'),
                    value: g.name,
                    label: 'Name der Gruppe',
                    maxLength: 16,
                    onChanged: (v) {
                      g.name = cut(v, 16);
                      s.changed();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                PillButton('Gruppe löschen', icon: 'delete', danger: true, small: true, onPressed: () {
                  gs.removeAt(cur);
                  for (final c in s.cp.channels) {
                    if (c.rxGroup == g.number) c.rxGroup = 0;
                  }
                  s.changed(now: true);
                }),
              ]),
              const SizedBox(height: 12),
              CardGrid(minWidth: 220, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('In der Gruppe', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ListBox(empty: 'Kontakte rechts anklicken', children: [
                    for (var i = 0; i < g.contacts.length; i++)
                      ListRow(ctName(g.contacts[i]), actions: [
                        iconBtn('up', i == 0 ? null : () => _swap(s, g.contacts, i, i - 1)),
                        iconBtn('down', i == g.contacts.length - 1 ? null : () => _swap(s, g.contacts, i, i + 1)),
                        iconBtn('close', () {
                          g.contacts.removeAt(i);
                          s.changed(now: true);
                        }),
                      ]),
                  ]),
                ]),
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Kontakte', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ListBox(children: [
                    for (final c in s.cp.contacts.where((c) => c.callType != CallType.private && !g.contacts.contains(c.number)))
                      ListRow(c.name, trailing: '${c.id}', onTap: () {
                        if (g.contacts.length >= 32) {
                          s.toast('Höchstens 32 Kontakte je Gruppe', bad: true);
                          return;
                        }
                        g.contacts.add(c.number);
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
