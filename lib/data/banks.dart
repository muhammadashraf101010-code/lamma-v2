// ============================================================
// لمّة — بنوك الأسئلة والاختيار من غير تكرار
// منقول من نسخة الويب (questions.js + banks.js) بنفس المنطق:
// اختيار عشوائي بيتجنّب أسئلة الجلسات اللي فاتت (SharedPreferences)
// على قد ما يقدر، وبيكمّل من الأقدم استخدامًا لو البنك صغير.
// ============================================================
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

/// تصنيفات الأسئلة (نفس نسخة الويب).
const List<String> kCategories = [
  'مختلط',
  'معلومات عامة',
  'مصر',
  'كورة',
  'علوم',
  'جغرافيا',
  'تاريخ',
  'أفلام ومسلسلات',
  'فوازير',
  'للأطفال',
];

class McqQuestion {
  const McqQuestion({
    required this.id,
    required this.category,
    required this.q,
    required this.choices,
    required this.answer,
    this.difficulty = 2,
  });

  final String id;
  final String category;
  final String q;
  final List<String> choices;

  /// رقم الاختيار الصح (من 0 لـ 3).
  final int answer;

  /// مستوى الصعوبة من البنك: 1 = سهل، 2 = متوسط، 3 = صعب.
  /// نفس حقل difficulty اللي في ملف البيانات المشترك مع الويب.
  final int difficulty;

  static McqQuestion? fromJson(Map<String, dynamic> r, int i) {
    final q = (r['q'] ?? r['question'] ?? r['text'])?.toString();
    final rawChoices = r['choices'] ?? r['options'] ?? r['answers'];
    if (q == null || rawChoices is! List) return null;
    final choices = rawChoices.map((e) => e.toString()).toList();
    var answer = -1;
    final rawAnswer = r['answer'] ?? r['correct'] ?? r['correctIndex'];
    if (rawAnswer is num) {
      answer = rawAnswer.toInt();
    } else if (rawAnswer is String) {
      answer = choices.indexOf(rawAnswer);
    }
    if (choices.length != 4 || answer < 0 || answer >= 4) return null;
    final rawDiff = r['difficulty'];
    return McqQuestion(
      id: r['id']?.toString() ?? 'q$i',
      category: r['category']?.toString() ?? 'معلومات عامة',
      q: q,
      choices: choices,
      answer: answer,
      difficulty: rawDiff is num ? rawDiff.toInt().clamp(1, 3) : 2,
    );
  }
}

class MostLikelyPrompt {
  const MostLikelyPrompt({required this.id, required this.prompt});
  final String id;
  final String prompt;
}

class Dilemma {
  const Dilemma({
    required this.id,
    required this.q,
    required this.a,
    required this.b,
  });
  final String id;
  final String q;
  final String a;
  final String b;
}

/// كل بنوك اللعبة المحمّلة من الأصول.
class QuestionBanks {
  const QuestionBanks({
    required this.mcq,
    required this.mostLikely,
    required this.dilemmas,
  });

  final List<McqQuestion> mcq;
  final List<MostLikelyPrompt> mostLikely;
  final List<Dilemma> dilemmas;

  static Future<QuestionBanks> load() async {
    final mcqRaw = await _loadList('assets/data/mcq_batch1.json');
    final mlRaw = await _loadList('assets/data/most_likely_batch1.json');
    final dilRaw = await _loadList('assets/data/dilemmas_batch1.json');
    final mcq = <McqQuestion>[];
    for (var i = 0; i < mcqRaw.length; i++) {
      final item = McqQuestion.fromJson(mcqRaw[i], i);
      if (item != null) mcq.add(item);
    }
    final ml = <MostLikelyPrompt>[];
    for (var i = 0; i < mlRaw.length; i++) {
      final r = mlRaw[i];
      final prompt = (r['prompt'] ?? r['q'] ?? r['text'])?.toString();
      if (prompt != null) {
        ml.add(
          MostLikelyPrompt(id: r['id']?.toString() ?? 'ml$i', prompt: prompt),
        );
      }
    }
    final dil = <Dilemma>[];
    for (var i = 0; i < dilRaw.length; i++) {
      final r = dilRaw[i];
      if (r['q'] != null && r['a'] != null && r['b'] != null) {
        dil.add(
          Dilemma(
            id: r['id']?.toString() ?? 'dl$i',
            q: r['q'].toString(),
            a: r['a'].toString(),
            b: r['b'].toString(),
          ),
        );
      }
    }
    return QuestionBanks(mcq: mcq, mostLikely: ml, dilemmas: dil);
  }

