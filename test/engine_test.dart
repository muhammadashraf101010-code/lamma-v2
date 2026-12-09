// ============================================================
// لمّة v2 — اختبارات المحرك: صيغة كاهوت للنقط، بونص السلسلة،
// بناء جولات «أسئلة بس»، اختيار مستوى الأسئلة، والجوائز الستة.
// ============================================================
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamma/data/banks.dart';
import 'package:lamma/game/engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

McqQuestion q(String id, int answer, {int difficulty = 2}) => McqQuestion(
  id: id,
  category: 'معلومات عامة',
  q: 'سؤال $id',
  choices: const ['أ', 'ب', 'ج', 'د'],
  answer: answer,
  difficulty: difficulty,
);

QuestionBanks makeBanks() => QuestionBanks(
  mcq: [
    for (var i = 0; i < 10; i++) q('e$i', 0, difficulty: 1),
    for (var i = 0; i < 10; i++) q('m$i', 1, difficulty: 2),
    for (var i = 0; i < 10; i++) q('h$i', 2, difficulty: 3),
  ],
  mostLikely: [
    for (var i = 0; i < 5; i++)
      MostLikelyPrompt(id: 'ml$i', prompt: 'مين أكتر حد $i'),
  ],
  dilemmas: [
    for (var i = 0; i < 5; i++)
      Dilemma(id: 'dl$i', q: 'تختار إيه؟', a: 'أ $i', b: 'ب $i'),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('صيغة كاهوت للنقط: (1 − (t/T)/2) × 1000', () {
    test('أسرع إجابة = 1000، آخر لحظة = 500، النص = 750', () {
      expect(GameEngine.mcqGain(0, 20000), 1000);
      expect(GameEngine.mcqGain(20000, 20000), 500);
      expect(GameEngine.mcqGain(10000, 20000), 750);
      expect(GameEngine.mcqGain(5000, 20000), 875);
    });

    test('الغلط وعدم الإجابة = صفر، ومفيش نقط سالبة', () {
      final e = GameEngine();
      const info = PlayerInfo(
        id: 'p1',
        name: 'لاعب',
        emoji: '🦁',
        color: '#ffffff',
      );
      e.players['p1'] = PlayerStats(info);
      final round = RoundDef.forMcq(q('x', 0), 20);
      e.startRound(const []);
      e.collectAnswer('p1', 1, 100, 20000); // اختيار غلط
      final r = e.closeMcq(round, 20000);
      final res = (r['results'] as List).single as Map<String, dynamic>;
      expect(res['gain'], 0);
      expect(res['correct'], isFalse);
      expect(e.players['p1']!.score, 0);
    });
  });

  group('بونص السلسلة (كاهوت)', () {
    GameEngine engineWithPlayer() {
      final e = GameEngine();
      const info = PlayerInfo(
        id: 'p1',
        name: 'لاعب',
        emoji: '🦁',
        color: '#ffffff',
      );
      e.players['p1'] = PlayerStats(info);
      return e;
    }

    Map<String, dynamic> playRound(
      GameEngine e,
      int choice,
      int elapsedMs,
    ) {
      final round = RoundDef.forMcq(q('x', 0), 20);
      e.startRound(const []);
      e.collectAnswer('p1', choice, elapsedMs, 20000);
      final r = e.closeMcq(round, 20000);
      return (r['results'] as List).single as Map<String, dynamic>;
    }

    test('بيبدأ من تاني صح ورا بعض: +100، +200، وبيتصفّر مع الغلط', () {
      final e = engineWithPlayer();
      var res = playRound(e, 0, 0); // صح — سلسلة 1
      expect(res['gain'], 1000);
      expect(res['streakBonus'], 0);
      res = playRound(e, 0, 0); // صح — سلسلة 2
      expect(res['streakBonus'], 100);
      expect(res['gain'], 1100);
      res = playRound(e, 0, 0); // صح — سلسلة 3
      expect(res['streakBonus'], 200);
      expect(res['gain'], 1200);
      res = playRound(e, 1, 0); // غلط — السلسلة بتتصفّر
      expect(res['gain'], 0);
      expect(e.players['p1']!.streak, 0);
      res = playRound(e, 0, 0); // صح من جديد — مفيش بونص
      expect(res['streakBonus'], 0);
      expect(res['gain'], 1000);
    });

    test('السقف 500 مهما طالت السلسلة', () {
      final e = engineWithPlayer();
      Map<String, dynamic> res = playRound(e, 0, 0);
      for (var i = 0; i < 7; i++) {
        res = playRound(e, 0, 0);
      }
      // السلسلة وصلت 8: البونص الخام 700، والسقف 500
      expect(e.players['p1']!.streak, 8);
      expect(res['streakBonus'], 500);
      expect(res['gain'], 1500);
    });
  });

  group('بناء الجولات: أسئلة بس', () {
    test('أي قيمة mix محفوظة بتولّد جولات MCQ بس', () async {
      final banks = makeBanks();
      for (final mix in ['mcq', 'mixed', 'dilemma', 'vote']) {
        final rounds = await buildRounds(
          banks,
          GameSettings(count: 6, seconds: 15, mix: mix),
          Random(7),
        );
        expect(rounds.length, 6, reason: 'mix=$mix');
        expect(
          rounds.every((r) => r.type == 'mcq'),
          isTrue,
          reason: 'mix=$mix',
        );
        expect(rounds.every((r) => r.durationMs == 15000), isTrue);
      }
    });

    test('عدد الجولات بيحترم الإعدادات (10/15/20)', () async {
      final banks = makeBanks();
      for (final count in [10, 15, 20]) {
        final rounds = await buildRounds(
          banks,
          GameSettings(count: count, seconds: 10),
          Random(3),
        );
        expect(rounds.length, count);
      }
    });
  });

  group('مستوى الأسئلة', () {
    test('سهل: كل الأسئلة من المستوى 1', () async {
      final rounds = await buildRounds(
        makeBanks(),
        const GameSettings(count: 6, difficulty: 'easy'),
        Random(5),
      );
      expect(rounds.every((r) => r.mcq!.difficulty == 1), isTrue);
    });

    test('صعب: كل الأسئلة من المستوى 3', () async {
      final rounds = await buildRounds(
        makeBanks(),
        const GameSettings(count: 6, difficulty: 'hard'),
        Random(5),
      );
      expect(rounds.every((r) => r.mcq!.difficulty == 3), isTrue);
    });

    test('بالتدرج: المستويات طالعة بالترتيب (سهل ← متوسط ← صعب)', () async {
      final rounds = await buildRounds(
        makeBanks(),
        const GameSettings(count: 9, difficulty: 'ramp'),
        Random(5),
      );
      final levels = [for (final r in rounds) r.mcq!.difficulty];
      expect(levels, [1, 1, 1, 2, 2, 2, 3, 3, 3]);
    });
  });

  group('الجوائز الستة بألقابها بالحرف', () {
    test('بتتحسب بشروطها، ومحبوب/تخمين بيتخطوا من غير بياناتهم', () {
      final e = GameEngine();
      PlayerStats add(String id, String name) {
        final s = PlayerStats(
          PlayerInfo(id: id, name: name, emoji: '🦁', color: '#fff'),
        );
        e.players[id] = s;
        return s;
      }

      // فائز طبيعي مختلف لكل لقب (قاعدة «لقب واحد لكل لاعب»
      // بتخلي التوزيع على لاعيبة مختلفة)
      final fast = add('p1', 'سريع');
      fast.correctTimeSum = 4000;
      fast.correctTimeCount = 2; // أسرع متوسط: ثانيتين
      fast.correctCount = 2;
      fast.bestStreak = 1;
      fast.answered = 4;
      final streaky = add('p2', 'الشيخ');
      streaky.correctTimeSum = 9000;
      streaky.correctTimeCount = 1;
      streaky.correctCount = 1;
      streaky.bestStreak = 3; // أطول سلسلة
      streaky.answered = 4;
      final brainy = add('p3', 'الملك');
      brainy.correctTimeSum = 8000;
      brainy.correctTimeCount = 1;
      brainy.correctCount = 5; // أكتر إجابات صح
      brainy.bestStreak = 1;
      brainy.answered = 3;
      final present = add('p4', 'الحاضر');
      present.correctCount = 0;
      present.answered = 4; // جاوب على كل الأسئلة
      final lovedP = add('p5', 'المحبوب');
      lovedP.answered = 2;
      final guesserP = add('p6', 'المخمن');
      guesserP.answered = 2;

      final awards = e.computeAwards(4);
      final titles = {for (final a in awards) a['title'] as String};
      expect(titles, {
        'أسرع صباع',
        'شيخ الحارة',
        'ملك القعدة',
        'بتاع الكل',
      });
      // وكل لقب راح لصاحبه الطبيعي، ومحدش خد لقبين
      final whoByTitle = {
        for (final a in awards) a['title'] as String: a['who'] as String,
      };
      expect(whoByTitle['أسرع صباع'], 'سريع');
      expect(whoByTitle['شيخ الحارة'], 'الشيخ');
      expect(whoByTitle['ملك القعدة'], 'الملك');
      expect(whoByTitle['بتاع الكل'], 'الحاضر');
      expect(whoByTitle.values.toSet().length, whoByTitle.length);

      // أول ما يبقى فيه أصوات وضربات أغلبية، اللقبين بيظهروا
      lovedP.votesReceived = 3;
      guesserP.majorityHits = 2;
      final titles2 = {
        for (final a in e.computeAwards(4)) a['title'] as String,
      };
      expect(titles2, {
        'أسرع صباع',
        'شيخ الحارة',
        'ملك القعدة',
        'بتاع الكل',
        'أكتر واحد محبوب',
        'ملك التخمين',
      });
    });
  });

  group('الجوائز: لقب واحد لكل لاعب (قاعدة أبو وتين)', () {
    PlayerStats addTo(GameEngine e, String id, String name) {
      final s = PlayerStats(
        PlayerInfo(id: id, name: name, emoji: '🦁', color: '#fff'),
      );
      e.players[id] = s;
      return s;
    }

    test('اللي مكّسح كل حاجة بياخد لقب واحد، والباقي بيعدّي للوصيف', () {
      final e = GameEngine();
      final champ = addTo(e, 'c', 'البطل');
      champ.correctTimeSum = 2000;
      champ.correctTimeCount = 2; // الأسرع
      champ.correctCount = 6; // أكتر صح
      champ.bestStreak = 4; // أطول سلسلة
      champ.answered = 4;
      final second = addTo(e, 's', 'الوصيف');
      second.correctTimeSum = 6000;
      second.correctTimeCount = 1;
      second.correctCount = 3;
      second.bestStreak = 2;
      second.answered = 4;
      final third = addTo(e, 't', 'التالت');
      third.correctTimeSum = 9000;
      third.correctTimeCount = 1;
      third.correctCount = 1;
      third.bestStreak = 1;
      third.answered = 4;

      final awards = e.computeAwards(4);
      final whos = [for (final a in awards) a['who'] as String];
      // محدش واخد لقبين: ٣ لاعيبة = ٣ ألقاب بالكتير، و«بتاع
      // الكل» (الكل متعادل فيه) بيعدّي عشان مرشحيه كلهم خدوا
      expect(whos.toSet().length, whos.length);
      expect(awards.length, 3);
      expect(whos, containsAll(['البطل', 'الوصيف', 'التالت']));
      // البطل خد لقب واحد بس — أقوى ألقابه هامشًا (أسرع صباع:
      // فرق نسبي 0.83 عن الوصيف)
      final champTitles = [
        for (final a in awards)
          if (a['who'] == 'البطل') a['title'],
      ];
      expect(champTitles, ['أسرع صباع']);
      final byTitle = {
        for (final a in awards) a['title'] as String: a['who'] as String,
      };
      expect(byTitle['شيخ الحارة'], 'الوصيف');
      expect(byTitle['ملك القعدة'], 'التالت');
    });

    test('لقب مرشحه الوحيد مش بيضيع لو صاحبه خد لقب تاني أقوى هامش', () {
      final e = GameEngine();
      final a = addTo(e, 'a', 'أ');
      a.correctTimeSum = 1000;
      a.correctTimeCount = 1; // أسرع بفرق ضخم
      a.correctCount = 1;
      a.bestStreak = 5; // مرشح شيخ الحارة الوحيد
      a.answered = 2;
      final b = addTo(e, 'b', 'ب');
      b.correctTimeSum = 9000;
      b.correctTimeCount = 1;
      b.correctCount = 1;
      b.bestStreak = 1;
      b.answered = 2;

      final awards = e.computeAwards(2);
      final byTitle = {
        for (final x in awards) x['title'] as String: x['who'] as String,
      };
      // شيخ الحارة مرشحه الوحيد «أ» — بياخده هو (هامش لا نهائي
      // بيتوزع الأول)، وأسرع صباع بيعدّي لـ«ب»
      expect(byTitle['شيخ الحارة'], 'أ');
      expect(byTitle['أسرع صباع'], 'ب');
    });

    test('لاعب واحد مهيمن على كل حاجة: لقب واحد من غير أي كراش', () {
      final e = GameEngine();
      final solo = addTo(e, 'x', 'الوحيد');
      solo.correctTimeSum = 3000;
      solo.correctTimeCount = 3;
      solo.correctCount = 5;
      solo.bestStreak = 3;
      solo.answered = 4;
      solo.votesReceived = 2;
      solo.majorityHits = 2;

      final awards = e.computeAwards(4);
      expect(awards.length, 1);
      expect(awards.single['who'], 'الوحيد');
    });

    test('من غير لاعيبة أصلًا: قايمة فاضية', () {
      expect(GameEngine().computeAwards(10), isEmpty);
    });
  });
}
