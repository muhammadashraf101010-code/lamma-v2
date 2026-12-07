// ============================================================
// لمّة — الثيم الليلي: نفس قيم نسخة الويب v2 بالحرف (style.css :root)
// خلفية كحلية عميقة #101A33، كروت كريمية #F7F3EC، وذهبي #E3B75C —
// ليلة عيلة هادية بتنجوم خفيفة وتوهج فانوس، من غير ألوان صارخة
// ولا أحمر/بنفسجي عالي، ومفيش أي رموز رمضانية في الهوية الأساسية:
// تنفع طول السنة. الخط مضمّن في التطبيق نفسه (bundled)
// 'IBMPlexSansArabic' — مفيش أي جلب خطوط من الشبكة وقت التشغيل.
// ============================================================
import 'package:material_ui/material_ui.dart';

/// اسم عيلة الخط المضمّنة — الاسم الوحيد المستخدم في كل التطبيق.
const String lammaFontFamily = 'IBMPlexSansArabic';

class LammaColors extends ThemeExtension<LammaColors> {
  const LammaColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.fg,
    required this.muted,
    required this.gold,
    required this.goldDeep,
    required this.goldInk,
    required this.teal,
    required this.ok,
    required this.bad,
    required this.card,
    required this.cardInk,
    required this.cardSoft,
    required this.cardLine,
    required this.goldLow,
    required this.good,
    required this.choiceColors,
    required this.choiceGradientEnds,
    required this.choiceAccents,
  });

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color line;
  final Color fg;
  final Color muted;
  final Color gold;
  final Color goldDeep;
  final Color goldInk;
  final Color teal;
  final Color ok;
  final Color bad;

  /// لون الكارت الكريمي الفاتح (أسطح فاتحة فوق الخلفية الليلية).
  final Color card;

  /// لون النص الأساسي فوق الكروت الكريمية.
  final Color cardInk;

  /// لون نص ثانوي/ناعم فوق الكروت الكريمية.
  final Color cardSoft;

  /// لون حدود الكروت الكريمية.
  final Color cardLine;

  /// ذهبي منخفض التشبع لعناصر هادية.
  final Color goldLow;

  /// أخضر النجاح العميق (نصوص/أيقونات فوق أسطح فاتحة).
  final Color good;

  final List<Color> choiceColors;

  /// نهايات تدرّجات بلاطات الاختيارات (بداياتها في [choiceColors]).
  final List<Color> choiceGradientEnds;

  /// ألوان تمييز بلاطات الاختيارات الأربعة (حدود/أيقونات/لمسات).
  final List<Color> choiceAccents;

  static const calm = LammaColors(
    bg: Color(0xFF101A33), // --bg
    surface: Color(0xFF1B2740), // --surface
    surface2: Color(0xFF243354), // --surface-2
    line: Color(0xFF2A3A5C), // --line
    fg: Color(0xFFF7F3EC), // --text
    muted: Color(0xFFA9B0C3), // --muted
    gold: Color(0xFFE3B75C), // --gold
    goldDeep: Color(0xFF9A7418), // --gold-2
    goldInk: Color(0xFF101A33), // نص زرار الدهب
    teal: Color(0xFF8FA3C8), // steel — لون تمييز معاد توظيفه
    ok: Color(0xFF9DBE8C), // --green
    bad: Color(0xFFF2A58F), // --red
    card: Color(0xFFF7F3EC), // --card
    cardInk: Color(0xFF1A2233), // --card-ink
    cardSoft: Color(0xFF55617A), // --card-soft
    cardLine: Color(0xFFDDD3BA), // --card-line
    goldLow: Color(0xFFD99A26), // --gold-low
    good: Color(0xFF4F772D), // --good
    choiceColors: [
      Color(0xFF26365A), // c0 بداية تدرج كحلي هادي
      Color(0xFF22344F), // c1 بداية
      Color(0xFF263A4A), // c2 بداية
      Color(0xFF332A44), // c3 بداية
    ],
    choiceGradientEnds: [
      Color(0xFF1B2740), // c0 نهاية = surface
      Color(0xFF1B2740), // c1 نهاية
      Color(0xFF1B2740), // c2 نهاية
      Color(0xFF1B2740), // c3 نهاية
    ],
    choiceAccents: [
      Color(0xFFE3B75C), // c0 ذهبي
      Color(0xFF8FA3C8), // c1 steel
      Color(0xFF9DBE8C), // c2 أخضر هادي
      Color(0xFFD29AB0), // c3 وردي هادي
    ],
  );

  @override
  LammaColors copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? line,
    Color? fg,
    Color? muted,
    Color? gold,
    Color? goldDeep,
    Color? goldInk,
    Color? teal,
    Color? ok,
    Color? bad,
    Color? card,
    Color? cardInk,
    Color? cardSoft,
    Color? cardLine,
    Color? goldLow,
    Color? good,
    List<Color>? choiceColors,
    List<Color>? choiceGradientEnds,
    List<Color>? choiceAccents,
  }) {
    return LammaColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      line: line ?? this.line,
      fg: fg ?? this.fg,
      muted: muted ?? this.muted,
      gold: gold ?? this.gold,
      goldDeep: goldDeep ?? this.goldDeep,
      goldInk: goldInk ?? this.goldInk,
      teal: teal ?? this.teal,
      ok: ok ?? this.ok,
      bad: bad ?? this.bad,
      card: card ?? this.card,
      cardInk: cardInk ?? this.cardInk,
      cardSoft: cardSoft ?? this.cardSoft,
      cardLine: cardLine ?? this.cardLine,
      goldLow: goldLow ?? this.goldLow,
      good: good ?? this.good,
      choiceColors: choiceColors ?? this.choiceColors,
      choiceGradientEnds: choiceGradientEnds ?? this.choiceGradientEnds,
      choiceAccents: choiceAccents ?? this.choiceAccents,
    );
  }

  @override
  LammaColors lerp(LammaColors? other, double t) {
    if (other == null) return this;
    List<Color> lerpList(List<Color> a, List<Color> b) => [
      for (var i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!,
    ];
    return LammaColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      line: Color.lerp(line, other.line, t)!,
      fg: Color.lerp(fg, other.fg, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldDeep: Color.lerp(goldDeep, other.goldDeep, t)!,
      goldInk: Color.lerp(goldInk, other.goldInk, t)!,
      teal: Color.lerp(teal, other.teal, t)!,
      ok: Color.lerp(ok, other.ok, t)!,
      bad: Color.lerp(bad, other.bad, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardInk: Color.lerp(cardInk, other.cardInk, t)!,
      cardSoft: Color.lerp(cardSoft, other.cardSoft, t)!,
      cardLine: Color.lerp(cardLine, other.cardLine, t)!,
      goldLow: Color.lerp(goldLow, other.goldLow, t)!,
      good: Color.lerp(good, other.good, t)!,
      choiceColors: lerpList(choiceColors, other.choiceColors),
      choiceGradientEnds: lerpList(choiceGradientEnds, other.choiceGradientEnds),
      choiceAccents: lerpList(choiceAccents, other.choiceAccents),
    );
  }
}

/// تدرّج بلاطة اختيار برقمها (اتجاه مائل لتحت يمين شوية).
LinearGradient choiceGradient(LammaColors c, int index) {
  final i = index % c.choiceColors.length;
  return LinearGradient(
    begin: const Alignment(-0.45, -1),
    end: const Alignment(0.45, 1),
    colors: [c.choiceColors[i], c.choiceGradientEnds[i]],
  );
}

/// تدرّج زرار الدهب الأساسي: linear-gradient(135deg, #f0cd7e, gold).
const goldGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFF0CD7E), Color(0xFFE3B75C)],
);

