// ============================================================
// لمّة v2 — اختبارات إيقاع المضيف (مواصفات أبو وتين بالحرف):
// زر «إظهار الإجابات» للمضيف بس، وبيتفتح في حالتين بس: لحظة ما
// آخر لاعب نشط يجاوب، أو لما وقت السؤال يخلص بالكامل (واللي ما
// جاوبوش يتقفلوا «من غير إجابة»). مفيش أي انتقال تلقائي أبدًا:
// الكشف والترتيب والسؤال اللي بعده بضغطة المضيف بس، وغير
// المضيف عمره ما بيكشف. ولاعب فصل في النص ما بيعلّقش الكشف.
// ============================================================
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamma/audio/sfx.dart';
import 'package:lamma/data/banks.dart';
import 'package:lamma/game/controller.dart';
import 'package:lamma/game/engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

QuestionBanks makeBanks() => QuestionBanks(
  mcq: [
    for (var i = 0; i < 20; i++)
      McqQuestion(
        id: 'q$i',
        category: 'معلومات عامة',
        q: 'سؤال $i',
        choices: const ['أ', 'ب', 'ج', 'د'],
        answer: 0,
      ),
  ],
  mostLikely: const [],
  dilemmas: const [],
);

GameController soloController(int seed) {
  final c = GameController(rng: Random(seed));
  c.banks = makeBanks();
  return c;
}

