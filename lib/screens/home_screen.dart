// ============================================================
// لمّة v2 — الشاشة الرئيسية: مشاهد داخلية (رئيسي / إنشاء /
// انضمام / فردي) من غير تنقّل بين صفحات. الرئيسية: صورة العيلة
// في كارت كريمي وثلاثة أزرار كبيرة. الإنشاء: الهوية + الكود
// الجاهز + شرائح الإعدادات. الانضمام: الهوية + الكود + خيار
// شاشة العرض. الفردي: الهوية + الإعدادات والبدء ضد ٣ روبوتات.
// الجمل الشخصية نص بس في v2 — مفيش مقاطع صوتية مسجلة هنا.
// ============================================================
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/sfx.dart';
import '../data/lines.dart';
import '../game/controller.dart';
import '../game/engine.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum _HomeView { main, create, join, solo }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  String _emoji = '🦁';
  String _color = '#d9a521';
  bool _muted = Sfx.instance.muted;
  _HomeView _view = _HomeView.main;

  // إعدادات مشتركة بين مشهدي الإنشاء والفردي (آخر اختيار بيكمل).
  String _difficulty = 'taste';
  int _count = 10;
  int _seconds = 15;

  GameController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    final saved = _c.savedIdentity;
    if ((saved['name'] ?? '').isNotEmpty) _nameCtrl.text = saved['name']!;
    if (kEmojis.contains(saved['emoji'])) _emoji = saved['emoji']!;
    if (kColors.contains(saved['color'])) _color = saved['color']!;
    // زر رجوع الجهاز جوّه المشاهد الفرعية بيرجّع خطوة واحدة
    // للرئيسية بدل ما يخرج من التطبيق.
    _c.backInterceptor = () {
      if (_view != _HomeView.main) {
        setState(() => _view = _HomeView.main);
        return true;
      }
      return false;
    };
  }

  @override
  void dispose() {
    _c.backInterceptor = null;
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  bool _validateName() {
    if (_nameCtrl.text.trim().isEmpty) {
      _c.toastHandler?.call('اكتب اسمك الأول يا وحش 😄');
      return false;
    }
    return true;
  }

  void _go(_HomeView view) {
    Sfx.instance.click();
    setState(() => _view = view);
  }

  Future<void> _toggleMute() async {
    await Sfx.instance.setMuted(!Sfx.instance.muted);
    setState(() => _muted = Sfx.instance.muted);
    if (!_muted) Sfx.instance.click();
  }

  /// نسخ الكود: حروف الكود بس، من غير أي كلام حواليه — عشان
  /// يتلزق في خانة الانضمام على طول (طلب أبو وتين).
  Future<void> _copyCreateCode() async {
    Sfx.instance.click();
    final code = _c.ensurePendingCode();
    try {
      await Clipboard.setData(ClipboardData(text: code));
      _c.toastHandler?.call('اتنسخ الكود 📋 ابعته للعيلة في أي حتة');
    } catch (_) {
      _c.toastHandler?.call('الكود هو: $code — اكتبه وابعته بنفسك 📋');
    }
  }

  /// مشاركة الكود: مفيش إضافة مشاركة نظام في المشروع، فالمشاركة
  /// هنا = نسخ نص الدعوة (سطر قصير والكود لوحده في سطر).
  Future<void> _shareCreateCode() async {
    Sfx.instance.click();
    final code = _c.ensurePendingCode();
    try {
      await Clipboard.setData(ClipboardData(text: shareTextFor(code)));
      _c.toastHandler?.call('اتنسخ نص الدعوة 📋 ابعته للعيلة في أي حتة');
    } catch (_) {
      _c.toastHandler?.call('الكود هو: $code — اكتبه وابعته بنفسك 📋');
    }
  }

  /// «تغيير الكود»: كود عيلة ثابت جديد بيحل محل القديم.
  void _changeFamilyCode() {
    Sfx.instance.click();
    _c.changeFamilyCode();
    setState(() {});
  }

  /// «كود جديد للمرة دي»: كود عشوائي للغرفة دي بس.
  void _oneOffCode() {
    Sfx.instance.click();
    _c.useOneOffCode();
    setState(() {});
  }

  /// رجوع الكود الجاهز لكود العيلة الثابت.
  void _backToFamilyCode() {
    Sfx.instance.click();
    _c.useFamilyCode();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 26),
          child: switch (_view) {
            _HomeView.main => _mainView(context),
            _HomeView.create => _createView(context),
            _HomeView.join => _joinView(context),
            _HomeView.solo => _soloView(context),
          },
        ),
      ),
    );
  }

  // ---------------- المشهد الرئيسي ----------------
  Widget _mainView(BuildContext context) {
    final c = context.lamma;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // زرار كتم الصوت في الركن فوق.
            Material(
              color: c.surface,
              shape: CircleBorder(side: BorderSide(color: c.line)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _toggleMute,
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: Center(
                    child: Text(
                      _muted ? '🔇' : '🔊',
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'لمّة',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.w800,
            color: c.gold,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'ليالي الشتا طويلة… بس مع العيلة بتعدّي في ضحكة ❤️',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 18, height: 1.9),
        ),
        const SizedBox(height: 16),
        _familyPhotoCard(context),
        const SizedBox(height: 20),
        GradientButton(
          kind: GradientButtonKind.gold,
          minHeight: 62,
          fontSize: 19,
          onPressed: () => _go(_HomeView.create),
          child: const Text('إنشاء غرفة 🏠'),
        ),
        const SizedBox(height: 12),
        GradientButton(
          kind: GradientButtonKind.ghost,
          minHeight: 62,
          fontSize: 19,
          onPressed: () => _go(_HomeView.join),
          child: const Text('انضمام لغرفة 🔑'),
        ),
        const SizedBox(height: 12),
        GradientButton(
          kind: GradientButtonKind.ghost,
          minHeight: 62,
          fontSize: 19,
          onPressed: () => _go(_HomeView.solo),
          child: const Text('العب لوحدك 🤖'),
        ),
        const SizedBox(height: 18),
        Text(
          'كود واسم وضحكة حلوة ✨',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 13.5),
        ),
      ],
    );
  }

  /// صورة العيلة في كارت كريمي زي .photo-card في الويب v2:
  /// الصورة بتتعرض كاملة من غير قص، وتحتها تعليق جوّه الكارت.
  Widget _familyPhotoCard(BuildContext context) {
    final c = context.lamma;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'assets/images/family.jpg',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'العيلة كلها في لمّة واحدة ❤️',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.cardSoft, fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ---------------- مشهد إنشاء الغرفة ----------------
  Widget _createView(BuildContext context) {
    final c = context.lamma;
    final busy = _c.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _backButton(context),
        const SizedBox(height: 6),
        Text(
          'إعداد الغرفة 🏠',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.fg,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _identitySection(context),
        const SizedBox(height: 16),
        _pendingCodeCard(context),
        const SizedBox(height: 16),
        _settingsCard(context),
        const SizedBox(height: 16),
        GradientButton(
          kind: GradientButtonKind.gold,
          minHeight: 62,
          fontSize: 19,
          onPressed: busy
              ? null
              : () {
                  if (!_validateName()) return;
                  _c.createSettings = GameSettings(
                    count: _count,
                    seconds: _seconds,
                    difficulty: _difficulty,
                  );
                  _c.createRoom(_nameCtrl.text.trim(), _emoji, _color);
                },
          child: const Text('افتح الغرفة وادخل 🚪'),
        ),
        if (busy) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }

  /// كارت الكود الجاهز: الكود بيظهر للمضيف من أول ما يفتح
  /// مشهد الإنشاء — والافتراضي هو كود العيلة الثابت (نفس
  /// الكود كل مرة)؛ يقدر يغيّره نهائيًا، أو ياخد كود للمرة
  /// دي بس، وينسخ حروف الكود بس أو يشارك نص الدعوة.
  Widget _pendingCodeCard(BuildContext context) {
    final c = context.lamma;
    final code = _c.ensurePendingCode();
    final isFamily = _c.isFamilyCodePending;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isFamily ? '🏠 كود العيلة الثابت — هو ده كل مرة' : '🎲 كود للمرة دي بس',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.muted,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              code,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 48,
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
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _copyCreateCode,
                    child: const Text(
                      '📋 انسخ الكود',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _shareCreateCode,
                    child: const Text(
                      '📤 شارك الكود',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _changeFamilyCode,
                    child: const Text(
                      '🔁 تغيير الكود',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _oneOffCode,
                    child: const Text(
                      '🎲 كود جديد للمرة دي',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
            if (!isFamily) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _backToFamilyCode,
                child: const Text(
                  '🏠 ارجع لكود العيلة الثابت',
                  style: TextStyle(fontSize: 13.5),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------- مشهد الانضمام ----------------
  Widget _joinView(BuildContext context) {
    final c = context.lamma;
    final busy = _c.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _backButton(context),
        const SizedBox(height: 6),
        Text(
          'انضمام لغرفة 🔑',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.fg,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _identitySection(context),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _codeCtrl,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (v) {
                    final up = v.toUpperCase();
                    if (up != v) {
                      _codeCtrl.value = _codeCtrl.value.copyWith(
                        text: up,
                        selection: TextSelection.collapsed(offset: up.length),
                      );
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'كود الغرفة',
                    hintText: 'ABC123',
                    counterText: '',
                  ),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(height: 10),
                GradientButton(
                  kind: GradientButtonKind.teal,
                  minHeight: 62,
                  fontSize: 19,
                  onPressed: busy
                      ? null
                      : () {
                          if (_validateName()) {
                            _c.joinRoom(
                              _codeCtrl.text,
                              _nameCtrl.text.trim(),
                              _emoji,
                              _color,
                            );
                          }
                        },
                  child: const Text('عندي كود… دخلّني اللعبة 🚪'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Divider(color: c.line),
        const SizedBox(height: 12),
        GradientButton(
          kind: GradientButtonKind.ghost,
          minHeight: 62,
          fontSize: 19,
          onPressed: busy
              ? null
              : () {
                  final code = _codeCtrl.text.trim();
                  if (code.length == 6) {
                    _c.openDisplay(code);
                  } else {
                    _c.toastHandler?.call('اكتب كود الغرفة الأول 📺');
                  }
                },
          child: const Text('📺 شاشة عرض — وضع التلفزيون'),
        ),
        const SizedBox(height: 8),
        Text(
          'افتحها على التلفزيون: السؤال بيكبر هناك والموبايلات للإجابة بس',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 13),
        ),
        if (busy) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }

  // ---------------- مشهد اللعب الفردي ----------------
  Widget _soloView(BuildContext context) {
    final c = context.lamma;
    final busy = _c.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _backButton(context),
        const SizedBox(height: 6),
        Text(
          'العب لوحدك 🤖',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.fg,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        _identitySection(context),
        const SizedBox(height: 16),
        _settingsCard(context),
        const SizedBox(height: 14),
        Text(
          'هتلعب ضد ٣ روبوتات من العيلة الافتراضية 😄',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 15),
        ),
        const SizedBox(height: 14),
        GradientButton(
          kind: GradientButtonKind.gold,
          minHeight: 62,
          fontSize: 19,
          onPressed: busy
              ? null
              : () async {
                  if (!_validateName()) return;
                  await _c.saveIdentityOnly(
                    _nameCtrl.text.trim(),
                    _emoji,
                    _color,
                  );
                  _c.startSolo(
                    GameSettings(
                      count: _count,
                      seconds: _seconds,
                      difficulty: _difficulty,
                    ),
                  );
                },
          child: const Text('يلا نبدأ 🎉'),
        ),
        if (busy) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }

  // ---------------- عناصر مشتركة ----------------
  Widget _backButton(BuildContext context) {
    final c = context.lamma;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: () {
          Sfx.instance.click();
          setState(() => _view = _HomeView.main);
        },
        child: Text(
          '‹ رجوع',
          style: TextStyle(
            color: c.muted,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  /// قسم الهوية: الاسم + معاينة الأفاتار + منتقي الرمز واللون
  /// (نفس نمط كارت الهوية في الشاشة القديمة).
  Widget _identitySection(BuildContext context) {
    final c = context.lamma;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              maxLength: 16,
              decoration: const InputDecoration(
                labelText: 'هتناديك بإيه في اللعبة؟',
                hintText: 'مثال: أبو أحمد',
                counterText: '',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                AvatarBall(emoji: _emoji, colorHex: _color, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _nameCtrl.text.trim().isEmpty
                            ? 'اسمك هيبان هنا'
                            : _nameCtrl.text.trim(),
                        style: TextStyle(
                          color: c.fg,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'ده شكلك وانت داخل القعدة',
                        style: TextStyle(color: c.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('اختار رمزك', style: TextStyle(color: c.muted, fontSize: 14)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in kEmojis)
                  GestureDetector(
                    onTap: () {
                      Sfx.instance.click();
                      setState(() => _emoji = e);
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _emoji == e ? c.gold : c.line,
                          width: _emoji == e ? 2.2 : 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(e, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('واختار لونك', style: TextStyle(color: c.muted, fontSize: 14)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final col in kColors)
                  GestureDetector(
                    onTap: () {
                      Sfx.instance.click();
                      setState(() => _color = col);
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hexColor(col),
                        border: Border.all(
                          color: _color == col ? c.gold : c.line,
                          width: _color == col ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// كارت الإعدادات: مستوى الأسئلة + عدد الجولات + وقت السؤال.
  Widget _settingsCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Chips<String>(
              label: 'مستوى الأسئلة',
              value: _difficulty,
              options: const [
                ('taste', 'على ذوقك 🎲'),
                ('ramp', 'بالتدرج 📈'),
                ('easy', 'سهل'),
                ('medium', 'متوسط'),
                ('hard', 'صعب'),
              ],
              onChanged: (v) => setState(() => _difficulty = v),
            ),
            const SizedBox(height: 16),
            _Chips<int>(
              label: 'عدد الجولات',
              value: _count,
              options: const [(10, '10'), (15, '15'), (20, '20')],
              onChanged: (v) => setState(() => _count = v),
            ),
            const SizedBox(height: 16),
            _Chips<int>(
              label: 'وقت السؤال',
              value: _seconds,
              options: const [
                (10, '10 ثانية'),
                (15, '15 ثانية'),
                (20, '20 ثانية'),
              ],
              onChanged: (v) => setState(() => _seconds = v),
            ),
          ],
        ),
      ),
    );
  }
}

/// مجموعة شرائح اختيار واحدة: المختار بخلفية دهبية ونص
/// goldInk، وغير المختار بسطح الثيم وإطار line ونص fg.
class _Chips<T> extends StatelessWidget {
  const _Chips({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: TextStyle(color: c.muted, fontSize: 14)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (v, text) in options)
              GestureDetector(
                onTap: () {
                  Sfx.instance.click();
                  onChanged(v);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: v == value ? c.gold : c.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: v == value ? c.gold : c.line,
                    ),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      color: v == value ? c.goldInk : c.fg,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
