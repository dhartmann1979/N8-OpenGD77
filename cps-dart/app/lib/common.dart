import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'state.dart';
import 'theme.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

Future<bool> confirm(BuildContext context, String title, String text, {bool warn = false, String ok = 'OK'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Row(children: [
        if (warn) const Padding(padding: EdgeInsets.only(right: 10), child: N8Icon('flash', size: 20, color: N8.amber)),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
      ]),
      content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: Text(text, style: const TextStyle(height: 1.45))),
      actions: [
        PillButton('Abbrechen', onPressed: () => Navigator.pop(c, false)),
        PillButton(ok, primary: true, onPressed: () => Navigator.pop(c, true)),
      ],
    ),
  );
  return r ?? false;
}

/// Datei wählen und lesen. Liefert (Name, Inhalt) oder null.
Future<(String, Uint8List)?> pickBytes(List<String> ext, {String? title}) async {
  final f = await FilePicker.pickFile(
    dialogTitle: title,
    type: ext.isEmpty ? FileType.any : FileType.custom,
    allowedExtensions: ext.isEmpty ? null : ext,
  );
  if (f == null) return null;
  return (f.name, await f.readAsBytes());
}

/// Speichern unter … Liefert den Ort (zum Anzeigen) oder null.
Future<String?> saveBytes(String fileName, Uint8List bytes, {String? title}) async {
  final u = await FilePicker.saveFile(fileName: fileName, bytes: bytes, dialogTitle: title);
  if (u == null) return null;
  return u.scheme == 'file' ? u.toFilePath() : fileName;
}

/// Eingabefeld, das seinen Text nur übernimmt, solange es nicht bearbeitet wird.
class SyncField extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? label;
  final String? hint;
  final int? maxLength;
  final bool number;
  final bool obscure;
  final bool upper;
  final double? width;
  final bool commitOnBlur;
  const SyncField({
    super.key,
    required this.value,
    required this.onChanged,
    this.onSubmitted,
    this.label,
    this.hint,
    this.maxLength,
    this.number = false,
    this.obscure = false,
    this.upper = false,
    this.width,
    this.commitOnBlur = false,
  });
  @override
  State<SyncField> createState() => _SyncFieldState();
}

class _SyncFieldState extends State<SyncField> {
  late final c = TextEditingController(text: widget.value);
  final f = FocusNode();

  @override
  void initState() {
    super.initState();
    f.addListener(() {
      if (!f.hasFocus && widget.commitOnBlur) widget.onSubmitted?.call(c.text);
    });
  }

  @override
  void didUpdateWidget(SyncField old) {
    super.didUpdateWidget(old);
    if (!f.hasFocus && c.text != widget.value) c.text = widget.value;
  }

  @override
  void dispose() {
    c.dispose();
    f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.width,
        child: TextField(
          controller: c,
          focusNode: f,
          obscureText: widget.obscure,
          maxLength: widget.maxLength,
          keyboardType: widget.number ? TextInputType.number : null,
          textCapitalization: widget.upper ? TextCapitalization.characters : TextCapitalization.none,
          decoration: InputDecoration(labelText: widget.label, hintText: widget.hint, counterText: ''),
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
        ),
      );
}

/// Kleine Liste mit Kopf (Zonen, RX-Gruppen).
class ListBox extends StatelessWidget {
  final List<Widget> children;
  final String empty;
  final double height;
  const ListBox({super.key, required this.children, this.empty = '', this.height = 360});
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(
          color: const Color(0x26000000),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: N8.border),
        ),
        child: children.isEmpty
            ? Center(child: Dim(empty))
            : ListView(padding: const EdgeInsets.all(4), children: children),
      );
}

class ListRow extends StatelessWidget {
  final String text;
  final String? trailing;
  final bool selected;
  final VoidCallback? onTap;
  final List<Widget> actions;
  const ListRow(this.text, {super.key, this.trailing, this.selected = false, this.onTap, this.actions = const []});
  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0x2E5AC8FA) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(children: [
              Expanded(child: Text(text, overflow: TextOverflow.ellipsis)),
              if (trailing != null) Text(trailing!, style: const TextStyle(color: N8.dim, fontSize: 12)),
              ...actions,
            ]),
          ),
        ),
      );
}

Widget iconBtn(String icon, VoidCallback? onTap, {String? tip, Color? color}) => IconButton(
      onPressed: onTap,
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      iconSize: 16,
      icon: N8Icon(icon, size: 16, color: color ?? N8.dim),
    );
