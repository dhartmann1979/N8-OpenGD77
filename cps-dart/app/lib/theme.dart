// N8-Glasdesign: dunkler Nachthimmel, farbige Lichter, Glaskarten (wie DMR-Dashboard, N8-Hotspot).
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

class N8 {
  static const accent = Color(0xFF5AC8FA);
  static const blue = Color(0xFF0A84FF);
  static const indigo = Color(0xFF5E5CE6);
  static const green = Color(0xFF30D158);
  static const amber = Color(0xFFFFD60A);
  static const red = Color(0xFFFF453A);
  static const violet = Color(0xFFBF5AF2);
  static const pink = Color(0xFFFF375F);
  static const text = Color(0xFFF5F7FB);
  static const dim = Color(0x9EEBF0FA);
  static const faint = Color(0x6BEBF0FA);
  static const glass = Color(0x0EFFFFFF);
  static const glassStrong = Color(0x17FFFFFF);
  static const border = Color(0x1FFFFFFF);
  static const highlight = Color(0x2EFFFFFF);
  static const bgTop = Color(0xFF070B17);
  static const bgBottom = Color(0xFF0B1224);
  static const primary = LinearGradient(colors: [blue, indigo], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const freqGrad = LinearGradient(colors: [green, accent]);
  static const tgGrad = LinearGradient(colors: [accent, blue]);
  static const idGrad = LinearGradient(colors: [violet, pink]);
  static const mono = 'JetBrainsMono';

  static ThemeData theme() {
    const scheme = ColorScheme.dark(
      primary: accent,
      secondary: blue,
      surface: Color(0xFF111A33),
      error: red,
      onSurface: text,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Inter', brightness: Brightness.dark);
    final field = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: border));
    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      textTheme: base.textTheme
          .copyWith(bodyLarge: const TextStyle(fontSize: 14), titleMedium: const TextStyle(fontSize: 14))
          .apply(bodyColor: text, displayColor: text),
      dividerColor: border,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0x12FFFFFF),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: field,
        enabledBorder: field,
        focusedBorder: field.copyWith(borderSide: const BorderSide(color: accent, width: 1.6)),
        labelStyle: const TextStyle(color: dim),
        hintStyle: const TextStyle(color: faint),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xF0121A33),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: border)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: const BorderSide(color: dim, width: 1.4),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: const Color(0xF5121A33),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: border)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: const Color(0xF0121A33), borderRadius: BorderRadius.circular(10), border: Border.all(color: border)),
        textStyle: const TextStyle(color: text, fontSize: 12.5),
      ),
    );
  }
}

/// Hintergrund mit Nachthimmel und drei weichen Lichtern.
class N8Background extends StatelessWidget {
  final Widget child;
  const N8Background({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Stack(children: [
        const Positioned.fill(child: ColoredBox(color: N8.bgBottom)),
        Positioned.fill(child: Image.asset('assets/brand/background.webp', fit: BoxFit.cover, filterQuality: FilterQuality.medium)),
        Positioned.fill(child: child),
      ]);
}

/// Glaskarte.
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final Color? borderColor;
  final bool blur;
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
    this.tint,
    this.borderColor,
    this.blur = false,
  });

  @override
  Widget build(BuildContext context) {
    final box = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: tint ?? const Color(0x0FFFFFFF),
        border: Border.all(color: borderColor ?? N8.border),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 30, offset: Offset(0, 10))],
      ),
      child: Padding(padding: padding, child: child),
    );
    if (!blur) return box;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22), child: box),
    );
  }
}

/// Symbol aus dem N8-Iconset (assets/icons).
class N8Icon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  const N8Icon(this.name, {super.key, this.size = 20, this.color});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/icons/$name.svg',
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color ?? IconTheme.of(context).color ?? N8.text, BlendMode.srcIn),
      );
}

/// Pillen-Knopf im N8-Stil.
class PillButton extends StatelessWidget {
  final String label;
  final String? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final bool small;
  final String? tooltip;
  const PillButton(this.label,
      {super.key, this.icon, this.onPressed, this.primary = false, this.danger = false, this.small = false, this.tooltip});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final pad = small ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7) : const EdgeInsets.symmetric(horizontal: 16, vertical: 10);
    final deco = BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      gradient: primary ? N8.primary : null,
      color: primary ? null : (danger ? const Color(0x2EFF453A) : N8.glassStrong),
      border: Border.all(color: primary ? const Color(0x40FFFFFF) : (danger ? const Color(0x73FF453A) : N8.border)),
    );
    Widget b = Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: deco,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onPressed,
            child: Padding(
              padding: pad,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[N8Icon(icon!, size: small ? 15 : 17, color: N8.text), const SizedBox(width: 7)],
                Text(label, style: TextStyle(fontWeight: FontWeight.w600, fontSize: small ? 12.5 : 14)),
              ]),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) b = Tooltip(message: tooltip!, child: b);
    return b;
  }
}

/// Status-Chip.
class Chip8 extends StatelessWidget {
  final String text;
  final Color? color;
  final VoidCallback? onTap;
  final String? icon;
  final String? tooltip;
  const Chip8(this.text, {super.key, this.color, this.onTap, this.icon, this.tooltip});

  @override
  Widget build(BuildContext context) {
    final c = color;
    Widget w = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: c == null ? N8.glass : c.withValues(alpha: 0.2),
            border: Border.all(color: c == null ? N8.border : c.withValues(alpha: 0.5)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[N8Icon(icon!, size: 14, color: c == null ? N8.text : Color.lerp(c, Colors.white, 0.45)), const SizedBox(width: 6)],
            Text(text,
                style: TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 12.5, color: c == null ? N8.text : Color.lerp(c, Colors.white, 0.45))),
          ]),
        ),
      ),
    );
    if (tooltip != null) w = Tooltip(message: tooltip!, child: w);
    return w;
  }
}

/// Hinweisband (Freifunk, Info).
class Banner8 extends StatelessWidget {
  final Widget child;
  final Color color;
  const Banner8({super.key, required this.child, this.color = N8.blue});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: color.withValues(alpha: 0.18),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: DefaultTextStyle.merge(style: const TextStyle(height: 1.45), child: child),
      );
}

class H2 extends StatelessWidget {
  final String text;
  const H2(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700));
}

class Dim extends StatelessWidget {
  final String text;
  final bool small;
  const Dim(this.text, {super.key, this.small = true});
  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(color: N8.dim, fontSize: small ? 12.5 : 14, height: 1.4));
}

/// Text mit Farbverlauf (Überschrift im Kopf, große Zähler).
class GradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Gradient gradient;
  const GradientText(this.text, {super.key, required this.style, required this.gradient});
  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => gradient.createShader(r),
        child: Text(text, style: style),
      );
}

/// Kleine Auswahlliste im Glasstil.
class Select8<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final String? label;
  final double? width;
  const Select8({super.key, required this.value, required this.items, required this.onChanged, this.label, this.width});

  @override
  Widget build(BuildContext context) {
    final has = items.any((e) => e.$1 == value);
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<T>(
        initialValue: has ? value : null,
        isExpanded: true,
        isDense: true,
        dropdownColor: const Color(0xF5121A33),
        borderRadius: BorderRadius.circular(14),
        decoration: InputDecoration(labelText: label),
        items: [for (final (v, t) in items) DropdownMenuItem(value: v, child: Text(t, overflow: TextOverflow.ellipsis))],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}