  static Future<List<Map<String, dynamic>>> _loadList(String path) async {
    try {
      final text = await rootBundle.loadString(path);
      final decoded = jsonDecode(text);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {
      // بنك ناقص = قائمة فاضية، واللعبة بتتعامل معاها بأمان.
    }
    return const [];
  }
}

List<T> shuffled<T>(List<T> arr, Random rng) {
  final out = [...arr];
  for (var i = out.length - 1; i > 0; i--) {
    final j = rng.nextInt(i + 1);
    final tmp = out[i];
    out[i] = out[j];
    out[j] = tmp;
  }
  return out;
}

/// اختيار عناصر من بنك من غير تكرار، مع تجنّب عناصر الجلسات اللي فاتت.
/// نسخة طبق الأصل من pickFromBank في الويب (نفس مفاتيح التخزين).
Future<List<T>> pickFromBank<T>(
  List<T> all,
  int count,
  String storageKey,
  String Function(T) idOf,
  Random rng,
) async {
  if (all.isEmpty || count <= 0) return const [];
  var used = <String, int>{};
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw != null) {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        used = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
    }
  } catch (_) {
    used = {};
  }
  final now = DateTime.now().millisecondsSinceEpoch;
  final fresh = shuffled(
    all.where((x) => !used.containsKey(idOf(x))).toList(),
    rng,
  );
  final stale = all.where((x) => used.containsKey(idOf(x))).toList()
    ..sort((a, b) => used[idOf(a)]!.compareTo(used[idOf(b)]!));
  final picked = fresh.take(count).toList();
  if (picked.length < count) {
    picked.addAll(stale.take(count - picked.length));
  }
  final result = picked.isNotEmpty
      ? picked
      : shuffled(all, rng).take(count).toList();
  for (final x in result) {
    used[idOf(x)] = now;
  }
  try {
    final entries = used.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final trimmed = Map<String, int>.fromEntries(entries.take(2000));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(trimmed));
  } catch (_) {
    // التخزين اختياري — اللعبة تكمل من غيره.
  }
  return result;
}

/// اختيار أسئلة MCQ للعبة (نفس pickQuestions في الويب)، مع
/// «مستوى الأسئلة» اللي اختاره المضيف:
/// - taste (على ذوقك 🎲): خليط متنوع من كل المستويات مخلوط
///   على بعضه من غير نمط — السلوك العادي.
/// - ramp (بالتدرج 📈): تصاعدي — أول اللعبة سهل، واللي في
///   النص متوسط، وآخرها صعب (الترتيب نفسه هو الميزة هنا).
/// - easy / medium / hard: أسئلة من مستوى واحد بس؛ ولو أسئلة
///   المستوى في التصنيف المختار مش مكفّية العدد، بنكمّل من
///   باقي المستويات عشان اللعبة ما تقفش.
Future<List<McqQuestion>> pickQuestions(
  List<McqQuestion> all, {
  String category = 'مختلط',
  String difficulty = 'taste',
  required int count,
  required Random rng,
}) async {
  var pool = category == 'مختلط'
      ? [...all]
      : all.where((q) => q.category == category).toList();
  if (pool.length < count) pool = [...all];

  if (difficulty == 'ramp') return _pickRamp(pool, count, rng);

  final level = switch (difficulty) {
    'easy' => 1,
    'medium' => 2,
    'hard' => 3,
    _ => null,
  };
  if (level == null) {
    // على ذوقك: اختيار عادي من كل المستويات + خلط أخير.
    final picked = await pickFromBank<McqQuestion>(
      pool,
      count,
      'lamma_used',
      (q) => q.id,
      rng,
    );
    // الويب بيعيد خلط النتيجة النهائية قبل اللعب.
    return shuffled(picked, rng);
  }

  final filtered = pool.where((q) => q.difficulty == level).toList();
  final picked = [
    ...await pickFromBank<McqQuestion>(
      filtered,
      count,
      'lamma_used',
      (q) => q.id,
      rng,
    ),
  ];
  if (picked.length < count) {
    final pickedIds = {for (final q in picked) q.id};
    final rest = pool
        .where((q) => q.difficulty != level && !pickedIds.contains(q.id))
        .toList();
    picked.addAll(
      await pickFromBank<McqQuestion>(
        rest,
        count - picked.length,
        'lamma_used',
        (q) => q.id,
        rng,
      ),
    );
  }
  return shuffled(picked, rng);
}

