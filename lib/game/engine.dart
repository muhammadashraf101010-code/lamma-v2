// ============================================================
// لمّة v2 — محرك اللعبة (منطق خالص، منقول من نسخة الويب v2)
// النقط: MCQ بصيغة كاهوت بالحرف (1 − (t/T)/2) × 1000 — أسرع
// إجابة = 1000 وعند آخر لحظة = 500، الغلط = 0 ومفيش سالب —
// زائد بونص سلسلة كاهوت: من تاني إجابة صح ورا بعض،
// +100 × (السلسلة − 1) بسقف 500، والغلط بيصفّر السلسلة.
// الجولات أسئلة اختيار بس (قرار أبو وتين): معالجات التصويت
// والمعضلات موجودة نايمة زي بنوكها، ومش بتتولّد أبدًا.
// المخرجات بتتبني بنفس شكل رسائل الويب (wire maps) عشان نسخة
// Flutter ونسخة الويب يلعبوا في نفس الغرفة.
// ============================================================
import 'dart:math';

import '../data/banks.dart';

/// هوية لاعب كما تظهر في الحضور (presence).
class PlayerInfo {
  const PlayerInfo({
    required this.id,
    required this.name,
    required this.emoji,
    required this.color,
    this.host = false,
    this.display = false,
    this.bot = false,
  });

  final String id;
  final String name;
  final String emoji;
  final String color;
  final bool host;
  final bool display;
  final bool bot;

  Map<String, dynamic> toPresence() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'color': color,
    'host': host,
    'display': display,
  };

  static PlayerInfo fromPresence(Map<String, dynamic> p) => PlayerInfo(
    id: p['id']?.toString() ?? '',
    name: p['name']?.toString() ?? '',
    emoji: p['emoji']?.toString() ?? '🙂',
    color: p['color']?.toString() ?? '#8a6d3b',
    host: p['host'] == true,
    display: p['display'] == true,
  );

  Map<String, dynamic> toOption() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'color': color,
  };
}

/// إحصائيات لاعب أثناء لعبة واحدة (نفس حقول نسخة الويب).
class PlayerStats {
  PlayerStats(this.info);

  PlayerInfo info;
  int score = 0;
  int correctCount = 0;
  int streak = 0;
  int bestStreak = 0;
  int correctTimeSum = 0;
  int correctTimeCount = 0;
  int lastGain = 0;

  /// بونص السلسلة اللي اتضاف على مكسب آخر جولة (0 لو مفيش).
  int lastStreakBonus = 0;
  int answered = 0;
  int votesReceived = 0;
  int majorityHits = 0;

  void reset() {
    score = 0;
    correctCount = 0;
    streak = 0;
    bestStreak = 0;
    correctTimeSum = 0;
    correctTimeCount = 0;
    lastGain = 0;
    lastStreakBonus = 0;
    answered = 0;
    votesReceived = 0;
    majorityHits = 0;
  }
}

/// إجابة مسجلة: الاختيار رقم (MCQ/معضلة) أو id لاعب (تصويت).
class AnswerRecord {
  const AnswerRecord({required this.choice, required this.elapsedMs});
  final Object choice;
  final int elapsedMs;
}

/// إعدادات اللعبة من اللوبي.
class GameSettings {
  const GameSettings({
    this.category = 'مختلط',
    this.count = 10,
    this.seconds = 15,
    this.mix = 'mcq',
    this.difficulty = 'taste',
  });

  final String category;
  final int count;
  final int seconds;

  /// نايم في v2: الجولات أسئلة اختيار بس بقرار أبو وتين،
  /// وbuildRounds بتتجاهل القيمة دي تمامًا وبتولّد MCQ بس.
  /// الحقل باقي عشان توافق الحمولات/الإعدادات المحفوظة بس.
  final String mix;

  /// مستوى أسئلة الـMCQ بس (المعضلات آراء، مالهاش
  /// مستوى): taste = على ذوقك 🎲 (خليط من كل المستويات)،
  /// ramp = بالتدرج 📈 (سهل ← متوسط ← صعب)،
  /// easy | medium | hard = مستوى واحد بس.
  final String difficulty;
}

/// تعريف جولة واحدة في اللعبة.
class RoundDef {
  const RoundDef._({
    required this.type,
    required this.durationMs,
    required this.category,
    this.mcq,
    this.ml,
    this.dilemma,
  });

