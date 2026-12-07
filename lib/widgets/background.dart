// ============================================================
// لمّة — الخلفية الليلية: نفس طبقات نسخة الويب v2:
// أساس كحلي #101A33 + توهج فانوس ذهبي ناعم من الركن العلوي
// (radial-gradient(120% 65% at 85% 0%, rgba(227,183,92,.18)
// → شفاف 62%)) + توهج سطحي خافت تحت + نجوم صغيرة بتلمع بهدوء.
// رسم واحد بـ CustomPainter فوق اللون الأساسي.
// ============================================================
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class LammaBackground extends StatefulWidget {
  const LammaBackground({super.key});

  @override
  State<LammaBackground> createState() => _LammaBackgroundState();
}

class _LammaBackgroundState extends State<LammaBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // احترام تقليل الحركة زي الويب (prefers-reduced-motion):
    // الخلفية بتترسم ثابتة من غير أي حركة.
    if (MediaQuery.of(context).disableAnimations) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: _BgPainter(_ctrl.value * 16),
          ),
        ),
      ),
    );
  }
}

/// نجمة واحدة: موضع نسبي (0..1) وحجم وشفافية أساسية وطور لمعان —
/// كلها ثابتة من بذرة واحدة عشان النجوم ما تقفزش بين الإطارات.
class _Star {
  const _Star(this.x, this.y, this.radius, this.baseAlpha, this.phase);

  final double x;
  final double y;
  final double radius;
  final double baseAlpha;
  final double phase;
}

/// حقل النجوم: متولّد مرة واحدة بـ Random ببذرة ثابتة.
final List<_Star> _stars = _generateStars();

List<_Star> _generateStars() {
  final rng = Random(20261207);
  return List.generate(130, (_) {
    return _Star(
      rng.nextDouble(),
      rng.nextDouble(),
      0.6 + rng.nextDouble() * 0.9, // نصف قطر 0.6..1.5 (قطر 1..3px تقريبًا)
      0.25 + rng.nextDouble() * 0.25, // شفافية 0.25..0.5
      rng.nextDouble() * 2 * pi,
    );
  });
}

class _BgPainter extends CustomPainter {
  _BgPainter(this.t);

  /// الزمن بالثواني (0..16 بيلف).
  final double t;

  void _disc(
    Canvas canvas,
    Offset center,
    double radius,
    Color color, {
    double stop = 0.62,
  }) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
        stops: [0, stop],
      ).createShader(rect);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const calm = LammaColors.calm;
    // اللون الأساسي --bg
    canvas.drawRect(Offset.zero & size, Paint()..color = calm.bg);

    // ---- توهج الفانوس الذهبي من الركن العلوي (85%, 0) ----
    // زي الويب: ذهبي بشفافية 0.18 بيختفي عند 62%.
    final diag = sqrt(w * w + h * h);
    _disc(
      canvas,
      Offset(w * 0.85, 0),
      diag * 0.62,
      calm.gold.withValues(alpha: 0.18),
      stop: 0.62,
    );

    // ---- توهج سطحي خافت من تحت ----
    _disc(
      canvas,
      Offset(w * 0.15, h * 1.05),
      diag * 0.55,
      calm.surface2.withValues(alpha: 0.35),
      stop: 0.7,
    );

    // ---- النجوم: نقط بيضاء صغيرة بتلمع ببطء (من غير وميض حاد) ----
    final starPaint = Paint();
    for (final s in _stars) {
      // تذبذب هادي على مدى دورة الـ16 ثانية: الشفافية بين 70% و100%
      // من قيمتها الأساسية، وكل نجمة بطور مختلف.
      final twinkle = 0.85 + 0.15 * sin(t * 2 * pi / 16 + s.phase);
      starPaint.color = Colors.white.withValues(
        alpha: (s.baseAlpha * twinkle).clamp(0, 1).toDouble(),
      );
      canvas.drawCircle(Offset(s.x * w, s.y * h), s.radius, starPaint);
    }
  }

  @override
  bool shouldRepaint(_BgPainter oldDelegate) => oldDelegate.t != t;
}
