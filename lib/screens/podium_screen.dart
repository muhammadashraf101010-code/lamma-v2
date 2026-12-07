// ============================================================
// لمّة — المنصة والألقاب: أعلى 3 على درجات مرتفعة، حفلة ألقاب
// نهاية اللعبة (نفس ألقاب الويب بالحرف)، والترتيب النهائي.
// ============================================================
import 'package:material_ui/material_ui.dart';

import '../game/controller.dart';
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

class PodiumScreen extends StatefulWidget {
  const PodiumScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<PodiumScreen> createState() => _PodiumScreenState();
}

class _PodiumScreenState extends State<PodiumScreen> {
  int _burst = 0;
  bool _fired = false;

  GameController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_fired && mounted) {
        _fired = true;
        setState(() => _burst++);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    final s = _c.gameState ?? const {};
    final standings = _mapsOf(s['standings']);
    final awards = _mapsOf(s['awards']);
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 26, 18, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'النتيجة النهائية 🎊',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.fg,
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _podium(context, standings),
                  const SizedBox(height: 22),
                  for (final a in awards) ...[
                    _awardCard(context, a),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'الترتيب الكامل',
                    style: TextStyle(
                      color: c.fg,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final st in standings) ...[
                    _finalRow(context, st),
                    const SizedBox(height: 7),
                  ],
                  const SizedBox(height: 16),
                  VoiceBar(
                    controller: _c,
                    compact: true,
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 14),
                  if (_c.isHost)
                    GradientButton(
                      kind: GradientButtonKind.gold,
                      minHeight: 62,
                      fontSize: 19,
                      onPressed: () => _c.startGame(_c.settings),
                      child: const Text('نلعب تاني 🔁'),
                    ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => _c.leaveRoom(),
                    child: const Text('ارجع للرئيسية'),
                  ),
                ],
              ),
            ),
            Positioned.fill(child: ConfettiOverlay(burst: _burst)),
          ],
        ),
      ),
    );
  }

  Widget _podium(BuildContext context, List<Map<String, dynamic>> standings) {
    final c = context.lamma;
    if (standings.isEmpty) return const SizedBox.shrink();
    final top = standings.take(3).toList();
    // الترتيب البصري: فضي، ذهبي، برونزي (نفس الويب)
    final order = <Map<String, dynamic>>[
      if (top.length > 1) top[1],
      top[0],
      if (top.length > 2) top[2],
    ];
    // ارتفاعات درجات الويب بالحرف: 110 / 76 / 54.
    double heightOf(int rank) => switch (rank) {
      1 => 110,
      2 => 76,
      _ => 54,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final p in order)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  if (_intOf(p['rank']) == 1)
                    const Text('👑', style: TextStyle(fontSize: 26)),
                  AvatarBall(
                    emoji: p['emoji']?.toString() ?? '🙂',
                    colorHex: p['color']?.toString() ?? '#8a6d3b',
                    size: _intOf(p['rank']) == 1 ? 76 : 62,
                    ring: _intOf(p['rank']) == 1,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p['name']?.toString() ?? '',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.fg,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${p['score']} نقطة',
                    style: TextStyle(
                      color: c.gold,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: heightOf(_intOf(p['rank'])),
                    decoration: BoxDecoration(
                      // درجات الويب: تدرّجات عمودية مش ألوان مسطّحة.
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
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${p['rank']}',
                      style: TextStyle(
                        color: c.goldInk,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _awardCard(BuildContext context, Map<String, dynamic> a) {
    final c = context.lamma;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        // كارت اللقب في v2: كريمي بإطار دهبي.
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.gold, width: 1),
      ),
      child: Row(
        children: [
          Text(
            a['emoji']?.toString() ?? '🏆',
            style: const TextStyle(fontSize: 29),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a['title']?.toString() ?? '',
                  style: TextStyle(
                    color: c.goldDeep,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  a['who']?.toString() ?? '',
                  style: TextStyle(
                    color: c.cardInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  a['detail']?.toString() ?? '',
                  style: TextStyle(color: c.cardSoft, fontSize: 13.5, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _finalRow(BuildContext context, Map<String, dynamic> st) {
    final c = context.lamma;
    final isMe = _c.me?.id == st['id'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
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
            size: 36,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${st['name']}${isMe ? ' (ده انت)' : ''}',
              style: TextStyle(
                color: c.cardInk,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          StreakFlame(streak: _intOf(st['streak'])),
          const SizedBox(width: 8),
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