  factory RoundDef.forMcq(McqQuestion q, int seconds) => RoundDef._(
    type: 'mcq',
    durationMs: seconds * 1000,
    category: q.category,
    mcq: q,
  );

  factory RoundDef.forVote(MostLikelyPrompt p) => RoundDef._(
    type: 'vote',
    durationMs: 15000,
    category: 'مين أكتر حد؟',
    ml: p,
  );

  factory RoundDef.forDilemma(Dilemma d) => RoundDef._(
    type: 'dilemma',
    durationMs: 12000,
    category: 'تختار إيه ولا إيه؟',
    dilemma: d,
  );

  /// mcq | vote | dilemma
  final String type;
  final int durationMs;
  final String category;
  final McqQuestion? mcq;
  final MostLikelyPrompt? ml;
  final Dilemma? dilemma;
}

/// ترتيب ثابت (stable) زي ترتيب JavaScript.
List<T> stableSorted<T>(Iterable<T> items, int Function(T a, T b) compare) {
  final list = items.toList();
  final decorated = <(int, T)>[
    for (var i = 0; i < list.length; i++) (i, list[i]),
  ];
  decorated.sort((a, b) {
    final c = compare(a.$2, b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final d in decorated) d.$2];
}

class GameEngine {
  final Map<String, PlayerStats> players = {};

  /// لاعبون دخلوا الغرفة بعد ما اللعبة بدأت (قاعدة الكاهوت —
  /// القفل): متفرجين في الجيم الحالي بس. مش موجودين في
  /// [players]، فمش بيجاوبوا، ولا بيتحسبوا في «الكل جاوب»،
  /// ولا بيظهروا «ما لحقش يجاوب»، ولا بياخدوا نقط ولا بيطلعوا
  /// في النتائج — وبيترقّوا لاعيبة تلقائيًا أول ما اللعبة تقف
  /// (نفس spectators في نسخة الويب).
  final Set<String> spectators = {};

  Map<String, AnswerRecord> answers = {};

  /// لاعبون اتقفل عليهم السؤال عند انتهاء الوقت من غير إجابة:
  /// بيتحسبوا «مكتملين» في عدّاد الإجابات (عشان مجموعة «الكل
  /// جاوب» تكتمل)، لكن من غير أي سجل إجابة — ففي حساب النقط
  /// بياخدوا صفر بالظبط زي اللي ما جاوبش.
  final Set<String> noAnswerClosed = {};
  List<PlayerInfo> voteOptions = [];
  Map<String, int> prevRanks = {};

  /// عدد المكتملين في الجولة الحالية: إجابات حقيقية + مقفول
  /// عليهم من غير إجابة.
  int get completedCount => answers.length + noAnswerClosed.length;

  /// معرّفات اللي كمّلوا الجولة الحالية (إجابة حقيقية أو
  /// اتقفل عليهم من غير إجابة) — بتتبعت في رسائل meta زي
  /// نسخة الويب، عشان كل لاعب يتأكد إن إجابته وصلت المضيف.
  List<String> get answeredIds => [...answers.keys, ...noAnswerClosed];

  /// مزامنة لاعبي المحرك مع قائمة الحضور (من غير شاشات العرض).
  /// [running] هي حالة اللعبة دلوقتي: لو شغالة، أي حد جديد على
  /// المحرك بيبقى متفرج لحد الجيم الجاي؛ ولو واقفة (لوبي)،
  /// المتفرجين بيترقّوا لاعيبة — نفس syncEnginePlayers في الويب.
  void syncPlayers(List<PlayerInfo> roster, {bool running = false}) {
    final alive = <String>{};
    for (final p in roster) {
      if (p.display) continue;
      alive.add(p.id);
      final existing = players[p.id];
      if (existing == null) {
        if (running) {
          spectators.add(p.id);
        } else {
          players[p.id] = PlayerStats(p);
        }
      } else {
        existing.info = p;
      }
    }
    // متفرج خرج من الغرفة أصلًا — نشيله من قايمة الانتظار
    spectators.removeWhere((id) => !alive.contains(id));
    // اللعبة واقفة: كل اللي في الغرفة لاعيبة — اللي اترقّى
    // اتعمل له سجل لاعب في اللفة اللي فاتت، فبنفضي القايمة.
    if (!running) spectators.clear();
  }

  /// شيل أي لاعب مش موجود في قايمة الحضور الحالية (لاعب شبح
  /// من محاولة دخول قديمة) — بتتنادى عند بداية اللعبة بس،
  /// نفس نسخة الويب.
  void prunePlayers(Set<String> aliveIds) {
    players.removeWhere((id, _) => !aliveIds.contains(id));
  }

  void resetScores() {
    for (final p in players.values) {
      p.reset();
    }
    prevRanks = {};
  }

  /// نقطة سؤال MCQ بصيغة كاهوت بالحرف: (1 − (t/T)/2) × 1000،
  /// وهي رياضيًا نفس 500 + 500×(1 − t/T): أسرع إجابة = 1000،
  /// والإجابة عند آخر لحظة = 500، والغلط/عدم الإجابة = 0.
  static int mcqGain(int elapsedMs, int durationMs) {
    if (durationMs <= 0) return 500;
    final elapsed = elapsedMs.clamp(0, durationMs);
    return (500 + 500 * (1 - elapsed / durationMs)).round();
  }

  /// تسجيل إجابة (نفس collectAnswer في الويب). يرجع true لو اتسجلت.
  bool collectAnswer(
    String playerId,
    Object choice,
    int elapsedMs,
    int durationMs,
  ) {
    if (answers.containsKey(playerId) ||
        noAnswerClosed.contains(playerId) ||
        !players.containsKey(playerId)) {
      return false;
    }
    final elapsed = elapsedMs.clamp(0, durationMs);
    answers[playerId] = AnswerRecord(choice: choice, elapsedMs: elapsed);
    return true;
  }

  void startRound(List<PlayerInfo> options) {
    answers = {};
    noAnswerClosed.clear();
    voteOptions = options;
  }

  /// قفل اللي لسه ما جاوبوش عند انتهاء الوقت (من غير إجابة):
  /// بيكملوا مجموعة «الكل جاوب» من غير ما يتسجل لهم أي اختيار
  /// أو نقطة. يرجع عدد اللي اتقفل عليهم دلوقتي.
  int closeUnanswered() {
    var closed = 0;
    for (final id in players.keys) {
      if (!answers.containsKey(id) && noAnswerClosed.add(id)) closed++;
    }
    return closed;
  }

  /// قفل سؤال MCQ وحساب النقط — يرجع حمولة reveal بنفس شكل الويب.
  Map<String, dynamic> closeMcq(RoundDef round, int durationMs) {
    final q = round.mcq!;
    final counts = [0, 0, 0, 0];
    final results = <Map<String, dynamic>>[];
    for (final p in players.values) {
      final a = answers[p.info.id];
      var gain = 0;
      var streakBonus = 0;
      var correct = false;
      var choice = -1;
      if (a != null) {
        choice = (a.choice as num).toInt();
        if (choice >= 0 && choice < 4) counts[choice]++;
        p.answered++;
        if (choice == q.answer) {
          correct = true;
          gain = mcqGain(a.elapsedMs, durationMs);
          p.correctCount++;
          p.streak++;
          if (p.streak > p.bestStreak) p.bestStreak = p.streak;
          // بونص سلسلة كاهوت (نفس نسخة الويب v2 بالحرف): من تاني
          // إجابة صح ورا بعض، +100 عن كل درجة سلسلة زيادة، بسقف
          // 500 — وبيتضاف على مكسب الجولة نفسه.
          if (p.streak >= 2) {
            streakBonus = min(100 * (p.streak - 1), 500);
            gain += streakBonus;
          }
          p.correctTimeSum += a.elapsedMs;
          p.correctTimeCount++;
        }
      }
      if (!correct) p.streak = 0;
      p.score += gain;
      p.lastGain = gain;
      p.lastStreakBonus = streakBonus;
      results.add({
        'id': p.info.id,
        'name': p.info.name,
        'emoji': p.info.emoji,
        'color': p.info.color,
        'choice': choice,
        'correct': correct,
        'gain': gain,
        'streakBonus': streakBonus,
        'score': p.score,
        'streak': p.streak,
      });
    }
    // أسرع إجابة صح في الجولة
    Map<String, dynamic>? fastest;
    answers.forEach((pid, a) {
      if ((a.choice as num).toInt() == q.answer &&
          (fastest == null || a.elapsedMs < (fastest!['elapsedMs'] as int))) {
        fastest = {
          'id': pid,
          'name': players[pid]?.info.name ?? '',
          'elapsedMs': a.elapsedMs,
        };
      }
    });
    return {'counts': counts, 'results': results, 'fastest': fastest};
  }

  /// قفل جولة تصويت: اللي اختار مع الأغلبية بياخد 300 نقطة.
  Map<String, dynamic> closeVote() {
    final tallyMap = <String, int>{};
    answers.forEach((_, a) {
      final id = a.choice.toString();
      tallyMap[id] = (tallyMap[id] ?? 0) + 1;
    });
    var maxVotes = 0;
    for (final v in tallyMap.values) {
      if (v > maxVotes) maxVotes = v;
    }
    final winnerIds = <String>[
      for (final e in tallyMap.entries)
        if (e.value == maxVotes && maxVotes > 0) e.key,
    ];
    tallyMap.forEach((id, v) {
      final p = players[id];
      if (p != null) p.votesReceived += v;
    });
    final totalVotes = answers.length;
    final results = <Map<String, dynamic>>[];
    for (final p in players.values) {
      final a = answers[p.info.id];
      var gain = 0;
      if (a != null) {
        p.answered++;
        if (winnerIds.contains(a.choice.toString())) {
          gain = 300;
          p.majorityHits++;
        }
      }
      p.score += gain;
      p.lastGain = gain;
      results.add({
        'id': p.info.id,
        'name': p.info.name,
        'emoji': p.info.emoji,
        'color': p.info.color,
        'choice': a?.choice.toString(),
        'gain': gain,
        'score': p.score,
        'streak': p.streak,
        'withMajority': gain > 0,
      });
    }
    final tally = stableSorted(
      voteOptions.map((o) {
        final votes = tallyMap[o.id] ?? 0;
        return {
          ...o.toOption(),
          'votes': votes,
          'pct': totalVotes > 0 ? (100 * votes / totalVotes).round() : 0,
        };
      }),
      (a, b) => (b['votes'] as int).compareTo(a['votes'] as int),
    );
    return {'tally': tally, 'winnerIds': winnerIds, 'results': results};
  }

  /// قفل جولة معضلة: جهة الأغلبية +200، والتعادل بيكافئ الكل.
  Map<String, dynamic> closeDilemma() {
    final counts = [0, 0];
    answers.forEach((_, a) {
      final c = (a.choice as num).toInt();
      if (c == 0 || c == 1) counts[c]++;
    });
    final totalVotes = counts[0] + counts[1];
    final majority = counts[0] == counts[1]
        ? -1
        : (counts[0] > counts[1] ? 0 : 1);
    final results = <Map<String, dynamic>>[];
    for (final p in players.values) {
      final a = answers[p.info.id];
      var gain = 0;
      var choice = -1;
      if (a != null) {
        choice = (a.choice as num).toInt();
        p.answered++;
        if (majority == -1 || choice == majority) {
          gain = 200;
          if (majority != -1) p.majorityHits++;
        }
      }
      p.score += gain;
      p.lastGain = gain;
      results.add({
        'id': p.info.id,
        'name': p.info.name,
        'emoji': p.info.emoji,
        'color': p.info.color,
        'choice': choice,
        'gain': gain,
        'score': p.score,
        'streak': p.streak,
        'withMajority': gain > 0,
      });
    }
    return {
      'counts': counts,
      'pctA': totalVotes > 0 ? (100 * counts[0] / totalVotes).round() : 50,
      'pctB': totalVotes > 0 ? (100 * counts[1] / totalVotes).round() : 50,
      'majority': majority,
      'results': results,
    };
  }

  /// الترتيب الحالي بنفس شكل الويب (move = الفرق عن المركز اللي فات).
  List<Map<String, dynamic>> standingsWire() {
    final sorted = stableSorted(
      players.values,
      (a, b) => b.score.compareTo(a.score),
    );
    return [
      for (var i = 0; i < sorted.length; i++)
        {
          'id': sorted[i].info.id,
          'name': sorted[i].info.name,
          'emoji': sorted[i].info.emoji,
          'color': sorted[i].info.color,
          'score': sorted[i].score,
          'rank': i + 1,
          'move': prevRanks[sorted[i].info.id] == null
              ? 0
              : prevRanks[sorted[i].info.id]! - (i + 1),
          'streak': sorted[i].streak,
        },
    ];
  }

  /// حفظ مراكز الترتيب الحالي عشان حركة الصعود والنزول المرة الجاية.
  void commitRanks(List<Map<String, dynamic>> standings) {
    for (final s in standings) {
      prevRanks[s['id'] as String] = s['rank'] as int;
    }
  }

  /// ألقاب نهاية اللعبة — نفس ألقاب وشروط ونصوص نسخة الويب حرفيًا.
  List<Map<String, dynamic>> computeAwards(int totalRounds) {
    final awards = <Map<String, dynamic>>[];
    final ps = players.values.toList();
    if (ps.isEmpty) return awards;

    final withCorrect = ps.where((p) => p.correctTimeCount > 0).toList();
    if (withCorrect.isNotEmpty) {
      // الويب بيستخدم reduce بشرط (<=): أول أسرع لاعب بيفضل عند التساوي
      var fast = withCorrect.first;
      for (final p in withCorrect.skip(1)) {
        if (p.correctTimeSum / p.correctTimeCount <
            fast.correctTimeSum / fast.correctTimeCount) {
          fast = p;
        }
      }
      final avgSec = fast.correctTimeSum / fast.correctTimeCount / 1000;
      awards.add({
        'emoji': '⚡',
        'title': 'أسرع صباع',
        'who': fast.info.name,
        'detail':
            'بيجاوب صح في ${avgSec.toStringAsFixed(1)} ثانية… قبل ما السؤال يخلص يتقال',
      });
    }

    final streakyList = stableSorted(
      ps.where((p) => p.bestStreak >= 2),
      (a, b) => b.bestStreak.compareTo(a.bestStreak),
    );
    if (streakyList.isNotEmpty) {
      final streaky = streakyList.first;
      awards.add({
        'emoji': '🔥',
        'title': 'شيخ الحارة',
        'who': streaky.info.name,
        'detail':
            '${streaky.bestStreak} إجابات صح ورا بعض… عارف كل حاجة وزيادة',
      });
    }

    final brainiac = stableSorted(ps, (a, b) {
      final c = b.correctCount.compareTo(a.correctCount);
      return c != 0 ? c : b.score.compareTo(a.score);
    }).first;
    if (brainiac.correctCount > 0) {
      awards.add({
        'emoji': '👑',
        'title': 'ملك القعدة',
        'who': brainiac.info.name,
        'detail':
            'أكتر واحد جاوب صح الليلة دي: ${brainiac.correctCount} إجابات',
      });
    }

    final everywhere = stableSorted(
      ps,
      (a, b) => b.answered.compareTo(a.answered),
    ).first;
    if (everywhere.answered >= totalRounds && totalRounds > 0) {
      awards.add({
        'emoji': '🎈',
        'title': 'بتاع الكل',
        'who': everywhere.info.name,
        'detail': 'ما فاتوش ولا سؤال… حاضر في كل حتة',
      });
    }

    final loved = stableSorted(
      ps,
      (a, b) => b.votesReceived.compareTo(a.votesReceived),
    ).first;
    if (loved.votesReceived > 0) {
      awards.add({
        'emoji': '💛',
        'title': 'أكتر واحد محبوب',
        'who': loved.info.name,
        'detail':
            'العيلة صوّتت له ${loved.votesReceived} مرة في جولات «مين أكتر حد»… محبوب رسميًا',
      });
    }

    final guesser = stableSorted(
      ps,
      (a, b) => b.majorityHits.compareTo(a.majorityHits),
    ).first;
    if (guesser.majorityHits > 0) {
      awards.add({
        'emoji': '🎯',
        'title': 'ملك التخمين',
        'who': guesser.info.name,
        'detail':
            'كان مع الأغلبية ${guesser.majorityHits} مرة… قاري دماغ العيلة كلها',
      });
    }

    return awards;
  }
}

/// بناء جولات اللعبة (نفس buildRounds في نسخة الويب v2):
/// **أسئلة اختيار بس** — قرار أبو وتين (2026-12-07): مفيش أي
/// محدد نوع جولات، ومهما كانت قيمة mix المحفوظة النتيجة MCQ بس.
/// بنك المعضلات وكود معالجتها وجملها موجودين نايمين في المشروع
/// (زي مواد التصويت بالظبط) لكن مش بيتبنوا في أي جولة.
Future<List<RoundDef>> buildRounds(
  QuestionBanks banks,
  GameSettings settings,
  Random rng,
) async {
  final qs = await pickQuestions(
    banks.mcq,
    category: settings.category,
    difficulty: settings.difficulty,
    count: settings.count,
    rng: rng,
  );
  return [for (final q in qs) RoundDef.forMcq(q, settings.seconds)];
}
