// ============================================================
// لمّة — عناصر واجهة مشتركة: أفاتار، عدّاد نقط متحرك، تقليب 3D
// ============================================================
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// كرة الأفاتار: لون اللاعب + رمزه (نفس شكل نسخة الويب).
class AvatarBall extends StatelessWidget {
  const AvatarBall({
    super.key,
    required this.emoji,
    required this.colorHex,
    this.size = 44,
    this.ring = false,
  });

  final String emoji;
  final String colorHex;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: hexColor(colorHex),
        // إطار الويب: أبيض شفاف 3px (2px للأحجام الصغيرة)،
        // أو دهبي للحلقة المميزة (فائز/الأول).
        border: ring
            ? Border.all(color: c.gold, width: 2.4)
            : Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: size >= 48 ? 3 : 2,
              ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: TextStyle(fontSize: size * 0.52)),
    );
  }
}

/// رقم بيعدّ تصاعديًا من قيمته اللي فاتت (نفس عدّ الويب 650ms).
class CountUpText extends StatefulWidget {
  const CountUpText({
    super.key,
    required this.value,
    this.style,
    this.duration = const Duration(milliseconds: 650),
  });

  final int value;
  final TextStyle? style;
  final Duration duration;

  @override
  State<CountUpText> createState() => _CountUpTextState();
}

class _CountUpTextState extends State<CountUpText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  int _from = 0;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _shown = widget.value;
    _from = widget.value;
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..addListener(() {
        final k = Curves.easeOutCubic.transform(_ctrl.value);
        setState(() {
          _shown = (_from + (widget.value - _from) * k).round();
        });
      });
  }

  @override
  void didUpdateWidget(CountUpText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _from = _shown;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text('$_shown', style: widget.style);
}

/// عنصر بيظهر بتقليبة 3D خفيفة (لكشف الإجابة الصح).
class FlipIn extends StatefulWidget {
  const FlipIn({super.key, required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<FlipIn> createState() => _FlipInState();
}

class _FlipInState extends State<FlipIn> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    Future<void>.delayed(widget.delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_ctrl.value);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY((1 - t) * pi / 2),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// شارة ستريك: نار ×N لما اللاعب يجاوب صح 3 مرات ورا بعض أو أكتر.
class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key, required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    if (streak < 3) return const SizedBox.shrink();
    // قيم شارة الستريك في الويب (.streak) بالحرف.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF0AA5A).withValues(alpha: 0.10),
        border: Border.all(
          color: const Color(0xFFF0AA5A).withValues(alpha: 0.32),
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '🔥×$streak',
        style: const TextStyle(
          color: Color(0xFFEEBD7F),
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// أنواع أزرار التدرج (نفس عائلات أزرار الويب).
enum GradientButtonKind { gold, teal, danger, ghost }

/// زرار بتدرّج وظل زي أزرار الويب (.btn-gold / .btn-primary /
/// .btn-danger / .btn-ghost): radius 18 (والـxl ‏20)، ارتفاع 54
/// (والـxl ‏62)، خط عريض 700، والمعطّل باهت 0.45 زي الويب.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.kind = GradientButtonKind.gold,
    this.minHeight = 54,
    this.fontSize = 17,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final GradientButtonKind kind;
  final double minHeight;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    final (gradient, fg, shadow) = switch (kind) {
      GradientButtonKind.gold => (
        goldGradient,
        c.goldInk,
        BoxShadow(
          color: const Color(0xFFB08D4F).withValues(alpha: 0.22),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ),
      GradientButtonKind.teal => (
        tealGradient,
        Colors.white,
        BoxShadow(
          color: const Color(0xFF1E5A4E).withValues(alpha: 0.28),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ),
      GradientButtonKind.danger => (
        dangerGradient,
        Colors.white,
        BoxShadow(
          color: const Color(0xFF9C4A28).withValues(alpha: 0.25),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ),
      GradientButtonKind.ghost => (null, c.fg, null),
    };
    final radius = BorderRadius.circular(minHeight >= 60 ? 20 : 18);
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        decoration: BoxDecoration(
          gradient: gradient,
          color: gradient == null ? c.surface : null,
          borderRadius: radius,
          border: gradient == null ? Border.all(color: c.line) : null,
          boxShadow: shadow == null ? null : [shadow],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: DefaultTextStyle(
                style: TextStyle(
                  color: fg,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  fontFamily: displayFontFamily(), // أزرار الويب بخط العناوين
                ),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
