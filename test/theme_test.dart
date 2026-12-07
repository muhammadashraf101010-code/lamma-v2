// ============================================================
// لمّة v2 — اختبارات الثيم: قيم ثيم الليل بالحرف + الخط المدمج.
// ============================================================
import 'package:flutter_test/flutter_test.dart';
import 'package:lamma/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ثيم الليل (نفس متغيرات نسخة الويب v2)', () {
    const c = LammaColors.calm;

    test('القيم الأساسية مطابقة لمواصفات أبو وتين', () {
      expect(c.bg, const Color(0xFF101A33));
      expect(c.card, const Color(0xFFF7F3EC));
      expect(c.cardInk, const Color(0xFF1A2233));
      expect(c.gold, const Color(0xFFE3B75C));
      expect(c.goldInk, const Color(0xFF101A33));
      expect(c.muted, const Color(0xFFA9B0C3));
      expect(c.surface, const Color(0xFF1B2740));
      expect(c.line, const Color(0xFF2A3A5C));
      expect(c.goldLow, const Color(0xFFD99A26));
    });

    test('ألوان أشكال الاختيارات الأربعة الليلية الهادية', () {
      expect(c.choiceAccents, const [
        Color(0xFFE3B75C),
        Color(0xFF8FA3C8),
        Color(0xFF9DBE8C),
        Color(0xFFD29AB0),
      ]);
    });

    test('الخط المدمج IBM Plex Sans Arabic هو خط التطبيق كله', () {
      expect(displayFontFamily(), 'IBMPlexSansArabic');
      final theme = buildLammaTheme();
      expect(theme.textTheme.bodyMedium?.fontFamily, 'IBMPlexSansArabic');
      expect(theme.textTheme.displayLarge?.fontFamily, 'IBMPlexSansArabic');
    });
  });
}
