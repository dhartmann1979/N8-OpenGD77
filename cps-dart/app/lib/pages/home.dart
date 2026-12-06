// Start: die einfache Ansicht – Gerät, Rufzeichen, Listen antippen, aufs Gerät.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../main.dart';
import '../state.dart';
import '../theme.dart';
import 'actions.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return PageBody(children: [
      if (s.freifunk)
        const Banner8(
          color: N8.green,
          child: Text.rich(TextSpan(children: [
            TextSpan(text: 'Betriebsart Freifunk: ', style: TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: 'gesendet wird nur auf PMR446 (500 mW) und Freenet (1 W), FM und DMR, empfangen überall.'),
          ])),
        ),
      const _Flow(),
      const SizedBox(height: 14),
      const CardGrid(minWidth: 340, children: [_FreqTile(), _TgTile(), _IdTile()]),
    ]);
  }
}

class _Flow extends StatelessWidget {
  const _Flow();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    Widget step(int n, String title, Widget body) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: N8.primary),
            child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              body,
            ]),
          ),
        ]);
    final ok = s.scan.cpsPorts.isNotEmpty;
    return Glass(
      child: CardGrid(minWidth: 240, children: [
        step(1, 'Funkgerät', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.deviceText, style: TextStyle(fontSize: 12.5, color: ok ? const Color(0xFF7EF0A0) : N8.dim)),
          const SizedBox(height: 8),
          PillButton('Vom Gerät lesen', icon: 'read', small: true, onPressed: s.busy ? null : () => readDevice(context)),
        ])),
        step(2, 'Du', Wrap(spacing: 8, runSpacing: 8, children: [
          SyncField(
            width: 120,
            value: s.cp.callsign,
            hint: 'Rufzeichen',
            maxLength: 8,
            upper: true,
            onChanged: (v) {
              s.cp.callsign = cut(v.toUpperCase(), 8);
              s.changed();
            },
          ),
          SyncField(
            width: 120,
            value: s.cp.dmrId == 0 ? '' : '${s.cp.dmrId}',
            hint: 'DMR-ID',
            number: true,
            onChanged: (v) {
              s.cp.dmrId = (int.tryParse(v) ?? 0).clamp(0, 16777215);
              s.changed();
            },
          ),
        ])),
        step(3, 'Listen wählen', const Dim('Frequenzen, Talkgroups und IDs unten antippen.')),
        step(4, 'Aufs Gerät', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Dim('Kanäle, Zonen und Talkgroups. Beim zweiten Mal nur die Änderungen.'),
          const SizedBox(height: 8),
          PillButton('Aufs Gerät schreiben', icon: 'write', primary: true, small: true, onPressed: s.busy ? null : () => writeDevice(context)),
        ])),
      ]),
    );
  }
}

class _TileHead extends StatelessWidget {
  final String icon, title;
  final Widget sub;
  final String count;
  final Gradient grad;
  final String? countTip;
  const _TileHead(this.icon, this.title, this.sub, this.count, this.grad, {this.countTip});
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: grad),
          child: N8Icon(icon, size: 24, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H2(title), const SizedBox(height: 2), sub])),
        Tooltip(
          message: countTip ?? '',
          child: GradientText(count, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -1), gradient: grad),
        ),
      ]);
}

class _Pill extends StatelessWidget {
  final String text;
  final String? small;
  final bool on, own;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  const _Pill(this.text, {this.small, this.on = false, this.own = false, this.onTap, this.onRemove});
  @override
  Widget build(BuildContext context) {
    final c = on ? N8.green : (own ? N8.violet : null);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.fromLTRB(12, 6, onRemove != null ? 4 : 12, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: c == null ? N8.glassStrong : c.withValues(alpha: 0.2),
            border: Border.all(color: c == null ? N8.border : c.withValues(alpha: 0.55)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (on) const Padding(padding: EdgeInsets.only(right: 5), child: N8Icon('check', size: 14, color: Color(0xFF7EF0A0))),
            Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? const Color(0xFF7EF0A0) : N8.text)),
            if (small != null) Padding(padding: const EdgeInsets.only(left: 6), child: Text(small!, style: const TextStyle(fontSize: 11, color: N8.dim))),
            if (onRemove != null)
              InkWell(
                onTap: onRemove,
                customBorder: const CircleBorder(),
                child: const Padding(padding: EdgeInsets.all(4), child: N8Icon('close', size: 12, color: N8.dim)),
              ),
          ]),
        ),
      ),
    );
  }
}

