// ============================================================
// لمّة — اللوبي: كود الغرفة، اللي داخلين، وإعدادات المضيف
// (تصنيف + عدد الأسئلة + وقت السؤال + مستوى الأسئلة) —
// نفس الويب. الإعدادات بتبدأ من اللي اتختار في شاشة الإنشاء.
// ============================================================
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/sfx.dart';
import '../data/lines.dart';
import '../game/controller.dart';
import '../game/engine.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/voice_bar.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  String _category = 'مختلط';
  int _count = 10;
  int _seconds = 15;
  String _difficulty = 'taste';

  GameController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    // اللوبي بيبدأ بالإعدادات اللي المضيف اختارها في شاشة
    // إنشاء الغرفة، وبيسيبها قابلة للتعديل قبل البدء.
    _category = _c.createSettings.category;
    _count = _c.createSettings.count;
    _seconds = _c.createSettings.seconds;
    _difficulty = _c.createSettings.difficulty;
  }

  /// نسخ حروف الكود بس — من غير أي كلام حواليه.
  Future<void> _copyLobbyCode() async {
    final code = _c.roomCode;
    if (code == null) return;
    Sfx.instance.click();
    try {
      await Clipboard.setData(ClipboardData(text: code));
      _c.toastHandler?.call('اتنسخ الكود 📋 ابعته للعيلة في أي حتة');
    } catch (_) {
      _c.toastHandler?.call('الكود هو: $code — اكتبه وابعته بنفسك 📋');
    }
  }

  /// مشاركة نص الدعوة: سطر قصير والكود لوحده في سطر.
  Future<void> _shareLobbyCode() async {
    final code = _c.roomCode;
    if (code == null) return;
    Sfx.instance.click();
    try {
      await Clipboard.setData(ClipboardData(text: shareTextFor(code)));
      _c.toastHandler?.call('اتنسخ نص الدعوة 📋 ابعته للعيلة في أي حتة');
    } catch (_) {
      _c.toastHandler?.call('الكود هو: $code — اكتبه وابعته بنفسك 📋');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    final players = _c.players;
    final isHost = _c.isHost;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'ده كود الغرفة — ابعتوه للعيلة على الواتساب 👇',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 15),
              ),
              const SizedBox(height: 10),
              Text(
                _c.roomCode ?? '------',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 54,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 11,
                  color: c.gold,
                  shadows: [
                    Shadow(
                      color: c.goldDeep.withValues(alpha: 0.22),
                      blurRadius: 22,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // نفس معاملة شاشة الإنشاء: النسخ = حروف الكود بس،
              // والمشاركة = نص الدعوة والكود لوحده في سطر.
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _copyLobbyCode,
                      child: const Text(
                        '📋 انسخ الكود',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _shareLobbyCode,
                      child: const Text(
                        '📤 شارك الكود',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${players.length} لاعبين معانا في القعدة',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.fg, fontSize: 16),
              ),
              const SizedBox(height: 16),
              // شبكة كروت لاعبين زي الويب: صورة كبيرة والاسم تحتها.
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final p in players)
                    Container(
                      width: 104,
                      padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _c.voice.speakers.contains(p.id)
                              ? c.gold
                              : c.line,
                          width: _c.voice.speakers.contains(p.id) ? 2 : 1,
                        ),
                        boxShadow: _c.voice.speakers.contains(p.id)
                            ? [
                                BoxShadow(
                                  color: c.gold.withValues(alpha: 0.45),
                                  blurRadius: 16,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AvatarBall(
                            emoji: p.emoji,
                            colorHex: p.color,
                            size: 52,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: c.fg,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (p.host)
                            Text(
                              'المضيف 🎤',
                              style: TextStyle(color: c.gold, fontSize: 12.5),
                            ),
                          if (_c.voice.speakers.contains(p.id))
                            Text(
                              'بيتكلم 🎙️',
                              style: TextStyle(
                                color: c.gold,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              VoiceBar(controller: _c),
              const SizedBox(height: 22),
              if (isHost) _hostSettings(context, players.length),
              if (!isHost)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'المضيف بيظبط اللعبة… جهّزوا صباعكم 🎈',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted, fontSize: 15.5),
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => _c.leaveRoom(),
                child: const Text('اخرج من الغرفة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hostSettings(BuildContext context, int playerCount) {
    final c = context.lamma;
    final canStart = playerCount >= 2;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ظبطوا اللعبة على مزاجكم ⚙️',
              style: TextStyle(
                color: c.fg,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            _label(context, 'هنلعب في إيه؟'),
            _dropdown<String>(
              value: _c.categories.contains(_category) ? _category : 'مختلط',
              items: [
                for (final cat in _c.categories)
                  DropdownMenuItem(value: cat, child: Text(cat)),
              ],
              onChanged: (v) => setState(() => _category = v ?? 'مختلط'),
            ),
            const SizedBox(height: 12),
            _label(context, 'هنلعب كام سؤال؟'),
            _dropdown<int>(
              value: _count,
              items: const [
                DropdownMenuItem(
                  value: 10,
                  child: Text('10 أسئلة — لعبة حلوة'),
                ),
                DropdownMenuItem(
                  value: 15,
                  child: Text('15 سؤال — سهرة طويلة'),
                ),
                DropdownMenuItem(
                  value: 20,
                  child: Text('20 سؤال — ماراثون للصبح 🌙'),
                ),
              ],
              onChanged: (v) => setState(() => _count = v ?? 10),
            ),
            const SizedBox(height: 12),
            _label(context, 'كل سؤال وقته قد إيه؟'),
            _dropdown<int>(
              value: _seconds,
              items: const [
                DropdownMenuItem(
                  value: 10,
                  child: Text('10 ثواني ⚡ سرعة البرق'),
                ),
                DropdownMenuItem(
                  value: 15,
                  child: Text('15 ثانية — العادي بتاعنا'),
                ),
                DropdownMenuItem(
                  value: 20,
                  child: Text('20 ثانية 🐢 على مهلنا يا جماعة'),
                ),
              ],
              onChanged: (v) => setState(() => _seconds = v ?? 15),
            ),
            const SizedBox(height: 12),
            _label(context, 'مستوى الأسئلة؟'),
            _dropdown<String>(
              value: _difficulty,
              items: const [
                DropdownMenuItem(
                  value: 'taste',
                  child: Text('على ذوقك 🎲 — خليط من كل المستويات'),
                ),
                DropdownMenuItem(
                  value: 'ramp',
                  child: Text('بالتدرج 📈 — من السهل للصعب'),
                ),
                DropdownMenuItem(value: 'easy', child: Text('سهل 😊')),
                DropdownMenuItem(value: 'medium', child: Text('متوسط 🧠')),
                DropdownMenuItem(value: 'hard', child: Text('صعب 🔥')),
              ],
              onChanged: (v) => setState(() => _difficulty = v ?? 'taste'),
            ),
            const SizedBox(height: 18),
            GradientButton(
              kind: GradientButtonKind.gold,
              minHeight: 62,
              fontSize: 19,
              onPressed: canStart
                  ? () {
                      _c.startGame(
                        GameSettings(
                          category: _category,
                          count: _count,
                          seconds: _seconds,
                          difficulty: _difficulty,
                        ),
                      );
                    }
                  : null,
              child: const Text('يلا نبدأ اللعب 🎉'),
            ),
            const SizedBox(height: 8),
            Text(
              canStart
                  ? 'كله دخل؟ دوس ابدأ وخلي الضحك يشتغل 🔥'
                  : 'محتاجين حد كمان يدخل عشان نبدأ… اللمة بتحلى بالعدد 🎈',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.muted, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(color: context.lamma.muted, fontSize: 14),
      ),
    );
  }

  Widget _dropdown<T>({
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    final c = context.lamma;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.line),
      ),
      child: DropdownButton<T>(
        value: value,
        items: items,
        onChanged: (v) {
          Sfx.instance.click();
          onChanged(v);
        },
        isExpanded: true,
        underline: const SizedBox.shrink(),
        // القائمة المنسدلة لازم تبقى معتمة (أسطح الثيم شفافة زي الويب)
        dropdownColor: Color.alphaBlend(c.surface2, c.bg),
        style: TextStyle(color: c.fg, fontSize: 15),
        iconEnabledColor: c.muted,
      ),
    );
  }
}
