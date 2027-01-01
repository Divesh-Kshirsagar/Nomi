import 'dart:ui' show ImageFilter, FontFeature;

import 'package:material_ui/material_ui.dart';

ThemeData nomiTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final ink = dark ? const Color(0xfffaf9ff) : const Color(0xff101014);
  final surface = dark ? const Color(0xff222141) : Colors.white;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff6858cc),
        brightness: brightness,
      ).copyWith(
        surface: surface,
        onSurface: ink,
        primary: dark ? const Color(0xffc5bbff) : const Color(0xff101014),
        onPrimary: dark ? const Color(0xff101014) : Colors.white,
        onSurfaceVariant: dark
            ? const Color(0xffdfdcfa)
            : const Color(0xff514e62),
      );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Inter',
  );
  return base.copyWith(
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? surface : const Color(0xffeeecf9),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Colors.white.withAlpha(dark ? 16 : 94),
      enabledBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: Colors.white70),
        borderRadius: BorderRadius.circular(24),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: dark ? scheme.primary : const Color(0xff725f84),
      linearTrackColor: Colors.white54,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: const StadiumBorder(),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
    ),
    scaffoldBackgroundColor: dark
        ? const Color(0xff0b0b24)
        : const Color(0xffd3d0eb),
    textTheme: base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          headlineLarge: TextStyle(
            color: ink,
            fontWeight: FontWeight.w500,
            fontSize: 32,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
  );
}

/// Wrap the scaffold body once. Keep light sources stationary during scrolling.
class AmbientCanvas extends StatelessWidget {
  const AmbientCanvas({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    Widget glow(Alignment center, Color tint, Widget content) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          radius: 1.05,
          colors: [tint, tint.withAlpha(0)],
        ),
      ),
      child: content,
    );
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: SizedBox.expand(
        child: glow(
          Alignment.topLeft,
          dark ? const Color(0xff423d86) : const Color(0xffe1def6),
          glow(
            Alignment.bottomRight,
            dark ? const Color(0xff653747) : const Color(0xffd9cde6),
            Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.opaque = false,
    this.radius = 30,
  });
  final Widget child;
  final bool opaque;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final solid = opaque || MediaQuery.highContrastOf(context);
    final corners = BorderRadius.circular(radius);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        border: Border.all(
          color: Colors.white.withAlpha(
            scheme.brightness == Brightness.light ? 185 : 75,
          ),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.surface.withAlpha(solid ? 255 : 125),
            scheme.surface.withAlpha(solid ? 255 : 72),
          ],
        ),
      ),
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    );
    return ClipRRect(
      borderRadius: corners,
      child: solid
          ? panel
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: panel,
            ),
    );
  }
}

enum NomiTab { home, savings, menu }

class NomiDock extends StatelessWidget {
  const NomiDock({
    super.key,
    required this.current,
    this.motionEnabled = true,
    required this.onSelect,
    this.labels = const ['Home', 'Savings', 'Menu'],
  }) : assert(labels.length == 3);
  final NomiTab current;
  final bool motionEnabled;
  final ValueChanged<NomiTab> onSelect;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const glyphs = [
      Icons.home_outlined,
      Icons.grid_view_rounded,
      Icons.menu_rounded,
    ];
    Widget item(NomiTab tab) {
      final active = tab == current;
      final label = labels[tab.index];
      final icon = Icon(glyphs[tab.index]);
      final reduced = !motionEnabled || MediaQuery.disableAnimationsOf(context);
      return Semantics(
        selected: active,
        child: AnimatedSize(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          child: active
              ? FilledButton.icon(
                  onPressed: () => onSelect(tab),
                  icon: icon,
                  label: Text(label),
                )
              : IconButton.filled(
                  tooltip: label,
                  onPressed: () => onSelect(tab),
                  icon: icon,
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surface,
                    foregroundColor: scheme.onSurface,
                    minimumSize: const Size.square(52),
                  ),
                ),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.all(12),
      child: Center(
        heightFactor: 1,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: NomiTab.values.map(item).toList(),
        ),
      ),
    );
  }
}
