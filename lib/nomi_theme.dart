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
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        color: ink,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Inter',
        color: scheme.onSurfaceVariant,
        fontSize: 13,
        height: 1.45,
      ),
    ),
    dividerTheme: DividerThemeData(color: ink.withAlpha(32)),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? surface : const Color(0xfff4f1ff),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? surface : const Color(0xffeeecf9),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Colors.white.withAlpha(dark ? 16 : 165),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: Colors.white70),
        borderRadius: BorderRadius.circular(20),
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
          dark ? const Color(0xff423d86) : const Color(0xfff3efff),
          glow(
            Alignment.bottomRight,
            dark ? const Color(0xff653747) : const Color(0xffffdfd1),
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
            scheme.surface.withAlpha(solid ? 255 : 185),
            scheme.surface.withAlpha(solid ? 255 : 93),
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
    final reduced = !motionEnabled || MediaQuery.disableAnimationsOf(context);
    // Two coordinates encode the first two expansion weights. The third
    // always receives the remainder, even when a transition is interrupted.
    final target = Offset(
      current == NomiTab.home ? 1 : 0,
      current == NomiTab.savings ? 1 : 0,
    );
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.all(NomiSpace.md),
      child: Center(
        heightFactor: 1,
        child: Container(
          width: 278,
          padding: const EdgeInsets.all(6),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surface.withAlpha(110),
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: Colors.white54),
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final extra = (box.maxWidth - 172).clamp(0.0, 100.0);
              return TweenAnimationBuilder<Offset>(
                tween: Tween(end: target),
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 240),
                curve: Curves.easeInOutCubic,
                builder: (context, v, _) {
                  Widget item(NomiTab tab, double weight) {
                    final selected = tab == current;
                    final label = labels[tab.index];
                    final color = Color.lerp(
                      scheme.onSurface,
                      scheme.onPrimary,
                      weight,
                    )!;
                    return Semantics(
                      selected: selected,
                      button: true,
                      label: label,
                      excludeSemantics: true,
                      onTap: () => onSelect(tab),
                      child: Tooltip(
                        message: label,
                        child: Material(
                          shape: const StadiumBorder(),
                          clipBehavior: Clip.antiAlias,
                          animationDuration: Duration.zero,
                          color: Color.lerp(
                            scheme.surface,
                            scheme.primary,
                            weight,
                          ),
                          child: InkWell(
                            onTap: () => onSelect(tab),
                            child: SizedBox(
                              height: 52,
                              width: 52 + extra * weight,
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 52,
                                    child: Icon(
                                      glyphs[tab.index],
                                      color: color,
                                    ),
                                  ),
                                  if (weight > 0)
                                    Expanded(
                                      child: Opacity(
                                        opacity: weight,
                                        child: ClipRect(
                                          child: OverflowBox(
                                            alignment: Alignment.centerLeft,
                                            minWidth: extra,
                                            maxWidth: extra,
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                right: 14,
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  label,
                                                  style: TextStyle(
                                                    color: color,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        item(NomiTab.home, v.dx),
                        const SizedBox(width: NomiSpace.sm),
                        item(NomiTab.savings, v.dy),
                        const SizedBox(width: NomiSpace.sm),
                        item(NomiTab.menu, (1 - v.dx - v.dy).clamp(0.0, 1.0)),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

abstract final class NomiSpace {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0;
}

abstract final class NomiType {
  static const title = TextStyle(
    fontFamily: 'Manrope',
    fontWeight: FontWeight.w600,
    letterSpacing: -.55,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const subtitle = TextStyle(fontWeight: FontWeight.w600, fontSize: 16);
  static const body = TextStyle(fontSize: 15, height: 1.4);
  static const caption = TextStyle(fontSize: 13, height: 1.4);
  static const amount = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
