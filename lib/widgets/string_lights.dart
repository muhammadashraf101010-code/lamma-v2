// ============================================================
// لمّة — لمبات دافية بتلمع بهدوء فوق الشاشات (لمسة حية خفيفة)
// رسم خفيف بـ CustomPainter من غير أي صور أو أصول خارجية.
// ============================================================
import 'dart:math';

import 'package:material_ui/material_ui.dart';

class StringLights extends StatefulWidget {
  const StringLights({super.key, this.height = 46});

  final double height;

  @override
  State<StringLights> createState() => _StringLightsState();
}

class _StringLightsState extends State<StringLights>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) =>
              CustomPaint(painter: _LightsPainter(_ctrl.value * 2 * pi)),
        ),
      ),
    );
  }
}

class _LightsPainter extends CustomPainter {
  _LightsPainter(this.phase);

  final double phase;

  // نفس درجات لمبات الويب بالحرف (hues في buildLivingBg).
  static const _bulbColors = [
    Color(0xFFF0DCAE),
    Color(0xFFE8C184),
    Color(0xFFF5EAD0),
    Color(0xFFDFAE62),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // عدد اللمبات زي الويب: clamp(width/64, 9, 16)
    final n = max(9, min(16, (size.width / 64).floor()));
    // السلك: خط رفيع steel ناعم rgba(169,176,195,0.35) عشان يبان
    // فوق الخلفية الكحلية الليلية (الغامق القديم كان بيختفي عليها).
    final wire = Paint()
      ..color = const Color(0xFFA9B0C3).withValues(alpha: 0.35)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < n; i++) {
      // نزول اللمبة زي الويب: 6 + (i%3)*7 + عشوائي لحد 5 (ثابت هنا)
      final drop = 6.0 + (i % 3) * 7.0 + ((i * 29) % 5);
      // تأرجح أفقي خفيف ±2.5px زي swayX في الويب.
      final sway = 2.5 * sin(phase * 1.85 + i * 1.3);
      final x = (i + 0.5) * (size.width / n) + sway;
      canvas.drawLine(Offset(x, 0), Offset(x, drop), wire);

      // وميض الويب: opacity 0.5 → 0.85
      final twinkle01 = 0.5 + 0.5 * sin(phase * 2.4 + i * 1.7);
      final color = _bulbColors[i % _bulbColors.length];
      final center = Offset(x, drop + 4.5);
      // توهج اللمبة: 0 0 7px 2px + 0 0 16px rgba(240,200,120,0.13)
      final glow = Paint()
        ..color = color.withValues(alpha: 0.10 + 0.12 * twinkle01)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(center, 13, glow);
      final bulb = Paint()
        ..color = color.withValues(alpha: 0.5 + 0.35 * twinkle01);
      canvas.drawCircle(center, 4.5, bulb); // قطر 9px زي الويب
    }
  }

  @override
  bool shouldRepaint(_LightsPainter oldDelegate) => oldDelegate.phase != phase;
}