class _FreqTile extends StatelessWidget {
  const _FreqTile();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final counts = <String, int>{};
    for (final p in s.presets) {
      counts[p.list] = (counts[p.list] ?? 0) + 1;
    }
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _TileHead('freq', 'Meine Frequenzen', const Dim('Antippen nimmt die Liste ins Gerät, nochmal antippen nimmt sie raus.'),
            '${s.cp.channels.length}', N8.freqGrad),
        const SizedBox(height: 14),
        Wrap(spacing: 7, runSpacing: 7, children: [
          for (final e in counts.entries)
            _Pill(
              e.key.startsWith(userListPrefix) ? e.key.substring(userListPrefix.length) : e.key,
              small: '${e.value}',
              on: s.listZones(e.key).isNotEmpty,
              own: e.key.startsWith(userListPrefix),
              onTap: s.busy ? null : () => _toggle(context, s, e.key),
            ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: SyncField(
              value: s.setting('locator'),
              hint: 'Locator, z. B. JO41VV',
              maxLength: 8,
              upper: true,
              commitOnBlur: true,
              onChanged: (_) {},
              onSubmitted: (v) => s.setSetting('locator', v.trim().toUpperCase()),
            ),
          ),
          const SizedBox(width: 8),
          PillButton('Relais in meiner Nähe …', icon: 'pin', onPressed: () {
            if (s.setting('locator').isEmpty) {
              s.toast('Bitte zuerst deinen Locator eintragen', bad: true);
              return;
            }
            pickFromRepeaters(context);
          }),
        ]),
      ]),
    );
  }

  Future<void> _toggle(BuildContext context, AppState s, String list) async {
    final zones = s.listZones(list);
    if (zones.isNotEmpty) {
      final nums = zones.expand((z) => z.channels).toSet();
      final keep = s.cp.zones.where((z) => !zones.contains(z)).expand((z) => z.channels).toSet();
      if (!await confirm(context, 'Liste herausnehmen', '„$list“ wieder herausnehmen? Die ${nums.length} Kanäle dieser Liste werden gelöscht.')) {
        return;
      }
      s.cp.zones.removeWhere(zones.contains);
      s.removeChannels(nums.difference(keep));
      s.toast('„$list“ herausgenommen');
      return;
    }
    final tg = s.groupContacts.firstOrNull;
    s.toast(s.addChannels([for (final p in s.presets.where((p) => p.list == list)) s.channelFromPreset(p, contact: tg?.number ?? 0)], list));
  }
}

class _TgTile extends StatefulWidget {
  const _TgTile();
  @override
  State<_TgTile> createState() => _TgTileState();
}

class _TgTileState extends State<_TgTile> {
  List<Talkgroup> results = [];
  String q = '';
  Timer? t;