/// تدرّج الزرار الثانوي (steel): linear-gradient(135deg, #8fa3c8, #5f7ca6).
const tealGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF8FA3C8), Color(0xFF5F7CA6)],
);

/// تدرّج زرار الخطر: linear-gradient(135deg, #a9604c, #7e4636).
const dangerGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFA9604C), Color(0xFF7E4636)],
);

/// تدرّج اسم اللعبة: linear-gradient(120deg, cream, gold, gold-2).
const logoGradient = LinearGradient(
  begin: Alignment(-1, -0.3),
  end: Alignment(1, 0.3),
  colors: [Color(0xFFF7F3EC), Color(0xFFE3B75C), Color(0xFF9A7418)],
  stops: [0.2, 0.55, 0.85],
);

/// تدرّجات درجات المنصة (180deg من فوق لتحت).
const podiumGradients = <int, LinearGradient>{
  1: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF0CD7E), Color(0xFFE3B75C)],
  ),
  2: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFDDE3EC), Color(0xFF9AA7BC)],
  ),
  3: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFD9AE7C), Color(0xFFB0824F)],
  ),
};

extension LammaThemeX on BuildContext {
  LammaColors get lamma =>
      Theme.of(this).extension<LammaColors>() ?? LammaColors.calm;
}

/// اسم عيلة خط العناوين — الخط المضمّن نفسه، للعناصر اللي بتحتاج
/// الخط بره الثيم (أزرار الويب الشكل في widgets/common.dart).
String displayFontFamily() => lammaFontFamily;

