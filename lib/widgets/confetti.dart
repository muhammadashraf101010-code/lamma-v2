// ============================================================
// لمّة — كونفيتي دهبي خفيف مرسوم بـ CustomPainter
// بينفجر على المنصة: جزيئات ذهبية وكريمية وخضراء هادية بتقع
// بجاذبية ودوران، وبتختفي تدريجيًا. مفيش أي مكتبات خارجية.
// ============================================================
import 'dart:math';

import 'package:material_ui/material_ui.dart';

class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({super.key, required this.burst});

  /// كل ما الرقم يزيد، انفجار جديد.
  final int burst;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _Particle {
  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotation,
    required this.spin,
    required this.round,
  });

  double x, y, vx, vy, rotation;
  final double size;
  final Color color;
  final double spin;
  final bool round;
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final List<_Particle> _particles = [];
  final Random _rng = Random();
  Size _size = Size.zero;

  static const _colors = [
    Color(0xFFC9A35C), // ذهبي شمبين
    Color(0xFFE8CF9A), // ذهبي فاتح
    Color(0xFFF1E6D2), // كريمي
    Color(0xFF5E9184), // أخضر هادي
    Color(0xFFBE9A44), // خردلي مطفي
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2900),
    )..addListener(_tick);
  }

  @override
  void didUpdateWidget(ConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.burst != oldWidget.burst && widget.burst > 0) {
      _spawn();
    }
  }

  void _spawn() {
    if (_size == Size.zero) return;
    _particles.clear();
    for (var i = 0; i < 130; i++) {
      final angle = -pi / 2 + (_rng.nextDouble() - 0.5) * 1.5;
      final speed = 260 + _rng.nextDouble() * 420;
      _particles.add(
        _Particle(
          x: _size.width / 2 + (_rng.nextDouble() - 0.5) * _size.width * 0.5,
          y: _size.height * 0.28,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed,
          size: 5 + _rng.nextDouble() * 6,
          color: _colors[_rng.nextInt(_colors.length)],
          rotation: _rng.nextDouble() * pi,
          spin: (_rng.nextDouble() - 0.5) * 9,
          round: _rng.nextBool(),
        ),
      );
    }
    _ctrl.forward(from: 0);
  }

  void _tick() {
    if (_particles.isEmpty) return;
    const dt = 1 / 60;
    for (final p in _particles) {
      p.vy += 620 * dt;
      p.vx *= 0.992;
      p.vy *= 0.995;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rotation += p.spin * dt;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          _size = Size(constraints.maxWidth, constraints.maxHeight);
          if (_particles.isEmpty) return const SizedBox.expand();
          final fade = 1.0 - max(0.0, (_ctrl.value - 0.62) / 0.38);
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(_particles, fade.clamp(0.0, 1.0)),
          );
        },
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.opacity);

  final List<_Particle> particles;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      paint.color = p.color.withValues(alpha: opacity);
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rotation);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.62,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => true;
}