/// بيبدأ لعبة فردية وبيوصل لأول سؤال.
void toFirstQuestion(FakeAsync async, GameController c, GameSettings s) {
  c.startSolo(s);
  async.flushMicrotasks();
  expect(c.gameState?['phase'], 'getready');
  async.elapse(const Duration(milliseconds: 2400));
  expect(c.gameState?['phase'], 'question');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Sfx.instance.muted = true; // من غير أي تشغيل صوت فعلي في الاختبارات
  });

  group('إيقاع المضيف — اللعب الفردي (اللاعب هو المضيف)', () {
    test('الكشف مقفول لحد آخر إجابة، وبيتفتح في نفس لحظتها', () {
      fakeAsync((async) {
        final c = soloController(21);
        toFirstQuestion(
          async,
          c,
          const GameSettings(count: 1, seconds: 20),
        );
        // لسه محدش جاوب: الزر مقفول والضغط عليه ما بيعملش حاجة
        expect(c.canHostReveal, isFalse);
        c.hostReveal();
        expect(c.gameState?['phase'], 'question');

        // البوتات التلاتة بيجاوبوا قبل ما الوقت يخلص بكتير
        async.elapse(const Duration(seconds: 19));
        expect(c.questionTimeUp, isFalse);
        expect(c.metaAnswered, c.metaTotal - 1); // أنا بس اللي ناقص
        expect(c.canHostReveal, isFalse);

        // إجابتي هي الأخيرة: الزر متاح في نفس اللحظة
        c.answer(0);
        expect(c.canHostReveal, isTrue);
        // ومع ذلك مفيش كشف تلقائي — المرحلة لسه سؤال
        expect(c.gameState?['phase'], 'question');

        c.hostReveal();
        expect(c.gameState?['phase'], 'reveal');
        c.dispose();
      });
    });

    test('انتهاء الوقت بالكامل بيفتح الكشف (اللي ما جاوبش اتقفل)', () {
      fakeAsync((async) {
        final c = soloController(31);
        toFirstQuestion(
          async,
          c,
          const GameSettings(count: 1, seconds: 10),
        );
        // البوتات بيجاوبوا في أول ~8.5 ثانية؛ أنا مش هجاوب خالص.
        // بنعدّي وقت السؤال (10) + سماحية القفل (0.4) بزيادة.
        async.elapse(const Duration(seconds: 12));
        expect(c.metaAnswered, c.metaTotal); // اتقفلت «من غير إجابة»
        expect(c.canHostReveal, isTrue);
        // وبرضه مفيش كشف تلقائي: لسه مستني ضغطة المضيف
        expect(c.gameState?['phase'], 'question');

        c.hostReveal();
        expect(c.gameState?['phase'], 'reveal');
        // اللي ما جاوبش خد صفر
        final results = c.gameState!['results'] as List;
        final mine = results.firstWhere(
          (r) => (r as Map)['id'] == c.me!.id,
        ) as Map;
        expect(mine['gain'], 0);
        expect(mine['choice'], -1);
        c.dispose();
      });
    });

    test('مفيش أي انتقال تلقائي: كشف ← ترتيب ← منصة بضغطة المضيف بس', () {
      fakeAsync((async) {
        final c = soloController(41);
        toFirstQuestion(
          async,
          c,
          const GameSettings(count: 1, seconds: 20),
        );
        async.elapse(const Duration(seconds: 19));
        c.answer(0);
        c.hostReveal();
        expect(c.gameState?['phase'], 'reveal');
        async.elapse(const Duration(seconds: 30));
        expect(c.gameState?['phase'], 'reveal'); // ثابت

        c.hostShowBoard();
        expect(c.gameState?['phase'], 'board');
        async.elapse(const Duration(seconds: 30));
        expect(c.gameState?['phase'], 'board'); // ثابت

        c.hostNext(); // آخر سؤال → المنصة
        expect(c.gameState?['phase'], 'podium');
        expect(c.screen, AppScreen.podium);
        c.dispose();
      });
    });
  });

  group('إيقاع المضيف — الغرف', () {
    test('غير المضيف عمره ما بيكشف حتى لو الكل جاوب', () {
      final g = GameController(rng: Random(1));
      g.banks = makeBanks();
      g.debugState({
        'phase': 'question',
        'index': 0,
        'total': 3,
        'roundType': 'mcq',
        'deadline': DateTime.now().millisecondsSinceEpoch + 20000,
        'durationMs': 20000,
        'playerCount': 2,
        'q': 'سؤال؟',
        'choices': ['أ', 'ب', 'ج', 'د'],
      });
      g.debugMeta({'answered': 2, 'total': 2, 'ids': const []});
      expect(g.isHost, isFalse);
      expect(g.allAnswered, isTrue); // الكل جاوب فعلًا
      expect(g.canHostReveal, isFalse); // بس أنا مش المضيف
      g.hostReveal();
      expect(g.gameState?['phase'], 'question'); // ما اتحركش
      g.hostShowBoard();
      expect(g.gameState?['phase'], 'question');
      g.dispose();
    });

    test('لاعب فصل في النص ما بيعلّقش الكشف على الباقيين', () {
      fakeAsync((async) {
        final h = GameController(rng: Random(9));
        h.banks = makeBanks();
        const host = PlayerInfo(
          id: 'host',
          name: 'المضيف',
          emoji: '🦁',
          color: '#fff',
          host: true,
        );
        const g1 = PlayerInfo(
          id: 'g1',
          name: 'ضيف ١',
          emoji: '🦊',
          color: '#fff',
        );
        const g2 = PlayerInfo(
          id: 'g2',
          name: 'ضيف ٢',
          emoji: '🐼',
          color: '#fff',
        );
        h.me = host;
        h.debugRoster([host, g1, g2]);
        h.startGame(const GameSettings(count: 1, seconds: 20));
        async.flushMicrotasks();
        async.elapse(const Duration(milliseconds: 2400));
        expect(h.gameState?['phase'], 'question');

        // ضيف ٢ فصل وخرج من الحضور في نص السؤال
        h.debugRoster([host, g1]);

        // المضيف وضيف ١ جاوبوا — ضيف ٢ مش هيجاوب أبدًا
        h.answer(0);
        h.debugAnswerBroadcast({
          'playerId': 'g1',
          'choice': 0,
          'elapsedMs': 500,
          'index': 0,
        });
        // الكشف متاح رغم إن ضيف ٢ ما جاوبش: الحساب على النشطين بس
        expect(h.canHostReveal, isTrue);
        h.hostReveal();
        expect(h.gameState?['phase'], 'reveal');
        h.dispose();
      });
    });
  });
}
