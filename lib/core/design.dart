import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../app/wallet_state.dart';

abstract final class Ink {
  static const paper = Color(0xfff6f5ef);
  static const dark = Color(0xff1b2d26);
  static const quiet = Color(0xff57675f);
  static const green = Color(0xff245641);
  static const line = Color(0xffe4e5dc);
  static const lime = Color(0xffdceda7);
  static const inset = 22.0;
  static const brand = [
    (Color(0xff19392f), Color(0xff315947), Color(0xffdceda7)),
    (Color(0xff523950), Color(0xff775370), Color(0xfff7d8e9)),
    (Color(0xff293c63), Color(0xff465e91), Color(0xffdce6ff)),
    (Color(0xff56402c), Color(0xff785b3e), Color(0xffffe3b7)),
    (Color(0xff643e33), Color(0xff8b5548), Color(0xffffdfcf)),
    (Color(0xff343d36), Color(0xff4c6250), Color(0xffe6edcf)),
  ];

  static ThemeData get theme {
    final scheme = ColorScheme.fromSeed(seedColor: green, surface: paper);
    return ThemeData(
      colorScheme: scheme.copyWith(primary: green, onSurface: dark),
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: dark,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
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
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 35,
          letterSpacing: -1.6,
          height: 1.1,
          color: Ink.dark,
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 9),
        Text(subtitle!, style: const TextStyle(color: Ink.quiet, fontSize: 15)),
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
            child: child,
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
    final center = Offset(
      size.width * .91,
      size.height * (.60 + (variant % 3) * .09),
    );
    for (var line = 0; line < 11; line++) {
      final path = Path();
      final radius = size.shortestSide * (.23 + line * .065);
      for (var point = 0; point <= 96; point++) {
        final angle = point * math.pi / 48;
        final wave =
            radius *
            (1 +
                .14 * math.sin(3 * angle + variant) +
                .08 * math.cos(5 * angle));
        final x = center.dx + math.cos(angle) * wave * 1.1;
        final y = center.dy + math.sin(angle) * wave;
        point == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path..close(), paint);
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
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Ink.line),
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
