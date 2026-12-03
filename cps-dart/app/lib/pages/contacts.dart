// Kontakte: Talkgroups und private Rufe, mit Suche in Talkgroups und DMR-IDs.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../main.dart';
import '../state.dart';
import '../theme.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});
  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  List<Talkgroup> tgs = [];
  List<DmrId> ids = [];
  String idq = '';
  Timer? t;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (tgs.isEmpty) tgs = AppScope.read(context).store.talkgroups('', 200);
  }

  static const _call = {CallType.group: 'Gruppe', CallType.private: 'Privat', CallType.all: 'Alle'};

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return PageBody(children: [
      CardGrid(minWidth: 460, children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const H2('Kontakte'),
              const Spacer(),
              PillButton('Neuer Kontakt', icon: 'add', small: true, onPressed: () => s.toast(s.addContact('Neu', 9, CallType.group))),
            ]),
            const SizedBox(height: 10),
            ListBox(height: 520, empty: 'Noch keine Kontakte', children: [
              for (final c in s.cp.contacts)
                Padding(
                  key: ValueKey('ct${c.number}'),
                  padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                  child: Row(children: [
                    SizedBox(width: 38, child: Text('${c.number}', style: const TextStyle(color: N8.dim, fontSize: 12.5))),
                    Expanded(
                      flex: 4,
                      child: SyncField(value: c.name, maxLength: 16, onChanged: (v) {
                        c.name = cut(v, 16);
                        s.changed();
                      }),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: SyncField(value: '${c.id}', number: true, onChanged: (v) {
                        c.id = (int.tryParse(v) ?? 0).clamp(0, 16777215);
                        s.changed();
                      }),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: Select8<CallType>(value: c.callType, items: [for (final e in _call.entries) (e.key, e.value)], onChanged: (v) {
                        c.callType = v;
                        s.changed(now: true);
                      }),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 74,
                      child: Select8<int>(value: c.timeslot, items: const [(0, '–'), (1, 'TS1'), (2, 'TS2')], onChanged: (v) {
                        c.timeslot = v;
                        s.changed(now: true);
                      }),
                    ),
                    iconBtn('delete', () => s.removeContacts({c.number}), tip: 'Löschen'),
                  ]),
                ),
            ]),
          ]),
        ),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('Talkgroups hinzufügen'),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(hintText: 'Nummer oder Name, z. B. 262 oder Lokal'),
              onChanged: (v) {
                t?.cancel();
                t = Timer(const Duration(milliseconds: 200), () => setState(() => tgs = s.store.talkgroups(v.trim(), 200)));
              },
            ),
            const SizedBox(height: 6),
            ListBox(height: 220, empty: 'Keine Talkgroups – unter „Listen & IDs“ aktualisieren', children: [
              for (final tg in tgs)
                ListRow('${tg.id} · ${tg.name}', trailing: tg.network, onTap: () => s.toast(s.addContact(tg.name, tg.id, CallType.group))),
            ]),
            const SizedBox(height: 14),
            const H2('DMR-ID nachschlagen'),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(hintText: 'Rufzeichen oder DMR-ID'),
              onChanged: (v) {
                t?.cancel();
                t = Timer(const Duration(milliseconds: 250), () => setState(() {
                      idq = v.trim();
                      ids = idq.length < 2 ? [] : s.store.findIds(idq);
                    }));
              },
            ),
            const SizedBox(height: 6),
            ListBox(height: 180, empty: idq.length < 2 ? '' : 'Nichts gefunden – Listen schon aktualisiert?', children: [
              for (final d in ids)
                ListRow('${d.id} · ${d.callsign} ${d.name}', onTap: () => s.toast(s.addContact(d.callsign, d.id, CallType.private))),
            ]),
          ]),
        ),
      ]),
    ]);
  }
}
