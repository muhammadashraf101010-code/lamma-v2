// ============================================================
// لمّة v2 — اختبار واجهة الشاشة الرئيسية: الصورة والأزرار
// التلاتة، والتنقل الداخلي (إنشاء غرفة بخطوة رجوع واحدة).
// ============================================================
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamma/data/banks.dart';
import 'package:lamma/game/controller.dart';
import 'package:lamma/screens/home_screen.dart';
import 'package:lamma/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('الرئيسية: صورة العيلة + ٣ أزرار، والإنشاء خطوة والرجوع خطوة', (
    tester,
  ) async {
    final c = GameController(rng: Random(1));
    c.banks = const QuestionBanks(mcq: [], mostLikely: [], dilemmas: []);
    c.banksReady = true;
    await tester.pumpWidget(
      MaterialApp(theme: buildLammaTheme(), home: HomeScreen(controller: c)),
    );
    await tester.pump();

    // العرض الرئيسي: الأزرار التلاتة بس
    expect(find.textContaining('إنشاء غرفة'), findsWidgets);
    expect(find.textContaining('انضمام لغرفة'), findsWidgets);
    expect(find.textContaining('العب لوحدك'), findsWidgets);
    expect(find.byType(Image), findsWidgets); // صورة العيلة

    // إنشاء غرفة: شاشة إعداد فيها الكود الجاهز وإعدادات اللعبة
    await tester.tap(find.textContaining('إنشاء غرفة').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('افتح الغرفة وادخل'), findsWidgets);
    expect(find.textContaining('كود جديد'), findsWidgets);
    expect(find.textContaining('مستوى الأسئلة'), findsWidgets);
    // خيارات عدد الجولات 10/15/20 ووقت السؤال موجودة
    expect(find.text('10'), findsWidgets);
    expect(find.text('15'), findsWidgets);
    expect(find.text('20'), findsWidgets);

    // الرجوع خطوة واحدة: بيرجع للعرض الرئيسي (مش بيخرج)
    expect(c.backInterceptor?.call(), isTrue);
    await tester.pumpAndSettle();
    expect(find.textContaining('انضمام لغرفة'), findsWidgets);
    // وفي العرض الرئيسي مفيش خطوة لورا تاني
    expect(c.backInterceptor?.call(), isFalse);
    c.dispose();
  });
}
