// ============================================================
// لمّة v2 — اختبارات مرونة المزامنة (إصلاح حبيبة): إعادة بث
// الحالة (نبض المضيف / sync-request) ما بتفكّش اختيار مقفول،
// ولاعب اللوبي الملتزم اللي اتصنّف متفرج بسباق حضور بيترقّى
// لاعب عند حد السؤال الجاي — والداخل متأخر فعلًا بيضل متفرج.
// ============================================================
import 'dart:math';

import 'package:clock/clock.dart';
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

const host = PlayerInfo(
  id: 'host',
  name: 'المضيف',
  emoji: '🦁',
  color: '#fff',
  host: true,
);
const habiba = PlayerInfo(
  id: 'habiba',
  name: 'حبيبة',
  emoji: '🦋',
  color: '#fff',
);
const g1 = PlayerInfo(id: 'g1', name: 'ضيف ١', emoji: '🦊', color: '#fff');
const late = PlayerInfo(id: 'late', name: 'متأخر', emoji: '🐢', color: '#fff');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Sfx.instance.muted = true;
  });

  group('المحرك: ترقية الملتزم المصنّف متفرج بالغلط', () {
    test('بيترقّى مع committed، والداخل متأخر فعلًا بيضل متفرج', () {
      final e = GameEngine();
      // اللوبي: الكل لاعيبة
      e.syncPlayers([host, habiba, g1]);
      expect(e.players.keys, containsAll(['host', 'habiba', 'g1']));

      // لحظة البدء: وميض حضور خفّى حبيبة من نسخة المضيف،
      // فالتنضيف شالها من اللاعيبة — ولقطة الالتزام اتاخدت
      // قبل التنضيف فهي جواها.
      final snapshot = {...e.players.keys};
      e.prunePlayers({'host', 'g1'});
      expect(e.players.containsKey('habiba'), isFalse);

      // حضورها رجع والجيم شغال: بتتصنّف متفرجة (السباق)
      e.syncPlayers([host, g1, habiba], running: true);
      expect(e.spectators, contains('habiba'));
      expect(e.players.containsKey('habiba'), isFalse);

      // حد السؤال الجاي مع لقطة الالتزام: حبيبة بتترقّى لاعبة،
      // واللي دخل متأخر فعلًا (بره اللقطة) بيضل متفرج
      e.syncPlayers(
        [host, g1, habiba, late],
        running: true,
        committed: snapshot,
      );
      expect(e.players.containsKey('habiba'), isTrue);
      expect(e.spectators, isNot(contains('habiba')));
      expect(e.spectators, contains('late'));
      expect(e.players.containsKey('late'), isFalse);
    });
  });

  group('المتحكم: إعادة بث نفس السؤال ما بتفكّش اختيار مقفول', () {
    Map<String, dynamic> questionState(int index) => {
      'phase': 'question',
      'index': index,
      'total': 3,
      'roundType': 'mcq',
      'deadline': clock.now().millisecondsSinceEpoch + 20000,
      'durationMs': 20000,
      'playerCount': 2,
      'q': 'سؤال؟',
      'choices': ['أ', 'ب', 'ج', 'د'],
    };

    test('نفس الرقم: الاختيار يفضل — رقم جديد: بيتصفّر', () {
      fakeAsync((async) {
        final g = GameController(rng: Random(4));
        g.banks = makeBanks();
        g.me = habiba;
        g.debugState(questionState(0));
        g.answer(2);
        expect(g.myChoice, 2);

        // إعادة بث نفس الحالة (نبضة المضيف أو رد sync-request)
        g.debugState(questionState(0));
        expect(g.myChoice, 2);

        // سؤال جديد فعلًا: بنبدأ من الصفر
        g.debugState(questionState(1));
        expect(g.myChoice, isNull);

        // بنقفل المراقب عشان ما يفضلش مواعيد معلّقة
        g.debugState({'phase': 'reveal', 'index': 1, 'total': 3});
        g.dispose();
      });
    });

    test('مضيف: لاعبة اللوبي اللي وميض حضورها خفاها بتترقّى عند أول سؤال', () {
      fakeAsync((async) {
        final h = GameController(rng: Random(9));
        h.banks = makeBanks();
        h.me = host;
        // اللوبي: حبيبة موجودة واتسجلت لاعبة
        h.debugRoster([host, habiba, g1]);
        // وميض حضور لحظة البدء: نسخة المضيف من غير حبيبة
        h.debugRoster([host, g1]);
        h.startGame(const GameSettings(count: 2, seconds: 20));
        async.flushMicrotasks();
        expect(h.gameState?['phase'], 'getready');
        // التنضيف شالها من اللاعيبة (كانت شبح في نسخة المضيف)
        expect(h.debugEngine.players.containsKey('habiba'), isFalse);

        // حضورها رجع قبل أول سؤال: بتتصنّف متفرجة مؤقتًا…
        h.debugRoster([host, g1, habiba]);
        expect(h.debugEngine.spectators, contains('habiba'));

        // …وعند حد السؤال (أول _nextQuestion) بتترقّى لاعبة
        async.elapse(const Duration(milliseconds: 2400));
        expect(h.gameState?['phase'], 'question');
        expect(h.debugEngine.players.containsKey('habiba'), isTrue);
        expect(h.debugEngine.spectators, isNot(contains('habiba')));
        h.dispose();
      });
    });
  });
}