ThemeData buildLammaTheme() {
  const c = LammaColors.calm;
  final scheme = ColorScheme.dark(
    primary: c.gold,
    onPrimary: c.goldInk,
    secondary: c.teal,
    onSecondary: c.fg,
    surface: c.surface,
    onSurface: c.fg,
    error: c.bad,
    onError: c.fg,
  );
  // الخط المضمّن IBMPlexSansArabic في كل النصوص: عناوين w800/w700
  // ونصوص عادية w400 (وSemiBold ‏w600 متاح وبيتستخدم في العناوين
  // الفرعية والليبلات زي قبل كده). مفيش أي خطوط شبكية.
  TextStyle base(double size, FontWeight w, {double height = 1.5}) {
    return TextStyle(
      fontFamily: lammaFontFamily,
      fontSize: size,
      fontWeight: w,
      color: c.fg,
      height: height,
    );
  }

  final textTheme = TextTheme(
    displayLarge: base(34, FontWeight.w800, height: 1.25),
    displayMedium: base(28, FontWeight.w800, height: 1.25),
    displaySmall: base(25, FontWeight.w700, height: 1.3),
    headlineLarge: base(25, FontWeight.w700, height: 1.3),
    headlineMedium: base(22, FontWeight.w700, height: 1.35),
    headlineSmall: base(19, FontWeight.w600, height: 1.4),
    titleLarge: base(19, FontWeight.w600),
    titleMedium: base(16, FontWeight.w600),
    titleSmall: base(14, FontWeight.w600),
    bodyLarge: base(16, FontWeight.w400),
    bodyMedium: base(14.5, FontWeight.w400),
    bodySmall: base(12.5, FontWeight.w400),
    labelLarge: base(14, FontWeight.w600),
    labelMedium: base(12.5, FontWeight.w600),
    labelSmall: base(11.5, FontWeight.w600),
  );
  // أزرار الويب: radius 18 وارتفاع أدنى 54 (والـxl ‏62 في مواضعها).
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
  );
  return ThemeData(
    colorScheme: scheme,
    extensions: const [c],
    // شفاف: خلفية اللعبة الحية (LammaBackground) هي اللي بترسم
    // اللون الأساسي والنجوم والتوهج تحت كل الشاشات زي الويب.
    scaffoldBackgroundColor: Colors.transparent,
    useMaterial3: true,
    fontFamily: lammaFontFamily,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.fg,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22), // --radius في الويب
        side: BorderSide(color: c.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(c.gold),
        foregroundColor: WidgetStatePropertyAll(c.goldInk),
        minimumSize: const WidgetStatePropertyAll(Size(64, 54)),
        shape: WidgetStatePropertyAll(buttonShape),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(c.surface2),
        foregroundColor: WidgetStatePropertyAll(c.fg),
        side: WidgetStatePropertyAll(BorderSide(color: c.line)),
        minimumSize: const WidgetStatePropertyAll(Size(64, 54)),
        shape: WidgetStatePropertyAll(buttonShape),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.gold, width: 1.6),
      ),
      labelStyle: TextStyle(color: c.muted),
      hintStyle: TextStyle(color: c.muted),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: TextStyle(color: c.fg, fontSize: 15),
    ),
    // تنبيهات الويب (.toast): سطح ليلي بإطار دهبي وradius 16.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.surface,
      contentTextStyle: TextStyle(color: c.fg, fontSize: 16),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.gold),
      ),
      elevation: 16,
    ),
    dividerColor: c.line,
  );
}

/// تحويل لون hex من الويب (#rrggbb) إلى Color.
Color hexColor(String hex) {
  final clean = hex.replaceAll('#', '');
  final value = int.tryParse(clean, radix: 16) ?? 0x8A6D3B;
  return Color(0xFF000000 | value);
}
