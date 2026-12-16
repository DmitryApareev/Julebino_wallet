import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../app/wallet_state.dart';

abstract final class Ink {
  static const paper = Color(0xfff1f4fa);
  static const dark = Color(0xff2b292a);
  static const quiet = Color(0xff655f64);
  static const green = Color(0xff283c60);
  static const line = Color(0xffe4e5dc);
  static const lime = Color(0xffdce6fa);
  static const inset = 22.0;
  static const brand = [
    (Color(0xff152036), Color(0xff304464), Color(0xffe6dce7)),
    (Color(0xff203d34), Color(0xff496551), Color(0xffd6ead7)),
    (Color(0xff343b48), Color(0xff555e6d), Color(0xffdce6ff)),
    (Color(0xff4b4139), Color(0xff665952), Color(0xffffe3b7)),
    (Color(0xff4f3e3a), Color(0xff6a5550), Color(0xffffdfcf)),
    (Color(0xff343d36), Color(0xff4c6250), Color(0xffe6edcf)),
  ];

  static ThemeData get theme => _theme(Brightness.light);
  static ThemeData get darkTheme => _theme(Brightness.dark);
  static ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: green,
      brightness: brightness,
      surface: brightness == Brightness.dark ? const Color(0xff19181b) : paper,
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
      ),
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 35,
          letterSpacing: -1.6,
          height: 1.1,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 9),
        Text(
          subtitle!,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 15,
          ),
        ),
      ],
    ],
  );
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(
        radius: 17,
        backgroundColor: Ink.lime,
        child: Icon(Icons.location_on_outlined, size: 20, color: Ink.dark),
      ),
      SizedBox(width: 8),
      Flexible(
        child: Text(
          'Карта Жулебино',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ),
    ],
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark(this.business, {super.key, this.size = 39});
  final Business business;
  final double size;
  @override
  Widget build(BuildContext context) {
    final (base, _, accent) = Ink.brand[business.palette % Ink.brand.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(size * .3),
      ),
      child: Padding(
        padding: EdgeInsets.all(size * .14),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            business.mark,
            style: TextStyle(
              color: base,
              fontWeight: FontWeight.w900,
              fontSize: size * .46,
            ),
          ),
        ),
      ),
    );
  }
}

class PassArt extends StatelessWidget {
  const PassArt(
    this.business, {
    super.key,
    required this.child,
    this.decorative = false,
  });
  final Business business;
  final Widget child;
  final bool decorative;
  @override
  Widget build(BuildContext context) {
    final (base, middle, accent) =
        Ink.brand[business.palette % Ink.brand.length];
    final strip = const {'dvor': -1.0, 'myata': 0.0, 'forma': 1.0}[business.id];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(27),
        boxShadow: decorative
            ? []
            : [
                BoxShadow(
                  color: base.withValues(alpha: .22),
                  blurRadius: 20,
                  offset: const Offset(0, 9),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [base, middle],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: CustomPaint(
            painter: _ContourPainter(accent, business.palette),
            child: (business.cover == null && strip == null) || decorative
                ? child
                : Stack(
                    fit: StackFit.passthrough,
                    children: [
                      Positioned.fill(
                        child: strip != null
                            ? FittedBox(
                                fit: BoxFit.cover,
                                alignment: const Alignment(.76, 0),
                                clipBehavior: Clip.hardEdge,
                                child: SizedBox(
                                  width: 1536,
                                  height: 336,
                                  child: ClipRect(
                                    child: OverflowBox(
                                      alignment: Alignment(0, strip),
                                      minHeight: 1024,
                                      maxHeight: 1024,
                                      child: Image.asset(
                                        'assets/demo.png',
                                        excludeFromSemantics: true,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : Image.network(
                                business.cover!,
                                cacheWidth: 1080,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                base,
                                base.withValues(alpha: .9),
                                base.withValues(alpha: .20),
                              ],
                              stops: const [0, .28, 1],
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _ContourPainter(accent, business.palette),
                        ),
                      ),
                      child,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _ContourPainter extends CustomPainter {
  const _ContourPainter(this.color, this.variant);
  final Color color;
  final int variant;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .21)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 14; i++) {
      final t = i / 13;
      final w = size.width, h = size.height;
      final path = Path()
        ..moveTo(0, h * (.45 + t * .28))
        ..cubicTo(
          w * .44,
          h * (.2 + t * .8),
          w * .52,
          h * (1.08 - t * .86),
          w,
          h * (.18 + t * .13),
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_ContourPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.variant != variant;
}

class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class AppError extends StatelessWidget {
  const AppError(this.message, this.retry, {super.key});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, color: Ink.quiet),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          TextButton(onPressed: retry, child: const Text('Повторить')),
        ],
      ),
    ),
  );
}

Future<void> runAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(WalletState.message(error))));
  }
}
