// Auswahl aus Listen (Frequenzlisten, Relais, Bandplan) mit Suche, Mehrfachauswahl und Zone.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class PickConfig<T> {
  final String title;
  final List<String>? lists;
  final bool modeFilter;
  final bool radius;
  final List<String> head;
  final Future<List<T>> Function(String list, String query, String mode, double radiusKm) items;
  final List<String> Function(T) row;
  final String Function(String list, String query) zoneName;
  final void Function(List<T> chosen, String? zone) add;
  const PickConfig({
    required this.title,
    this.lists,
    this.modeFilter = false,
    this.radius = false,
    required this.head,
    required this.items,
    required this.row,
    required this.zoneName,
    required this.add,
  });
}

Future<void> showPickDialog<T>(BuildContext context, PickConfig<T> cfg) =>
    showDialog(context: context, builder: (_) => _PickDialog<T>(cfg));

class _PickDialog<T> extends StatefulWidget {
  final PickConfig<T> cfg;
  const _PickDialog(this.cfg);
  @override
  State<_PickDialog<T>> createState() => _PickDialogState<T>();
}

class _PickDialogState<T> extends State<_PickDialog<T>> {
  late String list = widget.cfg.lists?.firstOrNull ?? '';
  String query = '', mode = '';
  double radius = 50;
  List<T> items = [];
  final chosen = <int>{};
  bool zone = false;
  Timer? t;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final r = await widget.cfg.items(list, query, mode, radius);
    if (!mounted) return;
    setState(() {
      items = r;
      chosen.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.cfg;
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 760;
    return Dialog(
      insetPadding: EdgeInsets.all(narrow ? 8 : 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1100, maxHeight: size.height * 0.9),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              H2(cfg.title),
              if (cfg.lists != null)
                Select8<String>(
                  width: 260,
                  value: list,
                  items: [for (final l in cfg.lists!) (l, l)],
                  onChanged: (v) {
                    list = v;
                    _refresh();
                  },
                ),
              if (cfg.modeFilter)
                Select8<String>(
                  width: 170,
                  value: mode,
                  items: const [('', 'FM + DMR'), ('fm', 'nur FM (analog)'), ('dmr', 'nur DMR (digital)')],
                  onChanged: (v) {
                    mode = v;
                    _refresh();
                  },
                ),
              if (cfg.radius)
                Select8<double>(
                  width: 120,
                  value: radius,
                  items: const [(0, 'überall'), (25, '25 km'), (50, '50 km'), (100, '100 km'), (200, '200 km')],
                  onChanged: (v) {
                    radius = v;
                    _refresh();
                  },
                ),
              SizedBox(
                width: 220,
                child: TextField(
                  decoration: const InputDecoration(hintText: 'Suchen …', prefixIcon: Padding(padding: EdgeInsets.all(10), child: N8Icon('search', size: 16, color: N8.dim))),
                  onChanged: (v) {
                    query = v.trim();
                    t?.cancel();
                    t = Timer(const Duration(milliseconds: 200), _refresh);
                  },
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Flexible(
              child: Container(
                decoration: BoxDecoration(color: const Color(0x26000000), borderRadius: BorderRadius.circular(14), border: Border.all(color: N8.border)),
                child: Column(children: [
                  _row(
                    Checkbox(
                      value: items.isNotEmpty && chosen.length == items.length,
                      onChanged: (v) => setState(() => v == true ? chosen.addAll(List.generate(items.length, (i) => i)) : chosen.clear()),
                    ),
                    cfg.head,
                    head: true,
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      itemCount: items.length,
                      itemExtent: 40,
                      itemBuilder: (_, i) => InkWell(
                        onTap: () => setState(() => chosen.contains(i) ? chosen.remove(i) : chosen.add(i)),
                        child: Container(
                          color: chosen.contains(i) ? const Color(0x1F5AC8FA) : null,
                          child: _row(
                            Checkbox(value: chosen.contains(i), onChanged: (_) => setState(() => chosen.contains(i) ? chosen.remove(i) : chosen.add(i))),
                            cfg.row(items[i]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Dim('${items.length} Einträge, ${chosen.length} gewählt'),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Checkbox(value: zone, onChanged: (v) => setState(() => zone = v ?? false)),
                const Text('zusätzlich als Zone anlegen', style: TextStyle(fontSize: 13)),
              ]),
              PillButton('Schließen', onPressed: () => Navigator.pop(context)),
              PillButton('Ausgewählte hinzufügen', icon: 'add', primary: true, onPressed: chosen.isEmpty
                  ? null
                  : () {
                      final picked = [for (final i in chosen.toList()..sort()) items[i]];
                      final z = zone ? cfg.zoneName(list, query).trim() : null;
                      Navigator.pop(context);
                      cfg.add(picked, z);
                    }),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _row(Widget check, List<String> cells, {bool head = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          SizedBox(width: 40, child: check),
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: i == 0 || i == cells.length - 1 ? 3 : 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(cells[i],
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        color: head ? N8.dim : N8.text,
                        fontWeight: head ? FontWeight.w600 : FontWeight.w400,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              ),
            ),
        ]),
      );
}