  void _search(AppState s) {
    setState(() => results = q.isEmpty ? [] : s.store.talkgroups(q, 40));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final tgs = s.groupContacts;
    final have = tgs.map((c) => c.id).toSet();
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _TileHead(
            'tg',
            'Talkgroups',
            const Text.rich(TextSpan(style: TextStyle(color: N8.dim, fontSize: 12.5), children: [
              TextSpan(text: 'Von '),
              TextSpan(text: 'FreeRadioID.net', style: TextStyle(fontWeight: FontWeight.w700, color: N8.text)),
              TextSpan(text: ' und '),
              TextSpan(text: 'Die N8schicht', style: TextStyle(fontWeight: FontWeight.w700, color: N8.text)),
              TextSpan(text: '.'),
            ])),
            '${tgs.length}',
            N8.tgGrad),
        const SizedBox(height: 14),
        TextField(
          decoration: const InputDecoration(
              hintText: 'Talkgroup suchen: Nummer oder Name',
              prefixIcon: Padding(padding: EdgeInsets.all(10), child: N8Icon('search', size: 16, color: N8.dim))),
          onChanged: (v) {
            q = v.trim();
            t?.cancel();
            t = Timer(const Duration(milliseconds: 200), () => _search(s));
          },
        ),
        if (q.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 180),
            child: results.isEmpty
                ? const Padding(padding: EdgeInsets.all(10), child: Dim('Nichts gefunden. Unter „DMR-IDs“ einmal „Listen holen“.'))
                : ListView(shrinkWrap: true, children: [
                    for (final tg in results)
                      ListRow('${tg.id} · ${tg.name}',
                          trailing: have.contains(tg.id) ? 'schon drin' : '+ hinzufügen',
                          selected: have.contains(tg.id),
                          onTap: () => s.toast(s.addContact(tg.name, tg.id, CallType.group))),
                  ]),
          ),
        const SizedBox(height: 10),
        if (tgs.isEmpty)
          const Dim('Noch keine Talkgroups. Oben suchen oder alle übernehmen.')
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in tgs.take(60)) _Pill(c.name, small: '${c.id}', on: true, onRemove: () => s.removeContacts({c.number})),
            if (tgs.length > 60) Dim('und ${tgs.length - 60} weitere'),
          ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          PillButton('Alle Talkgroups übernehmen', small: true, onPressed: s.busy ? null : () => _all(context, s)),
          PillButton('Alle entfernen', small: true, onPressed: tgs.isEmpty ? null : () => _clear(context, s)),
        ]),
      ]),
    );
  }

  Future<void> _all(BuildContext context, AppState s) async {
    final all = s.store.talkgroups('', 5000);
    if (all.isEmpty) {
      s.toast('Noch keine Talkgroups geladen. Unter „DMR-IDs“ zuerst „Listen holen“.', bad: true);
      return;
    }
    final have = s.groupContacts.map((c) => c.id).toSet();
    final add = all.where((t) => !have.contains(t.id)).toList();
    final room = 1024 - s.cp.contacts.length;
    final take = add.length < room ? add.length : room;
    if (!await confirm(context, 'Talkgroups',
        '$take Talkgroups übernehmen?${add.length > room ? '\nEs passen nur $room von ${add.length} ins Gerät (1024 Kontakte).' : ''}')) {
      return;
    }
    var n = 0;
    for (final t in add) {
      final num = s.freeContactNumber();
      if (num == null) break;
      s.cp.contacts.add(Contact(number: num, name: cut(t.name, 16), id: t.id));
      n++;
    }
    s.cp.contacts.sort((a, b) => a.number.compareTo(b.number));
    s.changed(now: true);
    s.toast('$n Talkgroups übernommen');
  }

  Future<void> _clear(BuildContext context, AppState s) async {
    final tgs = s.groupContacts;
    if (!await confirm(context, 'Talkgroups', 'Alle ${tgs.length} Talkgroups aus dem Codeplug entfernen?', warn: true)) return;
    s.removeContacts(tgs.map((c) => c.number).toSet());
    s.toast('Talkgroups entfernt');
  }
}

class _IdTile extends StatelessWidget {
  const _IdTile();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final src = s.idSources;
    final total = src.fold(0, (a, k) => a + s.idCountFor(k));
    Widget source(String key, String title, String empty) {
      final n = s.idCountFor(key);
      final on = src.contains(key);
      return Material(
        color: on ? const Color(0x24BF5AF2) : N8.glass,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? const Color(0x73BF5AF2) : N8.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => s.setIdSources([
            for (final k in AppState.idSourceNames)
              if (k == key ? !on : src.contains(k)) k
          ]),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(children: [
              IgnorePointer(child: Checkbox(value: on, onChanged: (_) {})),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Dim(n > 0 ? '${deNum(n)} IDs' : empty),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _TileHead('id', 'DMR-IDs', const Dim('Das Gerät zeigt zu jeder ID Rufzeichen und Vorname.'),
            total > 9999 ? '${(total / 1000).round()}k' : '$total', N8.idGrad,
            countTip: '${deNum(total)} DMR-IDs'),
        const SizedBox(height: 14),
        source('FreeRadioID', 'FreeRadioID.net', 'noch nicht geladen'),
        const SizedBox(height: 7),
        source('N8schicht', 'Die N8schicht', 'noch nicht geladen'),
        if (s.expert) ...[const SizedBox(height: 7), source('RadioID', 'RadioID.net', 'nur Amateurfunk')],
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          PillButton('Listen holen', icon: 'refresh', onPressed: s.busy ? null : () => updateLists(context)),
          PillButton('IDs ins Gerät', icon: 'write', primary: true, onPressed: s.busy ? null : () => writeIds(context)),
        ]),
        if (s.lastUpdate.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Dim(s.lastUpdate)),
      ]),
    );
  }
}