/// اختيار «بالتدرج»: الخانة رقم i من count مستواها بيتصاعد —
/// الثلث الأول تقريبًا سهل (1)، واللي في النص متوسط (2)،
/// والأخير صعب (3). جوه كل مستوى الاختيار عشوائي من غير
/// تكرار، لكن ترتيب المستويات نفسه ثابت ومقصود.
Future<List<McqQuestion>> _pickRamp(
  List<McqQuestion> pool,
  int count,
  Random rng,
) async {
  if (count <= 0 || pool.isEmpty) return const [];
  int levelFor(int i) => (3 * i ~/ count + 1).clamp(1, 3);

  final need = <int, int>{1: 0, 2: 0, 3: 0};
  for (var i = 0; i < count; i++) {
    need[levelFor(i)] = need[levelFor(i)]! + 1;
  }
  final byLevel = <int, List<McqQuestion>>{1: [], 2: [], 3: []};
  for (final lvl in const [1, 2, 3]) {
    if (need[lvl] == 0) continue;
    final levelPool = pool.where((q) => q.difficulty == lvl).toList();
    byLevel[lvl]!.addAll(
      await pickFromBank<McqQuestion>(
        levelPool,
        need[lvl]!,
        'lamma_used',
        (q) => q.id,
        rng,
      ),
    );
  }
  // أي مستوى ناقص (بنكه صغير) بنعوّضه من أي مستوى تاني فاضل.
  final have = byLevel.values.fold<int>(0, (s, l) => s + l.length);
  final spare = <McqQuestion>[];
  if (have < count) {
    final chosenIds = {for (final l in byLevel.values) for (final q in l) q.id};
    final rest = pool.where((q) => !chosenIds.contains(q.id)).toList();
    spare.addAll(
      await pickFromBank<McqQuestion>(
        rest,
        count - have,
        'lamma_used',
        (q) => q.id,
        rng,
      ),
    );
  }
  final out = <McqQuestion>[];
  for (var i = 0; i < count; i++) {
    final lvl = levelFor(i);
    if (byLevel[lvl]!.isNotEmpty) {
      out.add(byLevel[lvl]!.removeAt(0));
    } else if (spare.isNotEmpty) {
      out.add(spare.removeAt(0));
    } else {
      final any = [1, 2, 3].where((l) => byLevel[l]!.isNotEmpty).firstOrNull;
      if (any == null) break;
      out.add(byLevel[any]!.removeAt(0));
    }
  }
  return out;
}

Future<List<MostLikelyPrompt>> pickMostLikely(
  List<MostLikelyPrompt> all,
  int count,
  Random rng,
) => pickFromBank<MostLikelyPrompt>(
  all,
  count,
  'lamma_used_ml',
  (x) => x.id,
  rng,
);

Future<List<Dilemma>> pickDilemmas(List<Dilemma> all, int count, Random rng) =>
    pickFromBank<Dilemma>(all, count, 'lamma_used_dil', (x) => x.id, rng);
