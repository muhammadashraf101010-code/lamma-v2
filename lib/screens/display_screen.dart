// ============================================================
// لمّة — شاشة العرض (تلفزيون/لابتوب): نفس حالات الويب بخط كبير
// كود الغرفة واللي داخلين، السؤال، الكشف، الترتيب، والمنصة.
// الشاشة دي حضورها display: true فمش بتتحسب في اللاعبين.
// ============================================================
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/lines.dart';
import '../game/controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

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

class DisplayScreen extends StatelessWidget {
  const DisplayScreen({super.key, required this.controller});

  final GameController controller;

  GameController get _c => controller;

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    if (_c.fatalDisplayError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _c.fatalDisplayError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.bad, fontSize: 22, height: 1.6),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => _c.leaveRoom(),
                  child: const Text('ارجع للرئيسية'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final s = _c.gameState ?? const {'phase': 'lobby'};
    final phase = s['phase'] as String? ?? 'lobby';
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
              child: Row(
                children: [
                  Text(
                    'لمّة',
                    style: TextStyle(
                      color: c.fg,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'الكود: ${_c.roomCode ?? ''}',
                    style: TextStyle(color: c.muted, fontSize: 17),
                  ),
                  const Spacer(),
                  if (phase == 'question')
                    Text(
                      'أجاب ${_c.metaAnswered} من ${_c.metaTotal} ✋',
                      style: TextStyle(color: c.muted, fontSize: 17),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(30, 16, 30, 30),
                child: switch (phase) {
                  'lobby' => _lobby(context),
                  'getready' => _getReady(context, s),
                  'question' => _question(context, s),
                  'reveal' => _reveal(context, s),
                  'board' => _board(context, s),
                  'podium' => _podium(context, s),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
            if (phase == 'reveal' || phase == 'board')
              Padding(
                padding: const EdgeInsets.fromLTRB(30, 0, 30, 14),
                child: Text(
                  phase == 'reveal'
                      ? 'المضيف هيعرض الترتيب… 🏆'
                      : 'المضيف هيكمّل بينا… 🎈',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.muted, fontSize: 16),
                ),
              ),
              ],
            ),
            PositionedDirectional(
              start: 12,
              top: 12,
              child: IconButton(
                onPressed: () => _c.leaveRoom(),
                icon: Icon(Icons.arrow_back, color: c.muted),
                style: IconButton.styleFrom(
                  backgroundColor: c.surface.withValues(alpha: 0.6),
                ),
                tooltip: 'رجوع',
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// نص السؤال على شاشة العرض: كارت كريمي زي نسخة الموبايل.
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

  Widget _lobby(BuildContext context) {
    final c = context.lamma;
    final players = _c.players;
    return Column(
      children: [
        const SizedBox(height: 16),
        Text(
          'يا عيلة… ادخلوا بالكود ده من موبايلاتكم 👇',
          style: TextStyle(color: c.fg, fontSize: 24),
        ),
        const SizedBox(height: 12),
        Text(
          _c.roomCode ?? '------',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: c.gold,
            fontSize: 88,
            fontWeight: FontWeight.w800,
            letterSpacing: 14,
            shadows: [
              Shadow(
                color: c.goldDeep.withValues(alpha: 0.22),
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${players.length} لاعبين جاهزين للّمة',
          style: TextStyle(color: c.muted, fontSize: 20),
        ),
        const SizedBox(height: 22),
        // كروت لاعبين شبكية زي نسخة الويب (صورة والاسم تحتها).
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            for (final p in players)
              Container(
                width: 128,
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.line),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AvatarBall(emoji: p.emoji, colorHex: p.color, size: 56),
                    const SizedBox(height: 7),
                    Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.fg,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (p.host)
                      Text(
                        'المضيف 🎤',
                        style: TextStyle(color: c.gold, fontSize: 15),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _getReady(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          const Text('🎯', style: TextStyle(fontSize: 70)),
          const SizedBox(height: 16),
          Text(
            'ركّزوا يا جماعة…',
            style: TextStyle(
              color: c.fg,
              fontSize: 38,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'السؤال ${_intOf(s['index']) + 1} من ${_intOf(s['total'])}',
            style: TextStyle(color: c.muted, fontSize: 22),
          ),
        ],
      ),
    );
  }

  Widget _question(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    final type = s['roundType']?.toString() ?? 'mcq';
    final index = _intOf(s['index']);
    final total = _intOf(s['total']);
    final kindLabel = type == 'mcq' ? 'السؤال' : 'الجولة';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              type == 'vote'
                  ? '🗳️ مين أكتر حد...؟'
                  : type == 'dilemma'
                  ? '🤔 تختار إيه ولا إيه؟'
                  : (s['category']?.toString() ?? ''),
              style: TextStyle(color: c.gold, fontSize: 20),
            ),
            Text(
              ' · $kindLabel ${index + 1} من $total · ⏱ ',
              style: TextStyle(color: c.muted, fontSize: 20),
            ),
            _DisplayTimer(
              key: ValueKey('dt-${s['deadline']}'),
              deadline: _intOf(s['deadline']),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _questionCard(
          context,
          type == 'vote'
              ? (s['prompt']?.toString() ?? '')
              : (s['q']?.toString() ?? ''),
          42,
        ),
        const SizedBox(height: 24),
        if (type == 'mcq')
          Wrap(
            spacing: 14,
            runSpacing: 14,
            alignment: WrapAlignment.center,
            children: [
              for (
                var i = 0;
                i < (s['choices'] as List? ?? const []).length;
                i++
              )
                SizedBox(
                  width: 380,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 120),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      // بلاطات العرض في v2: غامقة بإطار بلون الموضع.
                      color: c.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: c.choiceAccents[i % c.choiceAccents.length]
                            .withValues(alpha: 0.5),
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
                            color:
                                c.choiceAccents[i % c.choiceAccents.length],
                            fontSize: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${(s['choices'] as List)[i]}',
                            style: TextStyle(
                              color: c.fg,
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        if (type == 'vote')
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (final o in _mapsOf(s['options']))
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.line, width: 2.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AvatarBall(
                        emoji: o['emoji']?.toString() ?? '🙂',
                        colorHex: o['color']?.toString() ?? '#8a6d3b',
                        size: 44,
                      ),
                      const SizedBox(width: 9),
                      Text(
                        o['name']?.toString() ?? '',
                        style: TextStyle(
                          color: c.fg,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        if (type == 'dilemma')
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _bigOption(context, s['a']?.toString() ?? '', 0)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  width: 56,
                  height: 56,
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
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              Expanded(child: _bigOption(context, s['b']?.toString() ?? '', 2)),
            ],
          ),
        const SizedBox(height: 22),
        Text(
          'المضيف هيظهر الإجابات لما الكل يخلّص 👀',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 17),
        ),
      ],
    );
  }

  Widget _bigOption(BuildContext context, String text, int colorIdx) {
    final c = context.lamma;
    return Container(
      constraints: const BoxConstraints(minHeight: 130),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 26),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: c.choiceAccents[colorIdx % c.choiceAccents.length]
              .withValues(alpha: 0.5),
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
      alignment: Alignment.center,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: c.fg,
          fontSize: 25,
          fontWeight: FontWeight.w700,
          height: 1.45,
        ),
      ),
    );
  }

  Widget _reveal(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    final type = s['roundType']?.toString() ?? 'mcq';
    if (type == 'vote') {
      final winnerIds = [
        for (final e in (s['winnerIds'] as List? ?? const [])) e.toString(),
      ];
      return Column(
        children: [
          _questionCard(context, s['prompt']?.toString() ?? '', 32),
          const SizedBox(height: 24),
          for (final t in _mapsOf(s['tally'])) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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
                    size: 48,
                    ring: winnerIds.contains(t['id']),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 150,
                    child: Text(
                      '${t['name']}${winnerIds.contains(t['id']) ? ' 👑' : ''}',
                      style: TextStyle(
                        color: c.fg,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 18,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: _intOf(t['pct']) / 100),
                        duration: const Duration(milliseconds: 800),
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
                  const SizedBox(width: 12),
                  Text(
                    '${t['pct']}٪',
                    style: TextStyle(
                      color: c.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    ' · ${t['votes']} صوت',
                    style: TextStyle(color: c.muted, fontSize: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      );
    }
    if (type == 'dilemma') {
      final counts = [
        for (final e in (s['counts'] as List? ?? const [])) _intOf(e),
      ];
      final majority = _intOf(s['majority'], -2);
      return Column(
        children: [
          _questionCard(context, s['q']?.toString() ?? '', 32),
          const SizedBox(height: 24),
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
              child: SizedBox(
                height: 84,
                child: Row(
                  children: [
                    Expanded(
                      flex: (_intOf(s['pctA'], 50) * 10).clamp(1, 1000),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: choiceGradient(c, 0),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${s['pctA']}٪',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: (_intOf(s['pctB'], 50) * 10).clamp(1, 1000),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: choiceGradient(c, 2),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${s['pctB']}٪',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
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
          const SizedBox(height: 16),
          Text(
            '▲ ${s['a']} — ${counts.isNotEmpty ? counts[0] : 0} صوت${majority == 0 ? ' 🏆' : ''}',
            style: TextStyle(color: c.fg, fontSize: 20),
          ),
          const SizedBox(height: 8),
          Text(
            '● ${s['b']} — ${counts.length > 1 ? counts[1] : 0} صوت${majority == 1 ? ' 🏆' : ''}',
            style: TextStyle(color: c.fg, fontSize: 20),
          ),
          if (majority == -1) ...[
            const SizedBox(height: 10),
            Text(
              'تعادل! الكل كسبان المرة دي 🤝',
              style: TextStyle(color: c.gold, fontSize: 20),
            ),
          ],
        ],
      );
    }
    // MCQ
    final choices = s['choices'] as List? ?? const [];
    final counts = [
      for (final e in (s['counts'] as List? ?? const [])) _intOf(e),
    ];
    final correctIndex = _intOf(s['correctIndex'], -1);
    final fastest = s['fastest'] is Map
        ? (s['fastest'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : null;
    return Column(
      children: [
        if (fastest != null) ...[
          Text(
            '⚡ أسرع إجابة صح: عاش يا ${fastest['name']}',
            style: TextStyle(color: c.gold, fontSize: 22),
          ),
          const SizedBox(height: 14),
        ],
        _questionCard(context, s['q']?.toString() ?? '', 34),
        const SizedBox(height: 24),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < choices.length; i++)
              SizedBox(
                width: 380,
                child: Opacity(
                  opacity: i == correctIndex ? 1 : 0.42,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 120),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: i == correctIndex ? c.gold : c.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: i == correctIndex
                            ? c.gold
                            : c.choiceAccents[i % c.choiceAccents.length]
                                  .withValues(alpha: 0.5),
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
                            color: i == correctIndex
                                ? c.goldInk
                                : c.choiceAccents[i % c.choiceAccents.length],
                            fontSize: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${choices[i]}',
                            style: TextStyle(
                              color: i == correctIndex ? c.goldInk : c.fg,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: i == correctIndex
                                ? c.goldInk.withValues(alpha: 0.35)
                                : Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${counts.length > i ? counts[i] : 0}',
                            style: TextStyle(
                              color: i == correctIndex ? c.card : c.fg,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _board(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    return Column(
      children: [
        Text(
          'الترتيب 🏆',
          style: TextStyle(
            color: c.fg,
            fontSize: 36,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s['line']?.toString() ?? '',
          style: TextStyle(color: c.muted, fontSize: 20),
        ),
        const SizedBox(height: 20),
        for (final st in _mapsOf(s['standings'])) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardLine),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Text(
                    '${st['rank']}',
                    style: TextStyle(
                      color: c.goldDeep,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                AvatarBall(
                  emoji: st['emoji']?.toString() ?? '🙂',
                  colorHex: st['color']?.toString() ?? '#8a6d3b',
                  size: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    st['name']?.toString() ?? '',
                    style: TextStyle(
                      color: c.cardInk,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                StreakFlame(streak: _intOf(st['streak'])),
                const SizedBox(width: 10),
                CountUpText(
                  value: _intOf(st['score']),
                  style: TextStyle(
                    color: c.cardInk,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
        ],
      ],
    );
  }

  Widget _podium(BuildContext context, Map<String, dynamic> s) {
    final c = context.lamma;
    final standings = _mapsOf(s['standings']);
    final awards = _mapsOf(s['awards']);
    final top = standings.take(3).toList();
    final order = <Map<String, dynamic>>[
      if (top.length > 1) top[1],
      if (top.isNotEmpty) top[0],
      if (top.length > 2) top[2],
    ];
    double heightOf(int rank) => switch (rank) {
      1 => 130,
      2 => 88,
      _ => 62,
    };
    return Column(
      children: [
        Text(
          'النتيجة النهائية 🎊',
          style: TextStyle(
            color: c.fg,
            fontSize: 38,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final p in order)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    children: [
                      if (_intOf(p['rank']) == 1)
                        const Text('👑', style: TextStyle(fontSize: 34)),
                      AvatarBall(
                        emoji: p['emoji']?.toString() ?? '🙂',
                        colorHex: p['color']?.toString() ?? '#8a6d3b',
                        size: _intOf(p['rank']) == 1 ? 76 : 60,
                        ring: _intOf(p['rank']) == 1,
                      ),
                      const SizedBox(height: 7),
                      Text(
                        p['name']?.toString() ?? '',
                        style: TextStyle(
                          color: c.fg,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${p['score']} نقطة',
                        style: TextStyle(
                          color: c.gold,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        height: heightOf(_intOf(p['rank'])),
                        decoration: BoxDecoration(
                          gradient:
                              podiumGradients[_intOf(p['rank'])] ??
                              podiumGradients[3],
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(14),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 28,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        alignment: Alignment.topCenter,
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          '${p['rank']}',
                          style: TextStyle(
                            color: c.goldInk,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        for (final a in awards) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.gold, width: 1),
            ),
            child: Row(
              children: [
                Text(
                  a['emoji']?.toString() ?? '🏆',
                  style: const TextStyle(fontSize: 32),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a['title']?.toString() ?? '',
                        style: TextStyle(
                          color: c.goldDeep,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        a['who']?.toString() ?? '',
                        style: TextStyle(
                          color: c.cardInk,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        a['detail']?.toString() ?? '',
                        style: TextStyle(color: c.cardSoft, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _DisplayTimer extends StatefulWidget {
  const _DisplayTimer({super.key, required this.deadline});

  final int deadline;

  @override
  State<_DisplayTimer> createState() => _DisplayTimerState();
}

class _DisplayTimerState extends State<_DisplayTimer> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.deadline - DateTime.now().millisecondsSinceEpoch;
    final sec = left <= 0 ? 0 : (left / 1000).ceil();
    return Text(
      '$sec',
      style: TextStyle(
        color: context.lamma.gold,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
