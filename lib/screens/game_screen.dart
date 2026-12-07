// ============================================================
// لمّة — شاشة اللعب: استعداد، سؤال (MCQ/تصويت/معضلة)، كشف، ترتيب
// بتعرض حالة المضيف (نفس حمولة الويب) وبتحسب بانر اللاعب محليًا
// من بنوك الجمل — زي نسخة الويب بالحرف.
// ============================================================
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../audio/sfx.dart';
import '../data/lines.dart';
import '../game/controller.dart';
import '../game/engine.dart' show stableSorted;
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/confetti.dart';
import '../widgets/voice_bar.dart';

List<Map<String, dynamic>> _mapsOf(Object? v) {
  if (v is List) {
    return [
      for (final e in v)
        if (e is Map) e.map((k, val) => MapEntry(k.toString(), val)),
    ];
  }
  return const [];
}

int _intOf(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

/// بانر اللاعب المحلي عند الكشف (نص بس في v2 — مفيش نطق).
typedef _PersonalBanner = ({String kind, String text});

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  int _confettiBurst = 0;

  /// مفتاح السؤال اللي وقته خلص (عشان نقفل الاختيارات ونعيد البناء مرة).
  String? _expiredKey;

  GameController get _c => widget.controller;

  void _burst() => setState(() => _confettiBurst++);

  @override
  Widget build(BuildContext context) {
    final s = _c.gameState;
    if (s == null) return const Scaffold(body: SizedBox.shrink());
    final phase = s['phase'] as String? ?? 'getready';
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                VoiceBar(controller: _c, compact: true),
                if (phase == 'question' ||
                    phase == 'reveal' ||
                    phase == 'board')
                  _roundBar(context),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 26),
                    child: switch (phase) {
                      'getready' => _getReady(context, s),
                      'question' => _question(context, s),
                      'reveal' => _reveal(context, s),
                      'board' => _board(context, s),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                ),
              ],
            ),
            Positioned.fill(child: ConfettiOverlay(burst: _confettiBurst)),
          ],
        ),
      ),
    );
  }

  // ---------------- شريط الخروج من الجولة ----------------
  Widget _roundBar(BuildContext context) {
    final c = context.lamma;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Row(
        children: [
          if (_c.isHost)
            GradientButton(
              kind: GradientButtonKind.danger,
              minHeight: 46,
              fontSize: 14.5,
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    content: const Text(
                      'ننهي الجولة دي ونرجّع كلنا على اللوبي؟ 🤔',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('لأ'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('أيوه، ننهي'),
                      ),
                    ],
                  ),
                );
                if (ok ?? false) _c.endRoundToLobby();
              },
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [Text('🚪'), SizedBox(width: 6), Text('إنهاء الجولة')],
              ),
            )
          else
            GradientButton(
              kind: GradientButtonKind.ghost,
              minHeight: 46,
              fontSize: 14.5,
              onPressed: () => _c.leaveRoom(),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('🚪'),
                  SizedBox(width: 6),
                  Text('اخرج من الجولة'),
                ],
              ),
            ),
          const Spacer(),
          Text(
            'غرفة ${_c.roomCode ?? ''}',
            style: TextStyle(color: c.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ---------------- الاستعداد ----------------
  Widget _getReady(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    final index = _intOf(s['index']);
    final total = _intOf(s['total']);
    final category = s['category']?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(
        children: [
          const Text('🎯', style: TextStyle(fontSize: 54)),
          const SizedBox(height: 14),
          Text(
            index == 0
                ? 'ركّزوا يا جماعة… اللعبة هتبدأ! 🎉'
                : 'اللي جاي… شدّوا حيلكم 💪',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.fg,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'السؤال ${index + 1} من $total · ${category == 'مختلط' ? 'من كل حتة شوية' : category}',
            style: TextStyle(color: c.muted, fontSize: 16),
          ),
        ],
      ),
    );
  }

  // ---------------- السؤال ----------------
  Widget _question(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    final type = s['roundType']?.toString() ?? 'mcq';
    final index = _intOf(s['index']);
    final total = _intOf(s['total']);
    final kindLabel = type == 'mcq' ? 'السؤال' : 'الجولة';
    final deadline = _intOf(s['deadline']);
    final qKey = '$index-$deadline';
    final expired =
        _expiredKey == qKey ||
        (deadline > 0 && DateTime.now().millisecondsSinceEpoch >= deadline);
    final locked = expired || _c.myChoice != null || _c.spectating;
    // عدّادات الويب: حبوب (.pill) بسطح فاتح شفاف وإطار خفيف.
    Widget pill(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface2,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(color: c.fg, fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            pill('$kindLabel ${index + 1} من $total'),
            const Spacer(),
            pill('أجاب ${_c.metaAnswered} من ${_c.metaTotal} ✋'),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: _TimerRing(
            key: ValueKey('ring-$index-${s['deadline']}'),
            deadline: deadline,
            durationMs: _intOf(s['durationMs'], 20000),
            onTickSecond: (sec) {
              if (sec <= 5 && sec >= 1 && _c.myChoice == null) {
                Sfx.instance.click();
              }
              if (sec == 0 && _expiredKey != qKey) {
                _expiredKey = qKey;
                if (mounted) setState(() {});
              }
            },
          ),
        ),
        const SizedBox(height: 14),
        if (type == 'vote') ..._voteQuestion(context, s, locked),
        if (type == 'dilemma') ..._dilemmaQuestion(context, s, locked),
        if (type == 'mcq') ..._mcqQuestion(context, s, locked),
        if (_c.spectating) ...[
          const SizedBox(height: 18),
          Text(
            'اللعبة شغالة 🔒 انت دخلت في نص الجيم — اتفرج معانا كده، وهتدخل لاعب من الجيم الجاي',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 15.5),
          ),
        ] else if (_c.myChoice != null) ...[
          const SizedBox(height: 18),
          Text(
            _c.isHost
                ? 'تمام! إجابتك اتسجلت ✓'
                : 'مستنيين المضيف يظهر الإجابات…',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.teal, fontSize: 15.5),
          ),
        ] else if (expired) ...[
          const SizedBox(height: 18),
          Text(
            _c.isHost ? 'انتهى الوقت ⏰' : 'انتهى الوقت ⏰ مستنيين المضيف…',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 15.5),
          ),
        ],
        if (_c.isHost) ...[
          const SizedBox(height: 18),
          _HostControls(key: ValueKey('host-q-$index'), controller: _c),
        ],
      ],
    );
  }

  List<Widget> _mcqQuestion(
    BuildContext context,
    Map<String, dynamic> s,
    bool locked,
  ) {
    final choices = [
      for (final e in (s['choices'] as List? ?? const [])) e.toString(),
    ];
    return [
      _chip(context, s['category']?.toString() ?? ''),
      const SizedBox(height: 10),
      _questionCard(context, s['q']?.toString() ?? '', 30),
      const SizedBox(height: 20),
      // شبكة عمودين زي الويب بالحرف (مش قايمة عمودية).
      for (var r = 0; r < choices.length; r += 2) ...[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _choiceButton(
                  context,
                  index: r,
                  text: choices[r],
                  picked: _c.myChoice == r,
                  dimmed: locked && _c.myChoice != r,
                  onTap: locked ? null : () => _c.answer(r),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: r + 1 < choices.length
                    ? _choiceButton(
                        context,
                        index: r + 1,
                        text: choices[r + 1],
                        picked: _c.myChoice == r + 1,
                        dimmed: locked && _c.myChoice != r + 1,
                        onTap: locked ? null : () => _c.answer(r + 1),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  List<Widget> _voteQuestion(
    BuildContext context,
    Map<String, dynamic> s,
    bool locked,
  ) {
    final c = context.lamma;
    final options = _mapsOf(s['options']);
    return [
      _chip(context, '🗳️ مين أكتر حد...؟'),
      const SizedBox(height: 10),
      _questionCard(context, s['prompt']?.toString() ?? '', 30),
      const SizedBox(height: 20),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final o in options)
            SizedBox(
              width: (MediaQuery.of(context).size.width - 48) / 2,
              child: Material(
                // بلاطة تصويت الويب: سطح فاتح شفاف وإطار خفيف 2.5،
                // والمختارة بإطار دهبي 4 — من غير لون اللاعب.
                color: c.surface2,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: locked ? null : () => _c.answer(o['id'].toString()),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 84),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _c.myChoice == o['id'] ? c.gold : c.line,
                        width: _c.myChoice == o['id'] ? 4 : 2.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        AvatarBall(
                          emoji: o['emoji']?.toString() ?? '🙂',
                          colorHex: o['color']?.toString() ?? '#8a6d3b',
                          size: 44,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${o['name']}${_c.me?.id == o['id'] ? ' (ده انت)' : ''}',
                            style: TextStyle(
                              color: c.fg,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ];
  }

  List<Widget> _dilemmaQuestion(
    BuildContext context,
    Map<String, dynamic> s,
    bool locked,
  ) {
    final c = context.lamma;
    // كروت المعضلة في v2: نفس بلاطات MCQ الغامقة (والمختارة دهبي).
    Widget card(int i, String text) {
      final gi = i == 0 ? 0 : 2;
      final picked = _c.myChoice == i;
      final accent = c.choiceAccents[gi % c.choiceAccents.length];
      return Container(
        constraints: const BoxConstraints(minHeight: 108),
        decoration: BoxDecoration(
          color: picked ? c.gold : c.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: picked ? c.gold : accent.withValues(alpha: 0.5),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: locked ? null : () => _c.answer(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
              child: Center(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: picked ? c.goldInk : c.fg,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return [
      _chip(context, '🤔 تختار إيه ولا إيه؟'),
      const SizedBox(height: 10),
      _questionCard(context, s['q']?.toString() ?? '', 30),
      const SizedBox(height: 18),
      card(0, s['a']?.toString() ?? ''),
      // شارة «أو» في الويب: دايرة دهبية 44 متداخلة فوق الكرتين.
      Transform.translate(
        offset: const Offset(0, -4),
        child: Center(
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: goldGradient,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              'أو',
              style: TextStyle(
                color: c.goldInk,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ),
      Transform.translate(
        offset: const Offset(0, -8),
        child: card(1, s['b']?.toString() ?? ''),
      ),
    ];
  }

  /// نص السؤال في v2: كارت كريمي زي .q-text في الويب.
  Widget _questionCard(BuildContext context, String text, double fontSize) {
    final c = context.lamma;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: c.cardInk,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.55,
        ),
      ),
    );
  }

  /// تصنيف السؤال في الويب: نص دهبي عريض في النص من غير حبّة.
  Widget _chip(BuildContext context, String text) {
    final c = context.lamma;
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: c.gold,
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  /// بلاطة اختيار v2 ‏(.opt-btn): غامقة بسطح وإطار بلون الموضع،
  /// ارتفاع أدنى 96 وradius 22، والمختارة دهبي بنص goldInk.
  Widget _choiceButton(
    BuildContext context, {
    required int index,
    required String text,
    required bool picked,
    required bool dimmed,
    required VoidCallback? onTap,
  }) {
    final c = context.lamma;
    final accent = c.choiceAccents[index % c.choiceAccents.length];
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 96),
        decoration: BoxDecoration(
          color: picked ? c.gold : c.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: picked ? c.gold : accent.withValues(alpha: 0.5),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
              child: Row(
                children: [
                  Text(
                    kShapes[index % kShapes.length],
                    style: TextStyle(
                      color: picked ? c.goldInk : accent,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        color: picked ? c.goldInk : c.fg,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------- الكشف ----------------
  Widget _reveal(BuildContext context, Map<String, dynamic> s) {
    final type = s['roundType']?.toString() ?? 'mcq';
    final index = _intOf(s['index']);
    final banner = _personalBanner(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RevealFx(
          key: ValueKey('fx-$type-$index'),
          controller: _c,
          state: s,
          onConfetti: _burst,
        ),
        if (type == 'vote') ..._voteReveal(context, s, banner),
        if (type == 'dilemma') ..._dilemmaReveal(context, s, banner),
        if (type == 'mcq') ..._mcqReveal(context, s, banner),
        const SizedBox(height: 20),
        if (_c.isHost)
          GradientButton(
            kind: GradientButtonKind.gold,
            minHeight: 62,
            fontSize: 19,
            onPressed: _c.hostShowBoard,
            child: const Text('🏆 عرض الترتيب'),
          )
        else
          Text(
            'مستنيين المضيف يعرض الترتيب…',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.lamma.muted, fontSize: 14.5),
          ),
      ],
    );
  }

  Map<String, dynamic>? _myResult(Map<String, dynamic> s) {
    final me = _c.me;
    if (me == null) return null;
    for (final r in _mapsOf(s['results'])) {
      if (r['id'] == me.id) return r;
    }
    return null;
  }

  /// بيحسب بانر اللاعب المحلي مرة واحدة لكل حالة كشف، عشان
  /// النص اللي يتنطق يكون هو النص المعروض حرفيًا — من غير اختيار
  /// جملة عشوائية تانية للنطق.
  _PersonalBanner _personalBanner(Map<String, dynamic> s) {
    final type = s['roundType']?.toString() ?? 'mcq';
    final mine = _myResult(s);
    final me = _c.me;
    final meId = me?.id ?? '';
    final meName = me?.name ?? '';

    if (type == 'vote') {
      final winnerIds = [
        for (final e in (s['winnerIds'] as List? ?? const [])) e.toString(),
      ];
      final iAmWinner = me != null && winnerIds.contains(me.id);
      if (mine == null && !iAmWinner) {
        return (
          kind: 'spectate',
          text: 'دي نتيجة تصويت العيلة 👀',
        );
      }
      if (iAmWinner) {
        final text =
            GameController.fillName(
              _c.pickLine(kVoteCrownLines, meId, 97),
              meName,
            ) +
            (mine != null && _intOf(mine['gain']) > 0
                ? ' +${mine['gain']} نقطة'
                : '');
        return (
          kind: 'win',
          text: text,
        );
      }
      if (mine != null && _intOf(mine['gain']) > 0) {
        final text =
            '${GameController.fillName(_c.pickLine(kVoteWinLines, meId, 81), meName)} 🎉 +${mine['gain']} نقطة';
        return (kind: 'win', text: text);
      }
      if (mine != null && mine['choice'] != null) {
        final text = GameController.fillName(
          _c.pickLine(kVoteLoseLines, meId, 89),
          meName,
        );
        return (kind: 'lose', text: text);
      }
      const text = 'فاتتك جولة التصويت دي… اللي جاية بتاعتك 💪';
      return (kind: 'lose', text: text);
    }

    if (type == 'dilemma') {
      if (mine == null) {
        return (
          kind: 'spectate',
          text: 'دي نتيجة المعضلة 👀',
        );
      }
      if (_intOf(mine['gain']) > 0) {
        final text =
            '${GameController.fillName(_c.pickLine(kDilemmaWinLines, meId, 103), meName)} 🎉 +${mine['gain']} نقطة';
        return (kind: 'win', text: text);
      }
      if (_intOf(mine['choice'], -1) == -1) {
        const text = 'فاتتك المعضلة دي… الحيرة خدت وقتها وزيادة 😄';
        return (kind: 'lose', text: text);
      }
      final text = GameController.fillName(
        _c.pickLine(kDilemmaLoseLines, meId, 111),
        meName,
      );
      return (kind: 'lose', text: text);
    }

    if (mine == null) {
      return (
        kind: 'spectate',
        text: 'دي كانت الإجابة الصح 👀',
      );
    }
    if (mine['correct'] == true) {
      var text =
          '${GameController.fillName(_c.pickLine(kPraiseLines, meId, 1), meName)} 🎉 +${mine['gain']} نقطة';
      final streakBonus = _intOf(mine['streakBonus']);
      if (streakBonus > 0) {
        text +=
            ' — 🔥 سلسلة ${_intOf(mine['streak'])} صح ورا بعض: +$streakBonus بونص';
      }
      return (kind: 'win', text: text);
    }
    final text = GameController.fillName(
      _c.pickLine(kRoastLines, meId, 41),
      meName,
    );
    return (kind: 'lose', text: text);
  }

  /// بانر النتيجة في v2 ‏(.reveal-banner): كارت كريمي، والفوز
  /// بتدرّج كريمي دهبي وإطار دهبي، وغيره بإطار cardLine.
  Widget _banner(BuildContext context, String kind, String text) {
    final c = context.lamma;
    final isWin = kind == 'win';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: isWin ? null : c.card,
        gradient: isWin
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [const Color(0xFFFBF0CE), c.card],
              )
            : null,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isWin ? c.gold : c.cardLine,
          width: 2,
        ),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: c.cardInk,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          height: 1.6,
        ),
      ),
    );
  }

  List<Widget> _mcqReveal(
    BuildContext context,
    Map<String, dynamic> s,
    _PersonalBanner banner,
  ) {
    final c = context.lamma;
    final choices = [
      for (final e in (s['choices'] as List? ?? const [])) e.toString(),
    ];
    final counts = [
      for (final e in (s['counts'] as List? ?? const [])) _intOf(e),
    ];
    final correctIndex = _intOf(s['correctIndex'], -1);
    final fastest = s['fastest'] is Map
        ? (s['fastest'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : null;
    final results = stableSorted(
      _mapsOf(s['results']),
      (a, b) => _intOf(b['gain']).compareTo(_intOf(a['gain'])),
    );
    return [
      _banner(context, banner.kind, banner.text),
      if (fastest != null && _c.isHost) ...[
        const SizedBox(height: 10),
        // صندوق الأسرع في الويب: خلفية دهبية خفيفة وإطار ونص كبير.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: c.gold.withValues(alpha: 0.09),
            border: Border.all(
              color: c.gold.withValues(alpha: 0.4),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            '⚡ أسرع إجابة صح: عاش يا ${fastest['name']}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.gold,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
      const SizedBox(height: 14),
      _questionCard(context, s['q']?.toString() ?? '', 20),
      const SizedBox(height: 16),
      // بلاطات الكشف في الويب بتفضل في شبكة العمودين نفسها.
      for (var r = 0; r < choices.length; r += 2) ...[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _revealTile(context, r, choices, counts, correctIndex)),
              const SizedBox(width: 12),
              Expanded(
                child: r + 1 < choices.length
                    ? _revealTile(context, r + 1, choices, counts, correctIndex)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      const SizedBox(height: 8),
      ..._whoRows(context, results, (r) {
        final choice = _intOf(r['choice'], -1);
        if (choice == -1) return ('ما لحقش يجاوب', false);
        return r['correct'] == true ? ('صح ✓', true) : ('غلط ✗', false);
      }),
    ];
  }

  /// بلاطة كشف واحدة: الصح بإطار أخضر متوهج وقلبة ثلاثية،
  /// والباقي باهت 0.4 — وعدّاد اللي اختاروها حبّة غامقة برقم بس.
  Widget _revealTile(
    BuildContext context,
    int i,
    List<String> choices,
    List<int> counts,
    int correctIndex,
  ) {
    final tile = _revealChoice(
      context,
      i,
      choices[i],
      counts.length > i ? counts[i] : 0,
      i == correctIndex,
    );
    if (i == correctIndex) return FlipIn(child: tile);
    final c = context.lamma;
    return Opacity(
      opacity: 0.42,
      child: Stack(
        children: [
          tile,
          PositionedDirectional(
            top: 8,
            end: 12,
            child: Text(
              '✗',
              style: TextStyle(
                color: c.fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _revealChoice(
    BuildContext context,
    int i,
    String text,
    int count,
    bool correct,
  ) {
    final c = context.lamma;
    final accent = c.choiceAccents[i % c.choiceAccents.length];
    final ink = correct ? c.goldInk : c.fg;
    return Container(
      constraints: const BoxConstraints(minHeight: 74),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: correct ? c.gold : c.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: correct ? c.gold : accent.withValues(alpha: 0.5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Text(
            kShapes[i % kShapes.length],
            style: TextStyle(
              color: correct ? c.goldInk : accent,
              fontSize: 17,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              color: correct
                  ? c.goldInk.withValues(alpha: 0.35)
                  : Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: correct ? c.card : c.fg,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _voteReveal(
    BuildContext context,
    Map<String, dynamic> s,
    _PersonalBanner banner,
  ) {
    final c = context.lamma;
    final winnerIds = [
      for (final e in (s['winnerIds'] as List? ?? const [])) e.toString(),
    ];
    final tally = _mapsOf(s['tally']);
    final results = stableSorted(
      _mapsOf(s['results']),
      (a, b) => _intOf(b['gain']).compareTo(_intOf(a['gain'])),
    );
    String nameOf(String id) {
      for (final t in tally) {
        if (t['id'] == id) return t['name']?.toString() ?? '؟';
      }
      return '؟';
    }

    return [
      _banner(context, banner.kind, banner.text),
      const SizedBox(height: 14),
      _questionCard(context, s['prompt']?.toString() ?? '', 20),
      const SizedBox(height: 16),
      for (final t in tally) ...[
        // صف نتيجة تصويت الويب: كارت، والشريط ممتلئ بتدرّج دهبي
        // للكل (الفائز كرته متلونة دهبي بس)، والنسبة دهبية عريضة.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: winnerIds.contains(t['id'])
                ? c.gold.withValues(alpha: 0.08)
                : c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: winnerIds.contains(t['id'])
                  ? c.gold.withValues(alpha: 0.45)
                  : c.line,
            ),
          ),
          child: Row(
            children: [
              AvatarBall(
                emoji: t['emoji']?.toString() ?? '🙂',
                colorHex: t['color']?.toString() ?? '#8a6d3b',
                size: 38,
                ring: winnerIds.contains(t['id']),
              ),
              const SizedBox(width: 9),
              SizedBox(
                width: 86,
                child: Text(
                  '${t['name']}${winnerIds.contains(t['id']) ? ' 👑' : ''}',
                  style: TextStyle(
                    color: c.fg,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: _intOf(t['pct']) / 100),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: v.clamp(0, 1),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: goldGradient,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                '${t['pct']}٪',
                style: TextStyle(
                  color: c.gold,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                ' · ${t['votes']} صوت',
                style: TextStyle(color: c.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),
      ],
      const SizedBox(height: 6),
      ..._whoRows(context, results, (r) {
        final choice = r['choice']?.toString();
        if (choice == null) return ('ما صوّتش', false);
        return ('اختار ${nameOf(choice)}', true);
      }),
    ];
  }

  List<Widget> _dilemmaReveal(
    BuildContext context,
    Map<String, dynamic> s,
    _PersonalBanner banner,
  ) {
    final c = context.lamma;
    final counts = [
      for (final e in (s['counts'] as List? ?? const [])) _intOf(e),
    ];
    final majority = _intOf(s['majority'], -2);
    final pctA = _intOf(s['pctA'], 50);
    final results = stableSorted(
      _mapsOf(s['results']),
      (a, b) => _intOf(b['gain']).compareTo(_intOf(a['gain'])),
    );
    final aText = s['a']?.toString() ?? '';
    final bText = s['b']?.toString() ?? '';
    return [
      _banner(context, banner.kind, banner.text),
      const SizedBox(height: 14),
      _questionCard(context, s['q']?.toString() ?? '', 20),
      const SizedBox(height: 16),
      // شريط الانقسام في الويب: radius 16 (مش حبّة)، ارتفاع 56،
      // وتدرّجات نفس كروت الاختيار، وظل تقيل.
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.5, end: pctA / 100),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => SizedBox(
              height: 56,
              child: Row(
                children: [
                  Expanded(
                    flex: maxFlex(v),
                    child: Container(
                      decoration: BoxDecoration(gradient: choiceGradient(c, 0)),
                      alignment: Alignment.center,
                      child: Text(
                        '${(v * 100).round()}٪',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: maxFlex(1 - v),
                    child: Container(
                      decoration: BoxDecoration(gradient: choiceGradient(c, 2)),
                      alignment: Alignment.center,
                      child: Text(
                        '${((1 - v) * 100).round()}٪',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      _splitLegend(
        context,
        '▲',
        aText,
        counts.isNotEmpty ? counts[0] : 0,
        majority == 0,
      ),
      const SizedBox(height: 6),
      _splitLegend(
        context,
        '●',
        bText,
        counts.length > 1 ? counts[1] : 0,
        majority == 1,
      ),
      if (majority == -1) ...[
        const SizedBox(height: 6),
        Text(
          'تعادل! الكل كسبان المرة دي 🤝',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.gold, fontSize: 15),
        ),
      ],
      const SizedBox(height: 10),
      ..._whoRows(context, results, (r) {
        final choice = _intOf(r['choice'], -1);
        if (choice == -1) return ('ما اختارش', false);
        return ('اختار: ${choice == 0 ? aText : bText}', true);
      }),
    ];
  }

  int maxFlex(double v) => (v * 1000).round().clamp(1, 1000);

  /// وسيلة إيضاح الانقسام في الويب: كارت صغير، والأغلبية إطارها
  /// دهبي وعدّادها دهبي عريض.
  Widget _splitLegend(
    BuildContext context,
    String shape,
    String text,
    int votes,
    bool isMajority,
  ) {
    final c = context.lamma;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isMajority ? c.gold.withValues(alpha: 0.45) : c.line,
        ),
      ),
      child: Row(
        children: [
          Text(shape, style: TextStyle(color: c.gold, fontSize: 14)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: c.fg,
                fontSize: 15,
                fontWeight: isMajority ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            '$votes صوت',
            style: TextStyle(
              color: c.gold,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (isMajority) const Text(' 🏆'),
        ],
      ),
    );
  }

  List<Widget> _whoRows(
    BuildContext context,
    List<Map<String, dynamic>> results,
    (String, bool) Function(Map<String, dynamic> r) labelOf,
  ) {
    final c = context.lamma;
    return [
      for (final r in results)
        // صف «مين عمل إيه» في v2: كارت كريمي زي صفوف الترتيب.
        Container(
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardLine),
          ),
          child: Row(
            children: [
              AvatarBall(
                emoji: r['emoji']?.toString() ?? '🙂',
                colorHex: r['color']?.toString() ?? '#8a6d3b',
                size: 36,
              ),
              const SizedBox(width: 9),
              Text(
                '${r['name']}${_c.me?.id == r['id'] ? ' (ده انت)' : ''}',
                style: TextStyle(
                  color: c.cardInk,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              StreakFlame(streak: _intOf(r['streak'])),
              const Spacer(),
              Builder(
                builder: (context) {
                  final (label, ok) = labelOf(r);
                  return Text(
                    label,
                    style: TextStyle(
                      color: ok ? c.good : c.cardSoft,
                      fontSize: 13.5,
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                child: Text(
                  _intOf(r['gain']) > 0 ? '+${r['gain']}' : '',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: c.good,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  // ---------------- الترتيب ----------------
  Widget _board(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    final standings = _mapsOf(s['standings']);
    final isLast = s['isLast'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الترتيب 🏆',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.fg,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          s['line']?.toString() ?? '',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 15),
        ),
        const SizedBox(height: 16),
        for (final st in standings) ...[
          _boardRow(context, st),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 14),
        if (_c.isHost)
          GradientButton(
            kind: GradientButtonKind.gold,
            minHeight: 62,
            fontSize: 19,
            onPressed: _c.hostNext,
            child: Text(isLast ? '🎉 النتيجة النهائية' : '➡️ السؤال اللي بعده'),
          )
        else
          Text(
            'المضيف هيكمّل بينا… 🎈',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 14.5),
          ),
      ],
    );
  }

  Widget _boardRow(BuildContext context, Map<String, dynamic> st) {
    final c = context.lamma;
    final isMe = _c.me?.id == st['id'];
    final move = _intOf(st['move']);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        // صف الترتيب في v2 ‏(.stand-row): كارت كريمي، وصفّي مميز دهبي.
        color: isMe ? const Color(0xFFFBF3D9) : c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isMe ? c.gold : c.cardLine),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '${st['rank']}',
              style: TextStyle(
                color: c.goldDeep,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          AvatarBall(
            emoji: st['emoji']?.toString() ?? '🙂',
            colorHex: st['color']?.toString() ?? '#8a6d3b',
            size: 38,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${st['name']}${isMe ? ' (ده انت)' : ''}',
              style: TextStyle(
                color: c.cardInk,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          StreakFlame(streak: _intOf(st['streak'])),
          const SizedBox(width: 8),
          Text(
            move > 0
                ? '▲$move'
                : move < 0
                ? '▼${-move}'
                : '—',
            style: TextStyle(
              color: move > 0 ? c.good : (move < 0 ? c.bad : c.cardSoft),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 10),
          CountUpText(
            value: _intOf(st['score']),
            style: TextStyle(
              color: c.cardInk,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// تحكم المضيف في مرحلة السؤال: تلميح تقدّم الإجابات لحد ما يكتمل
/// شرط إظهار الإجابات الوحيد (الكل جاوب — واللي ما جاوبش بيتقفل
/// «من غير إجابة» عند انتهاء الوقت فبيكمل المجموعة)، وبعدين الزر.
/// بيعيد بناء نفسه كل 300ms عشان يرصد اكتمال المجموعة لحظيًا.
class _HostControls extends StatefulWidget {
  const _HostControls({super.key, required this.controller});

  final GameController controller;

  @override
  State<_HostControls> createState() => _HostControlsState();
}

class _HostControlsState extends State<_HostControls> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    final ctl = widget.controller;
    if (ctl.canHostReveal) {
      return GradientButton(
        kind: GradientButtonKind.gold,
        minHeight: 62,
        fontSize: 19,
        onPressed: ctl.hostReveal,
        child: const Text('👀 إظهار الإجابات'),
      );
    }
    return Text(
      'في انتظار إجابات الكل… (${ctl.metaAnswered}/${ctl.metaTotal})',
      textAlign: TextAlign.center,
      style: TextStyle(color: c.muted, fontSize: 15),
    );
  }
}

/// مؤقّت الحلقة: خاتم بينقص مع الوقت ورقم الثواني في النص.
class _TimerRing extends StatefulWidget {
  const _TimerRing({
    super.key,
    required this.deadline,
    required this.durationMs,
    required this.onTickSecond,
  });

  final int deadline;
  final int durationMs;
  final void Function(int sec) onTickSecond;

  @override
  State<_TimerRing> createState() => _TimerRingState();
}

class _TimerRingState extends State<_TimerRing> {
  Timer? _timer;
  int _lastSec = -1;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      final sec = _secondsLeft;
      if (sec != _lastSec) {
        _lastSec = sec;
        widget.onTickSecond(sec);
      }
      setState(() {});
    });
  }

  int get _secondsLeft {
    final left = widget.deadline - DateTime.now().millisecondsSinceEpoch;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  double get _frac {
    final left = widget.deadline - DateTime.now().millisecondsSinceEpoch;
    if (widget.durationMs <= 0) return 0;
    return (left / widget.durationMs).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    final danger = _secondsLeft <= 5 && _secondsLeft >= 1;
    // خاتم الويب: 84px، خط 7، مسار أبيض شفاف، وقرص غامق جوه.
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.3),
            ),
          ),
          SizedBox(
            width: 84,
            height: 84,
            child: CircularProgressIndicator(
              value: _frac,
              strokeWidth: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              color: danger ? c.goldLow : c.gold,
            ),
          ),
          Text(
            '$_secondsLeft',
            style: TextStyle(
              color: danger ? c.goldLow : c.fg,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// مؤثرات الكشف لمرة واحدة: أصوات الصح/الغلط بعد الطبلة وكونفيتي الفوز.
class _RevealFx extends StatefulWidget {
  const _RevealFx({
    super.key,
    required this.controller,
    required this.state,
    required this.onConfetti,
  });

  final GameController controller;
  final Map<String, dynamic> state;
  final VoidCallback onConfetti;

  @override
  State<_RevealFx> createState() => _RevealFxState();
}

class _RevealFxState extends State<_RevealFx> {
  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    final s = widget.state;
    final me = c.me;
    if (me == null) return;
    Map<String, dynamic>? mine;
    for (final r in _mapsOf(s['results'])) {
      if (r['id'] == me.id) mine = r;
    }
    final type = s['roundType']?.toString() ?? 'mcq';
    var won = false;
    if (type == 'mcq') {
      won = mine?['correct'] == true;
    } else {
      won = _intOf(mine?['gain']) > 0;
      if (type == 'vote') {
        final winners = [
          for (final e in (s['winnerIds'] as List? ?? const [])) e.toString(),
        ];
        if (winners.contains(me.id)) won = true;
      }
    }
    // المتفرج (مش في النتائج أصلًا) ما بيتلعبش له صوت صح/غلط —
    // هو بيتفرج بس، زي نسخة الويب.
    final didWin = won;
    final isSpectator = mine == null;
    Future<void>.delayed(const Duration(milliseconds: 520), () {
      if (!mounted || isSpectator) return;
      if (didWin) {
        Sfx.instance.correct();
        widget.onConfetti();
      } else {
        Sfx.instance.wrong();
      }
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
