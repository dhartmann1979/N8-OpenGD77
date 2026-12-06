// Listen & IDs: aktualisieren, DMR-IDs ins Gerät, Relaislisten, eigene Frequenzlisten, Bandplan.
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:n8gd77/n8gd77.dart';

import '../common.dart';
import '../main.dart';
import '../state.dart';
import '../theme.dart';
import 'actions.dart';

class ListsPage extends StatefulWidget {
  const ListsPage({super.key});
  @override
  State<ListsPage> createState() => _ListsPageState();
}

class _ListsPageState extends State<ListsPage> {
  final srcName = TextEditingController();
  final ulName = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final st = s.idStats;
    final sources = s.store.repeaterSources();
    final own = <String, int>{};
    for (final p in s.presets.where((p) => p.list.startsWith(userListPrefix))) {
      own[p.list] = (own[p.list] ?? 0) + 1;
    }
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [Expanded(child: Dim(k, small: false)), Text(v, style: const TextStyle(fontWeight: FontWeight.w700))]),
        );
    return PageBody(children: [
      CardGrid(children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('Listen aktualisieren'),
            const SizedBox(height: 6),
            const Dim('Lädt DMR-IDs von FreeRadioID.net, der N8schicht und auf Wunsch RadioID.net, dazu Relais und Talkgroups. '
                'Alles bleibt in der lokalen Datenbank.'),
            const SizedBox(height: 10),
            kv('DMR-IDs gesamt', deNum(st.total)),
            kv('davon FreeRadioID', deNum(st.freeradioid)),
            kv('davon N8schicht', deNum(st.n8schicht)),
            kv('davon RadioID', deNum(st.radioid)),
            const SizedBox(height: 10),
            Row(children: [PillButton('Jetzt aktualisieren', icon: 'refresh', primary: true, onPressed: s.busy ? null : () => updateLists(context))]),
            for (final r in s.updateReport)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('${r.name}: ${r.error == null ? '${deNum(r.count!)} Einträge' : 'Fehler: ${r.error}'}',
                    style: TextStyle(fontSize: 12.5, color: r.error == null ? N8.dim : const Color(0xFFFF8A80))),
              ),
          ]),
        ),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('DMR-IDs ins Gerät'),
            const SizedBox(height: 6),
            const Dim('Das Gerät zeigt dann zu jeder ID Rufzeichen und Vorname. Platz ist für etwa 16.000 Einträge mit Namen '
                'oder 21.800 nur mit Rufzeichen.'),
            const SizedBox(height: 12),
            Select8<String>(
              label: 'Anzeige',
              value: s.setting('id_len', '16'),
              items: const [('16', 'Rufzeichen und Vorname'), ('8', 'nur Rufzeichen (mehr Einträge)')],
              onChanged: (v) => s.setSetting('id_len', v),
            ),
            const SizedBox(height: 12),
            SyncField(
              label: 'Bevorzugen, wenn nicht alle passen (ID-Anfänge)',
              value: s.setting('id_prefer', '262, 263, 264, 232, 228'),
              commitOnBlur: true,
              onChanged: (_) {},
              onSubmitted: (v) => s.setSetting('id_prefer', v),
            ),
            const SizedBox(height: 12),
            Row(children: [PillButton('DMR-IDs schreiben', icon: 'write', primary: true, onPressed: s.busy ? null : () => writeIds(context))]),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      CardGrid(children: [
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('Relaislisten (analog + digital)'),
            const SizedBox(height: 6),
            const Dim('DMR-Relais kommen von RadioID.net und FreeRadioID. FM- und DMR-Relais in Deutschland liefert repeatermap.de – '
                'ohne Schlüssel alle Relais im Umkreis von 50 km um deinen Locator, mit eigenem API-Schlüssel die ganze Liste. '
                'Eigene Listen (z. B. die Relaisliste deines Distrikts) lassen sich als CSV einlesen.'),
            const SizedBox(height: 12),
            SyncField(
              label: 'Eigener Locator (für die Umkreissuche)',
              hint: 'z. B. JO62QM',
              maxLength: 8,
              upper: true,
              value: s.setting('locator'),
              commitOnBlur: true,
              onChanged: (_) {},
              onSubmitted: (v) => s.setSetting('locator', v.trim().toUpperCase()),
            ),
            const SizedBox(height: 8),
            Row(children: [
              const Expanded(child: Dim('Relais im Umkreis von 50 km um den Locator von repeatermap.de holen (ohne API-Schlüssel).')),
              const SizedBox(width: 8),
              PillButton('Relais nach Locator holen', icon: 'download', onPressed: _fetching ? null : () => _fetchRepeatermap(s)),
            ]),
            const SizedBox(height: 10),
            SyncField(
              label: 'API-Schlüssel repeatermap.de',
              hint: 'optional',
              obscure: true,
              value: s.setting('repeatermap_token'),
              commitOnBlur: true,
              onChanged: (_) {},
              onSubmitted: (v) => s.setSetting('repeatermap_token', v.trim()),
            ),
            const SizedBox(height: 10),
            if (sources.isEmpty) const Dim('Noch keine Relais – „Jetzt aktualisieren“ oder CSV einlesen'),
            for (final (name, n) in sources)
              ListRow(name, trailing: deNum(n), actions: [
                iconBtn('delete', () async {
                  if (!await confirm(context, 'Relaisliste', 'Relaisliste „$name“ entfernen?')) return;
                  final k = s.store.deleteRepeaterSource(name);
                  setState(() {});
                  s.toast('$k Relais aus „$name“ entfernt');
                }, tip: 'Liste entfernen'),
              ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: srcName, decoration: const InputDecoration(hintText: 'Name der Liste, z. B. Distrikt Y'))),
              const SizedBox(width: 8),
              PillButton('CSV einlesen …', icon: 'open', onPressed: () => _importRepeaters(s)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              const Expanded(child: Dim('Relaisliste von repeatermap.de als Datei einlesen (API-Antwort JSON, gespeicherte Suchseite HTML oder CSV).')),
              const SizedBox(width: 8),
              PillButton('RepeaterMap-Datei …', icon: 'open', onPressed: () => _importRepeatermap(s)),
            ]),
          ]),
        ),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const H2('Eigene Frequenzlisten'),
            const SizedBox(height: 6),
            const Dim('Eigene Listen erscheinen auf der Startseite und unter „Aus Frequenzliste“. Anlegen: Kanäle markieren und '
                '„Als eigene Liste“ wählen, oder eine CSV-Datei (Spalten Name, RX MHz, TX MHz, Art, TX-Ton) einlesen.'),
            const SizedBox(height: 10),
            if (own.isEmpty) const Dim('Noch keine eigenen Listen'),
            for (final e in own.entries)
              ListRow(e.key.substring(userListPrefix.length), trailing: '${e.value}', actions: [
                iconBtn('delete', () async {
                  if (!await confirm(context, 'Eigene Liste', 'Eigene Liste „${e.key.substring(userListPrefix.length)}“ löschen?')) return;
                  s.store.deleteUserList(e.key);
                  s.reloadLists();
                  s.toast('Liste gelöscht');
                }, tip: 'Liste löschen'),
              ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: ulName, decoration: const InputDecoration(hintText: 'Name der neuen Liste'))),
              const SizedBox(width: 8),
              PillButton('CSV einlesen …', icon: 'open', onPressed: () => _importUserList(s)),
            ]),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const H2('Bandplan'),
          const SizedBox(height: 8),
          for (final b in s.bands)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: b.tx == 'pmr446' || b.tx == 'freenet' ? const Color(0x1A30D158) : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(children: [
                Expanded(flex: 5, child: Text(b.name, style: const TextStyle(fontSize: 13))),
                Expanded(flex: 2, child: Text(mhzText(b.fromHz), style: const TextStyle(fontSize: 13, fontFeatures: [FontFeature.tabularFigures()]))),
                Expanded(flex: 2, child: Text(mhzText(b.toHz), style: const TextStyle(fontSize: 13, fontFeatures: [FontFeature.tabularFigures()]))),
                Expanded(flex: 3, child: Text(bandTx[b.tx] ?? b.tx, style: const TextStyle(fontSize: 13))),
                Expanded(flex: 5, child: Text(b.note, style: const TextStyle(fontSize: 12.5, color: N8.dim))),
              ]),
            ),
          const SizedBox(height: 8),
          Dim(s.store.hasOwnBandplan
              ? 'Eigener Bandplan aktiv. Verbindlich sind DARC-Bandplan und Bundesnetzagentur.'
              : 'Deutschland / IARU Region 1, nur die Bereiche, die die Geräte abdecken. Verbindlich sind DARC-Bandplan und Bundesnetzagentur.'),
          const SizedBox(height: 10),
          const Dim('Eigener Bandplan oder Frequenzplan: CSV mit den Spalten Name; von MHz; bis MHz; Senden (afu, pmr446, freenet, nein); '
              'Hinweis. Am einfachsten den aktuellen Plan exportieren, ändern und wieder einlesen. Die Freifunk-Grenzen auf PMR446 und '
              'Freenet gelten immer, egal was im Plan steht.'),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PillButton('Bandplan einlesen …', icon: 'open', onPressed: () => _importBandplan(s)),
            PillButton('Bandplan exportieren …', icon: 'save', onPressed: () async {
              final p = await saveBytes('bandplan.csv', Uint8List.fromList(utf8.encode(bandplanToCsv(s.bands))));
              if (p != null) s.toast('Bandplan gespeichert: $p');
            }),
            if (s.store.hasOwnBandplan)
              PillButton('Mitgelieferten Plan nehmen', icon: 'refresh', onPressed: () {
                s.resetBandplan();
                s.toast('Mitgelieferter Bandplan wieder aktiv');
              }),
          ]),
        ]),
      ),
    ]);
  }

  Future<void> _importRepeaters(AppState s) async {
    final f = await pickBytes(['csv', 'txt']);
    if (f == null) return;
    final name = srcName.text.trim().isEmpty ? 'Eigene Liste' : srcName.text.trim();
    try {
      final (n, notes) = s.store.importRepeatersCsv(name, utf8.decode(f.$2, allowMalformed: true));
      setState(() {});
      s.toast('$n Relais als „$name“ importiert${notes.isEmpty ? '' : ', ${notes.length} Zeilen übersprungen'}');
    } catch (e) {
      s.toast('$e', bad: true);
    }
  }

  bool _fetching = false;

  Future<void> _fetchRepeatermap(AppState s) async {
    final loc = s.setting('locator').trim().toUpperCase();
    if (locatorToLatLon(loc) == null) {
      s.toast('Bitte zuerst deinen Locator eintragen (z. B. JO41OR)', bad: true);
      return;
    }
    setState(() => _fetching = true);
    try {
      final n = await fetchRepeatermapLocator(s.store, loc);
      s.toast('$n FM- und DMR-Relais um $loc von repeatermap.de übernommen');
    } catch (e) {
      s.toast('$e', bad: true);
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _importRepeatermap(AppState s) async {
    final f = await pickBytes(['json', 'csv', 'txt', 'html', 'htm']);
    if (f == null) return;
    try {
      final (n, notes) = s.store.importRepeatermapFile(utf8.decode(f.$2, allowMalformed: true));
      setState(() {});
      s.toast('$n Relais von repeatermap.de übernommen${notes.isEmpty ? '' : ', ${notes.length} Zeilen übersprungen'}');
    } catch (e) {
      s.toast('$e', bad: true);
    }
  }

  Future<void> _importBandplan(AppState s) async {
    final f = await pickBytes(['csv', 'txt', 'json']);
    if (f == null) return;
    try {
      final n = s.importBandplan(utf8.decode(f.$2, allowMalformed: true));
      s.toast('Bandplan mit $n Bändern übernommen');
    } catch (e) {
      s.toast('$e', bad: true);
    }
  }

  Future<void> _importUserList(AppState s) async {
    final name = ulName.text.trim();
    if (name.isEmpty) {
      s.toast('Bitte zuerst einen Namen für die Liste eingeben', bad: true);
      return;
    }
    final f = await pickBytes(['csv', 'txt']);
    if (f == null) return;
    final (list, _) = channelsFromCsv(utf8.decode(f.$2, allowMalformed: true), s.cp);
    s.store.saveUserList(name, [
      for (final c in list)
        Preset(list: name, name: c.name, rxHz: c.rxHz, txHz: c.txHz, dmr: c.mode == Mode.dmr, tone: c.txTone, rxOnly: c.rxOnly)
    ]);
    s.reloadLists();
    s.toast('Eigene Liste „$name“ mit ${list.length} Einträgen angelegt');
  }
}
