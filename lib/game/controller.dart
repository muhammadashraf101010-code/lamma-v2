// ============================================================
// لمّة v2 — متحكم اللعبة: الغرف، اللوبي، محرك المضيف، البوتات
// المضيف بيشغّل المحرك وبيبث الحالة، والباقي بيعرض وبيبعت إجابات.
// إيقاع المضيف (قرار أبو وتين): مفيش أي انتقال تلقائي — زر
// «إظهار الإجابات» للمضيف بس وبيتفتح لحظة ما آخر لاعب نشط
// يجاوب (أو لما وقت السؤال يخلص واللي ما جاوبوش يتقفلوا)،
// وبعدها المضيف بس هو اللي يعرض الترتيب ويقلب للسؤال اللي
// بعده. الجمل الشخصية نص بس في v2 (مفيش مقاطع صوتية مسجلة).
// ============================================================
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart'; // ساعة قابلة للاستبدال في الاختبارات (fakeAsync)
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../audio/sfx.dart';
import '../data/banks.dart';
import '../data/lines.dart';
import '../net/answer_watchdog.dart';
import '../net/room_service.dart';
import '../net/voice_room.dart';
import 'engine.dart';

enum AppScreen { home, lobby, game, podium, display }

class GameController extends ChangeNotifier {
  GameController({Random? rng}) : _rng = rng ?? Random() {
    // أي تغيير في حالة الروم الصوتي (دخول/مايك/متكلمين) يعيد
    // بناء الشاشة الحالية — شبكة اللاعبين بتتلون مع الكلام.
    voice.addListener(notifyListeners);
  }

  final Random _rng;
  final RoomService _room = RoomService();
  final GameEngine _engine = GameEngine();

  /// الروم الصوتي (LiveKit) — إعداداته بتتوصل من AppShell
  /// (ثوابت main.dart)، وحالته منفصلة عن حالة اللعبة تمامًا.
  final VoiceRoomService voice = VoiceRoomService();

  QuestionBanks? banks;
  bool banksReady = false;

  AppScreen screen = AppScreen.home;
  PlayerInfo? me;
  String? roomCode;

  /// كود جاهز من شاشة الإنشاء (الرئيسية): بيتولّد أول ما المضيف
  /// يفتح الشاشة عشان يقدر يشاركه مع العيلة قبل ما يدخل الغرفة
  /// أصلًا — نفس نسخة الويب (pendingCode). وبيتصفّر مع الخروج
  /// من الغرفة، فكل رجوع للرئيسية بيجهّز كود جديد.
  String? pendingCode;
  List<PlayerInfo> roster = [];
  bool demoMode = false;
  bool isDisplay = false;
  bool busy = false;
  String? fatalDisplayError;

  GameSettings settings = const GameSettings();

  /// إعدادات اللعبة اللي المضيف اختارها في شاشة إنشاء الغرفة
  /// (مستوى الأسئلة + عدد الجولات + وقت السؤال): اللوبي بيبدأ
  /// بيها وبيسيبها قابلة للتعديل قبل البدء.
  GameSettings createSettings = const GameSettings();

  /// معترض زر الرجوع من الشاشات الداخلية (شاشة الرئيسية بتركّبه
  /// عشان الرجوع جوّه مشاهدها — إنشاء/انضمام/فردي — يرجّع خطوة
  /// واحدة لعرضها الرئيسي بدل ما يخرج من التطبيق).
  bool Function()? backInterceptor;

  /// آخر حالة لعبة (نفس حمولة الويب) — المضيف بينتجها والكل بيعرضها.
  Map<String, dynamic>? gameState;
  Map<String, dynamic>? lastHostState;
  int metaAnswered = 0;
  int metaTotal = 0;

  /// اختياري الحالي: رقم (MCQ/معضلة) أو id لاعب (تصويت)، null = لسه.
  Object? myChoice;

  /// أنا متفرج في الجيم ده؟ (دخلت بعد ما اللعبة بدأت — قاعدة
  /// الكاهوت): بتتحدد من حقل spectators في حالة المضيف، وبتخلي
  /// شاشة السؤال للفرجة بس من غير إجابة — نفس نسخة الويب.
  bool spectating = false;

  /// رقم السؤال اللي شاشته معروضة عندي دلوقتي — عشان إعادة بث
  /// نفس السؤال (حد دخل في النص والمضيف بعت الحالة تاني) ما
  /// تفكّش اختياري المقفول من تحتيا.
  int? _questionIndex;

  void Function(String msg)? toastHandler;

  // ---------------- الهوية ----------------
  Map<String, String> savedIdentity = {};

  Future<void> init() async {
    await Sfx.instance.init();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('lamma_identity');
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          savedIdentity = decoded.map((k, v) => MapEntry(k, v.toString()));
        }
      }
    } catch (_) {}
    banks = await QuestionBanks.load();
    banksReady = true;
    notifyListeners();
  }

  /// حفظ الهوية بس (اللعب الفردي بيستخدمها قبل ما يبدأ على طول).
  Future<void> saveIdentityOnly(String name, String emoji, String color) =>
      _saveIdentity(name, emoji, color);

  Future<void> _saveIdentity(String name, String emoji, String color) async {
    savedIdentity = {'name': name, 'emoji': emoji, 'color': color};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lamma_identity', jsonEncode(savedIdentity));
    } catch (_) {}
  }

  List<String> get categories {
    final bank = banks?.mcq ?? const <McqQuestion>[];
    final seen = <String>{'مختلط'};
    for (final q in bank) {
      seen.add(q.category);
    }
    return seen.toList();
  }

  List<PlayerInfo> get players => roster.where((p) => !p.display).toList();
  bool get isHost => me?.host ?? false;

  void _toast(String msg) => toastHandler?.call(msg);

  static String _uid() {
    final r = Random.secure();
    String hex(int n) =>
        List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-a${hex(3)}-${hex(12)}';
  }

  String? _pid;

  /// معرّف ثابت طوال جلسة التطبيق (نفس myPid في نسخة الويب):
  /// بيتولّد مرة واحدة وبيتستخدم في كل محاولات الإنشاء
  /// والدخول والعرض، فأي إعادة محاولة بتستبدل حضورها القديم
  /// بدل ما تسيب «شبح» بنفس الاسم في الغرفة.
  String get _myPid => _pid ??= _uid();

  /// مراقب وصول إجابتي عند المضيف (للضيوف بس).
  final AnswerWatchdog _watchdog = AnswerWatchdog();

  /// إجابتي اتبعتت ولسه مستنية تأكيد وصولها عند المضيف؟
  bool get answerPending => _watchdog.hasPending;

  static String _genCode(Random rng) {
    var c = '';
    for (var i = 0; i < 6; i++) {
      c += kCodeChars[rng.nextInt(kCodeChars.length)];
    }
    return c;
  }

  /// الكود الجاهز المعروض في شاشة الإنشاء: بيتولّد مرة واحدة
  /// وبيفضل ثابت طول ما المضيف بيظبط وبيشارك، لحد ما يدوّره
  /// بنفسه أو يخرج من غرفة ويرجع.
  String ensurePendingCode() => pendingCode ??= _genCode(_rng);

  /// زر «كود جديد»: تدوير الكود الجاهز قبل فتح الغرفة.
  void refreshPendingCode() {
    pendingCode = _genCode(_rng);
    notifyListeners();
  }

  // ---------------- الدخول والخروج ----------------
  Future<void> createRoom(String name, String emoji, String color) async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      await _saveIdentity(name, emoji, color);
      me = PlayerInfo(
        id: _myPid,
        name: name,
        emoji: emoji,
        color: color,
        host: true,
      );
      // الغرفة بتتفتح بالكود الجاهز اللي المضيف شاركه خلاص —
      // مش بكود جديد بيتولّد لحظة الضغط (نفس نسخة الويب).
      roomCode = pendingCode ?? _genCode(_rng);
      demoMode = false;
      isDisplay = false;
      await _room.join(
        code: roomCode!,
        me: me!,
        onRoster: _onRoster,
        onState: _applyState,
        onMeta: _applyMeta,
        onAnswer: _onAnswerBroadcast,
        onJoin: _onPeerJoin,
      );
      Sfx.instance.click();
      screen = AppScreen.lobby;
    } catch (_) {
      // أي محاولة فاشلة ما تسيبش اتصال حي ولا حضور شبح ورانا
      await _room.killConnection();
      _toast(kNetErrorMsg);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> joinRoom(
    String code,
    String name,
    String emoji,
    String color,
  ) async {
    if (busy) return;
    final clean = code.trim().toUpperCase();
    if (clean.length != 6) {
      _toast('الكود ٦ حروف يا جماعة… راجعوه كده على مهلكم 😄');
      return;
    }
    busy = true;
    notifyListeners();
    try {
      await _saveIdentity(name, emoji, color);
      me = PlayerInfo(id: _myPid, name: name, emoji: emoji, color: color);
      roomCode = clean;
      demoMode = false;
      isDisplay = false;
      await _room.join(
        code: clean,
        me: me!,
        onRoster: _onRoster,
        onState: _applyState,
        onMeta: _applyMeta,
        onAnswer: _onAnswerBroadcast,
        onJoin: _onPeerJoin,
      );
      if (!await _waitForHost()) {
        _toast(
          'الغرفة دي مش موجودة 👀 اتأكدوا من الكود… يمكن المضيف لسه ما فتحهاش',
        );
        await leaveRoom();
        return;
      }
      Sfx.instance.click();
      screen = AppScreen.lobby;
    } catch (_) {
      await _room.killConnection();
      _toast(kNetErrorMsg);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> _waitForHost([int ms = 4500]) async {
    final t0 = clock.now().millisecondsSinceEpoch;
    while (clock.now().millisecondsSinceEpoch - t0 < ms) {
      if (roster.any((p) => p.host)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return roster.any((p) => p.host);
  }

  Future<void> openDisplay(String code) async {
    if (busy) return;
    final clean = code.trim().toUpperCase();
    if (clean.length != 6) {
      _toast('الكود ٦ حروف… راجعوه كده 😄');
      return;
    }
    busy = true;
    notifyListeners();
    try {
      me = PlayerInfo(
        id: _myPid,
        name: 'شاشة العرض',
        emoji: '📺',
        color: '#333333',
        display: true,
      );
      roomCode = clean;
      demoMode = false;
      isDisplay = true;
      fatalDisplayError = null;
      gameState = {'phase': 'lobby'};
      await _room.join(
        code: clean,
        me: me!,
        onRoster: _onRoster,
        onState: _applyState,
        onMeta: _applyMeta,
        onAnswer: _onAnswerBroadcast,
      );
      screen = AppScreen.display;
    } catch (_) {
      fatalDisplayError =
          'مش عارفين نوصّل للغرفة 😅\nاتأكدوا من النت ومن الكود وحاولوا تاني.';
      screen = AppScreen.display;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// اللعب الفردي: أنا + ٣ روبوتات (نفس قايمة الويب v2)،
  /// واللعبة بتبدأ على طول بالإعدادات اللي اخترتها من شاشة
  /// «العب لوحدك» — من غير لوبي. اللاعب هنا هو المضيف فعليًا:
  /// نفس أزرار إظهار الإجابات والترتيب والتقليب بتاعة المضيف.
  Future<void> startSolo(GameSettings soloSettings) async {
    if (banks == null) return;
    demoMode = true;
    isDisplay = false;
    final name = savedIdentity['name'];
    me = PlayerInfo(
      id: _uid(),
      name: (name == null || name.isEmpty) ? 'انت' : name,
      emoji: savedIdentity['emoji'] ?? '🦁',
      color: savedIdentity['color'] ?? '#E3B75C',
      host: true,
    );
    roomCode = 'DEMO';
    roster = [
      me!,
      for (var i = 0; i < 3; i++)
        PlayerInfo(
          id: 'bot$i',
          name: kBots[i]['name']!,
          emoji: kBots[i]['emoji']!,
          color: kBots[i]['color']!,
          bot: true,
        ),
    ];
    Sfx.instance.click();
    notifyListeners();
    await startGame(soloSettings);
  }

  /// دخول الروم الصوتي من اللوبي أو شاشة اللعب — نفس بوابات
  /// نسخة الويب: شاشة العرض ما تدخلش أبدًا، والديمو مالوش روم،
  /// ولو التفعيل لسه ما اتظبطش بنقول «هيتفعل قريب» وخلاص.
  Future<void> joinVoice() async {
    if (isDisplay || voice.joined || voice.busy) return;
    if (demoMode) {
      _toast('الروم الصوتي للغرف الأونلاين مع العيلة 🎙️');
      return;
    }
    final code = roomCode;
    final meNow = me;
    if (code == null || meNow == null) return;
    final result = await voice.join(
      code: code,
      identity: meNow.id,
      name: meNow.name,
    );
    switch (result) {
      case VoiceJoinResult.joined:
        Sfx.instance.click();
        _toast('دخلت الروم الصوتي 🎙️ اتكلم براحتك');
      case VoiceJoinResult.notConfigured:
        _toast('الروم الصوتي هيتفعل قريب 🎙️');
      case VoiceJoinResult.failed:
        _toast('الروم الصوتي مش راضي يدخل دلوقتي 😅 جرّب تاني كمان شوية');
    }
  }

  Future<void> leaveRoom() async {
    _stopEngine();
    _watchdog.clear();
    await voice.leave();
    // الخروج بيقطع الاتصال بالكامل زي نسخة الويب — ما يفضلش
    // حضور حي ورانا في الغرفة اللي سيبناها.
    if (!demoMode) await _room.killConnection();
    roster = [];
    roomCode = null;
    pendingCode = null; // الكود الجاهز بيتصفّر: الرجوع بيجهّز غيره
    demoMode = false;
    isDisplay = false;
    gameState = null;
    lastHostState = null;
    if (me != null) {
      me = PlayerInfo(
        id: me!.id,
        name: me!.name,
        emoji: me!.emoji,
        color: me!.color,
        bot: me!.bot,
      );
    }
    screen = AppScreen.home;
    notifyListeners();
  }

  // ---------------- أحداث الغرفة ----------------
  void _onRoster(List<PlayerInfo> list) {
    roster = list;
    if (isHost) _engine.syncPlayers(roster, running: _running);
    notifyListeners();
  }

  void _onPeerJoin() {
    // لاعب دخل في نص اللعبة؟ ابعتله الحالة الحالية عشان يلحقنا
    // (قايمة المتفرجين بتتجدد لحظة البث — اللي دخل يشوف دوره صح)
    if (isHost && lastHostState != null && !demoMode) {
      Timer(const Duration(milliseconds: 700), () {
        final state = lastHostState;
        if (state == null) return;
        _room.broadcast('state', {
          ...state,
          'spectators': _running
              ? [..._engine.spectators]
              : <String>[],
        });
      });
    }
  }

  void _onAnswerBroadcast(Map<String, dynamic> p) {
    if (!isHost) return;
    final pid = p['playerId']?.toString();
    final rawChoice = p['choice'];
    final elapsed = (p['elapsedMs'] as num?)?.toInt() ?? _durationMs;
    if (pid == null || rawChoice == null) return;
    final Object choice = rawChoice is num
        ? rawChoice.toInt()
        : rawChoice.toString();
    // رقم السؤال اللي الإجابة دي تخصه — ممكن يبقى غايب من
    // نسخ قديمة، وساعتها بنقبلها زي نسخة الويب بالظبط.
    final index = (p['index'] as num?)?.toInt();
    _collectAnswer(pid, choice, elapsed, index: index);
  }

  void _applyMeta(Map<String, dynamic> m) {
    metaAnswered = (m['answered'] as num?)?.toInt() ?? metaAnswered;
    metaTotal = (m['total'] as num?)?.toInt() ?? metaTotal;
    // تأكيد وصول إجابتي عند المضيف؟ يبقى خلاص، مفيش إعادة إرسال
    final myId = me?.id;
    if (myId != null) _watchdog.checkMeta(m['ids'], myId);
    notifyListeners();
  }

  // ---------------- محرك المضيف ----------------
  final List<Timer> _timers = [];
  List<RoundDef> _rounds = [];
  int _idx = -1;
  int _durationMs = 20000;
  int _deadlineMs = 0;
  String _phase = 'lobby';
  bool _running = false;

  void _later(void Function() fn, int ms) {
    _timers.add(Timer(Duration(milliseconds: ms), fn));
  }

  void _clearTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _stopEngine() {
    _running = false;
    _clearTimers();
  }

  void _emit(Map<String, dynamic> state) {
    _phase = state['phase'] as String;
    // كل حالة بتتبعت فيها قايمة المتفرجين الحالية (حقل إضافي —
    // النسخ القديمة بتتجاهله) — نفس emitState في نسخة الويب.
    state['spectators'] = _running
        ? [..._engine.spectators]
        : <String>[];
    lastHostState = state;
    if (!demoMode) _room.broadcast('state', state);
    _applyState(state);
  }

  Future<void> startGame(GameSettings newSettings) async {
    if (!isHost || banks == null) return;
    settings = newSettings;
    _engine.syncPlayers(roster);
    // تنضيف أي لاعب شبح مش موجود في قايمة الحضور الحالية قبل
    // ما نبدأ — نفس نسخة الويب.
    _engine.prunePlayers({
      for (final p in roster)
        if (!p.display) p.id,
    });
    _engine.spectators.clear(); // جيم جديد: مفيش متفرجين — كل اللي في الغرفة لاعيبة
    _engine.resetScores();
    _rounds = debugRoundsOverride ?? await buildRounds(banks!, settings, _rng);
    _durationMs = settings.seconds * 1000;
    _idx = -1;
    _running = true;
    if (_rounds.isEmpty) {
      _toast('الأسئلة خلصت من عندنا 😅 جرّبوا تاني');
      return;
    }
    Sfx.instance.cheer();
    _emit({
      'phase': 'getready',
      'index': 0,
      'total': _rounds.length,
      'category': _rounds[0].category,
    });
    _later(_nextQuestion, 2400);
  }

  void _nextQuestion() {
    if (!_running) return;
    _idx++;
    if (_idx >= _rounds.length) {
      _showPodium();
      return;
    }
    _engine.syncPlayers(roster, running: true);
    final round = _rounds[_idx];
    _durationMs = round.durationMs;
    _engine.startRound(_engine.players.values.map((p) => p.info).toList());
    final deadline = clock.now().millisecondsSinceEpoch + _durationMs;
    _deadlineMs = deadline;
    final base = <String, dynamic>{
      'phase': 'question',
      'index': _idx,
      'total': _rounds.length,
      'deadline': deadline,
      'durationMs': _durationMs,
      'answered': 0,
      'playerCount': _engine.players.length,
    };
    if (round.type == 'vote') {
      _emit({
        ...base,
        'roundType': 'vote',
        'category': round.category,
        'prompt': round.ml!.prompt,
        'options': [for (final o in _engine.voteOptions) o.toOption()],
      });
    } else if (round.type == 'dilemma') {
      _emit({
        ...base,
        'roundType': 'dilemma',
        'category': round.category,
        'q': round.dilemma!.q,
        'a': round.dilemma!.a,
        'b': round.dilemma!.b,
      });
    } else {
      _emit({
        ...base,
        'roundType': 'mcq',
        'category': round.mcq!.category,
        'q': round.mcq!.q,
        'choices': round.mcq!.choices,
      });
    }
    if (demoMode) _scheduleBots(round);
    // مفيش كشف تلقائي أبدًا: السؤال بيضل مفتوح لحد ما المضيف يضغط
    // «إظهار الإجابات» بنفسه (hostReveal). وآخر موعد للإجابات هو
    // الـdeadline (+400ms سماحية شبكة زي قفل الويب): اللي ما
    // جاوبش لحد ساعتها بيتقفل «من غير إجابة» فتكتمل المجموعة.
    final idx = _idx;
    _later(() => _closeUnanswered(idx), _durationMs + 400);
  }

  /// اللاعبون «النشطون» دلوقتي: لاعيبة الجيم اللي حضورهم موجود
  /// في الغرفة فعلًا. عدّاد «الكل جاوب» بيتحسب عليهم بس — لاعب
  /// فصل في النص ما يعلّقش الكشف على الكل، والمتفرجين مش
  /// لاعيبة أصلًا فمش داخلين الحساب — نفس نسخة الويب.
  int _activePlayerCount() {
    if (demoMode) return _engine.players.length;
    final present = {
      for (final p in roster)
        if (!p.display) p.id,
    };
    var n = 0;
    for (final id in _engine.players.keys) {
      if (present.contains(id)) n++;
    }
    return n == 0 ? _engine.players.length : n;
  }

  /// هل كل لاعب نشط كمّل الجولة دي (جاوب بنفسه أو اتقفل عليه
  /// «من غير إجابة» عند انتهاء الوقت)؟
  bool _activeAnswered() {
    if (demoMode) {
      return _engine.completedCount >= _engine.players.length;
    }
    final present = {
      for (final p in roster)
        if (!p.display) p.id,
    };
    var any = false;
    for (final id in _engine.players.keys) {
      if (!present.contains(id)) continue;
      any = true;
      if (!_engine.answers.containsKey(id) &&
          !_engine.noAnswerClosed.contains(id)) {
        return false;
      }
    }
    return any;
  }

  Map<String, dynamic> _answersMeta() => {
    'answered': _engine.completedCount,
    'total': _activePlayerCount(),
    'ids': _engine.answeredIds,
  };

  /// قفل اللي ما جاوبوش عند انتهاء وقت السؤال: صفر نقطة وبيتحسبوا
  /// مكتملين، فدي الطريقة الوحيدة اللي بيها مجموعة «الكل جاوب»
  /// تكتمل عند انتهاء الوقت — وساعتها بس زر الكشف بيبقى متاح.
  /// [idx] هو رقم السؤال اللي المؤقّت ده اتجدول عشانه: مؤقّت
  /// سؤال قديم ما يقفلش سؤال جديد بدأ بعده (نفس حارس الويب).
  void _closeUnanswered(int idx) {
    if (!_running || _phase != 'question' || idx != _idx) return;
    if (_engine.closeUnanswered() == 0) return;
    final meta = _answersMeta();
    if (!demoMode) _room.broadcast('meta', meta);
    _applyMeta(meta);
  }

  void _collectAnswer(
    String playerId,
    Object choice,
    int elapsedMs, {
    int? index,
  }) {
    if (!_running || _phase != 'question') return;
    // إجابة واصلة برقم سؤال غير السؤال الحالي (إعادة إرسال
    // متأخرة من مراقب الإجابة مثلًا) بتتجاهل تمامًا — ما
    // تلوّثش الجولة الشغالة ولا تحجز مكان اللاعب فيها فتضيّع
    // إجابته الحقيقية بقاعدة «أول إجابة تثبت». الإجابات من
    // غير رقم (نسخ قديمة) بتتقبل زي نسخة الويب بالظبط.
    if (index != null && index != _idx) return;
    // الإجابات بتتقفل لما الوقت يخلص (مع سماحية وصول الشبكة زي قفل
    // نسخة الويب التلقائي عند +400ms) — بعد كده أي إجابة متأخرة بتترفض.
    if (clock.now().millisecondsSinceEpoch > _deadlineMs + 400) return;
    final ok = _engine.collectAnswer(playerId, choice, elapsedMs, _durationMs);
    if (!ok) return;
    final meta = _answersMeta();
    if (!demoMode) _room.broadcast('meta', meta);
    _applyMeta(meta);
    // حتى لو الكل جاوب، مفيش انتقال تلقائي — المضيف هو اللي بيقرر.
  }

  // ---------------- تحكم المضيف اليدوي في المراحل ----------------
  /// الكل جاوب/صوّت في السؤال الحالي؟
  bool get allAnswered => metaTotal > 0 && metaAnswered >= metaTotal;

  /// وقت السؤال الحالي خلص؟ (من نفس deadline اللي في الحالة)
  bool get questionTimeUp {
    final s = gameState;
    if (s == null || s['phase'] != 'question') return false;
    final d = (s['deadline'] as num?)?.toInt() ?? 0;
    return d > 0 && clock.now().millisecondsSinceEpoch >= d;
  }

  /// زر «إظهار الإجابات» بيظهر للمضيف في حالة واحدة بس: الكل
  /// جاوب فعليًا — وبيبقى متاح في نفس لحظة تسجيل آخر إجابة.
  /// الحساب عند المضيف بيتم على اللاعبين النشطين بس
  /// (_activeAnswered): لاعب فصل في النص ما يعلّقش الزر.
  /// انتهاء الوقت لوحده ما بيفتحش الكشف أبدًا؛ هو بس بيقفل
  /// اللي ما جاوبوش «من غير إجابة» (_closeUnanswered) فتكتمل
  /// المجموعة بالطريقة دي.
  bool get canHostReveal =>
      isHost && gameState?['phase'] == 'question' && _activeAnswered();

  /// المضيف بيظهر الإجابات (من مرحلة السؤال وبشرط اكتمال
  /// الإجابات بس).
  void hostReveal() {
    if (!canHostReveal) return;
    Sfx.instance.click();
    _closeQuestion();
  }

  /// المضيف بيعرض الترتيب (من مرحلة الكشف بس).
  void hostShowBoard() {
    if (!isHost || _phase != 'reveal') return;
    Sfx.instance.click();
    _showBoard();
  }

  void _closeQuestion() {
    if (!_running || _phase != 'question') return;
    final round = _rounds[_idx];
    if (round.type == 'vote') {
      final r = _engine.closeVote();
      _emit({
        'phase': 'reveal',
        'roundType': 'vote',
        'index': _idx,
        'total': _rounds.length,
        'prompt': round.ml!.prompt,
        'tally': r['tally'],
        'winnerIds': r['winnerIds'],
        'results': r['results'],
      });
    } else if (round.type == 'dilemma') {
      final r = _engine.closeDilemma();
      _emit({
        'phase': 'reveal',
        'roundType': 'dilemma',
        'index': _idx,
        'total': _rounds.length,
        'q': round.dilemma!.q,
        'a': round.dilemma!.a,
        'b': round.dilemma!.b,
        'counts': r['counts'],
        'pctA': r['pctA'],
        'pctB': r['pctB'],
        'majority': r['majority'],
        'results': r['results'],
      });
    } else {
      final r = _engine.closeMcq(round, _durationMs);
      _emit({
        'phase': 'reveal',
        'roundType': 'mcq',
        'index': _idx,
        'total': _rounds.length,
        'q': round.mcq!.q,
        'choices': round.mcq!.choices,
        'correctIndex': round.mcq!.answer,
        'counts': r['counts'],
        'results': r['results'],
        'fastest': r['fastest'],
      });
    }
    // الكشف بيضل معروض لحد ما المضيف يضغط «عرض الترتيب» (hostShowBoard).
  }

  void _showBoard() {
    if (!_running) return;
    final st = _engine.standingsWire();
    _engine.commitRanks(st);
    _emit({
      'phase': 'board',
      'index': _idx,
      'total': _rounds.length,
      'standings': st,
      'isLast': _idx >= _rounds.length - 1,
      'line': kHostLines[_rng.nextInt(kHostLines.length)],
    });
  }

  void hostNext() {
    if (!isHost || _phase != 'board') return;
    Sfx.instance.click();
    if (_idx >= _rounds.length - 1) {
      _showPodium();
    } else {
      _emit({
        'phase': 'getready',
        'index': _idx + 1,
        'total': _rounds.length,
        'category': _rounds[_idx + 1].category,
      });
      _later(_nextQuestion, 1700);
    }
  }

  void _showPodium() {
    if (!_running) return;
    _running = false;
    final st = _engine.standingsWire();
    final awards = _engine.computeAwards(_rounds.length);
    _emit({'phase': 'podium', 'standings': st, 'awards': awards});
  }

  /// إنهاء الجولة من عند المضيف: رجوع كل الشاشات للوبي.
  void endRoundToLobby() {
    if (!isHost) return;
    _stopEngine();
    // اللعبة وقفت: المتفرجين بيترقّوا لاعيبة للجيم الجاي
    _engine.syncPlayers(roster);
    _phase = 'lobby';
    final state = <String, dynamic>{'phase': 'lobby'};
    lastHostState = state;
    if (!demoMode) _room.broadcast('state', state);
    _applyState(state);
    Sfx.instance.click();
  }

  // ---------------- البوتات (الوضع التجريبي) ----------------
  void _scheduleBots(RoundDef round) {
    for (final bot in roster.where((p) => p.bot)) {
      final delay = 1500 + _rng.nextDouble() * max(1000, _durationMs - 3000);
      final delayMs = delay.round();
      _later(() {
        if (_phase != 'question') return;
        if (round.type == 'vote') {
          final opts = _engine.voteOptions;
          if (opts.isEmpty) return;
          final target = _rng.nextDouble() < 0.12
              ? bot.id
              : opts[_rng.nextInt(opts.length)].id;
          _collectAnswer(bot.id, target, delayMs);
        } else if (round.type == 'dilemma') {
          _collectAnswer(bot.id, _rng.nextDouble() < 0.55 ? 0 : 1, delayMs);
        } else {
          final correct = _rng.nextDouble() < 0.62;
          var choice = correct ? round.mcq!.answer : _rng.nextInt(4);
          if (choice == round.mcq!.answer && !correct) {
            choice = (round.mcq!.answer + 1) % 4;
          }
          _collectAnswer(bot.id, choice, delayMs);
        }
      }, delayMs);
    }
  }

  // ---------------- عرض الحالة عند اللاعبين ----------------
  void _applyState(Map<String, dynamic> s) {
    gameState = s;
    final phase = s['phase'] as String?;
    // هل أنا متفرج في الجيم ده؟ بتتحدد من قايمة المتفرجين في
    // حالة المضيف (المضيف وشاشة العرض عمرهم ما بيبقوا متفرجين)
    final specs = s['spectators'];
    final myId = me?.id;
    spectating =
        !isHost &&
        !isDisplay &&
        myId != null &&
        specs is List &&
        specs.any((e) => e.toString() == myId);
    if (phase == 'question') {
      // سؤال جديد غير اللي إجابتي المعلّقة تخصه؟ بتتلغي خلاص
      final idx = (s['index'] as num?)?.toInt();
      if (idx != null) _watchdog.onQuestionIndex(idx);
      // إعادة بث لنفس السؤال (حد دخل في النص والمضيف بعت
      // الحالة تاني): اختياري المقفول يفضل زي ما هو — الشاشة
      // ما تتفكش من تحتيا. سؤال جديد فعلًا: بنبدأ من الصفر.
      if (idx == null || idx != _questionIndex) {
        myChoice = null;
        _questionIndex = idx;
      }
      metaAnswered = 0;
      metaTotal = (s['playerCount'] as num?)?.toInt() ?? players.length;
      screen = AppScreen.game;
    } else if (phase == 'getready' || phase == 'reveal' || phase == 'board') {
      // أول ما الكشف/الترتيب يوصل، أي إجابة معلّقة عندي خلاص
      // انتهت — مفيش إعادة إرسال من المراقب تعبر لمرحلة تانية
      if (phase == 'reveal' || phase == 'board') _watchdog.clear();
      if (!isDisplay) screen = AppScreen.game;
    } else if (phase == 'podium') {
      _watchdog.clear();
      if (!isDisplay) screen = AppScreen.podium;
      Sfx.instance.cheer();
    } else if (phase == 'lobby') {
      _watchdog.clear();
      _questionIndex = null;
      myChoice = null;
      if (!isDisplay && screen != AppScreen.home) screen = AppScreen.lobby;
    }
    if (phase == 'reveal') Sfx.instance.drumroll();
    notifyListeners();
  }

  /// إجابتي: رقم اختيار أو id لاعب في التصويت.
  void answer(Object choice) {
    final s = gameState;
    if (s == null ||
        s['phase'] != 'question' ||
        myChoice != null ||
        me == null ||
        spectating) {
      return;
    }
    final durationMs = (s['durationMs'] as num?)?.toInt() ?? 20000;
    final deadline = (s['deadline'] as num?)?.toInt() ?? 0;
    final left = deadline - clock.now().millisecondsSinceEpoch;
    if (left <= 0) return; // الوقت خلص — الإجابات اتقفلت
    myChoice = choice;
    final elapsed = durationMs - left;
    Sfx.instance.click();
    notifyListeners();
    if (demoMode || isHost) {
      _collectAnswer(me!.id, choice, elapsed);
    } else {
      // الإجابة بتتبعت برقم السؤال اللي تخصه — عشان أي إعادة
      // إرسال متأخرة ما تلوّثش سؤال تاني عند المضيف (نفس نسخة
      // الويب). الرقم بيتحط بس لو الحالة فيها رقم أصلًا.
      final idx = (s['index'] as num?)?.toInt();
      final payload = <String, dynamic>{
        'playerId': me!.id,
        'choice': choice,
        'elapsedMs': elapsed,
      };
      if (idx != null && idx >= 0) payload['index'] = idx;
      _room.broadcast('answer', payload);
      // بنسلّح مراقب الوصول: لو تأكيد المضيف (meta فيها معرّفي)
      // ماوصلش، الإجابة بتتبعت تاني تلقائيًا وهي لسه على نفس
      // السؤال — نفس pendingAnswer في نسخة الويب.
      _watchdog.arm(
        choice: choice,
        elapsedMs: elapsed,
        index: idx ?? -1,
        canResend: () =>
            _watchdog.hasPending &&
            (gameState?['index'] as num?)?.toInt() == _watchdog.pendingIndex,
        resend: (c, ms) {
          final resendPayload = <String, dynamic>{
            'playerId': me!.id,
            'choice': c,
            'elapsedMs': ms,
          };
          if (_watchdog.pendingIndex >= 0) {
            resendPayload['index'] = _watchdog.pendingIndex;
          }
          _room.broadcast('answer', resendPayload);
        },
      );
    }
  }

  // ---------------- اختيار الجمل ----------------
  final Map<String, int> _lastLineIdx = {};

  /// الرقم العام لآخر جملة اتختارت لكل لاعب (1..118) — لمطابقة
  /// مقطع الصوت المسجّل، بنفس منطق lastLineNo في نسخة الويب.
  final Map<String, int> _lastLineNo = {};

  /// بيختار جملة من البنك من غير تكرار ورا بعض لنفس المفتاح.
  /// [offset] هو أول رقم عالمي في البنك (مديح 1، غيظ 41، تصويت
  /// فوز 81، خسارة 89، تاج 97، معضلة فوز 103، خسارة 111) — ولو
  /// اتبعت بنسجّل الرقم العام للجملة المختارة تحت نفس المفتاح.
  String pickLine(List<String> bank, String key, [int offset = 0]) {
    var i = 0;
    if (bank.length >= 2) {
      i = _rng.nextInt(bank.length);
      if (i == _lastLineIdx[key]) i = (i + 1) % bank.length;
    }
    _lastLineIdx[key] = i;
    if (offset != 0) _lastLineNo[key] = offset + i;
    return bank.isEmpty ? '' : bank[i];
  }

  /// الرقم العام (1..118) لآخر جملة اتختارت بالمفتاح ده، أو
  /// null لو لسه مفيش جملة مرقّمة اتختارت له.
  int? lastLineNoFor(String key) => _lastLineNo[key];

  static String fillName(String line, String name) =>
      line.replaceAll('{name}', name);

  // ---------------- مداخل اختبارية ----------------
  // بتشغّل نفس مسارات الشبكة الحقيقية (حضور/إجابات/حالات) من
  // الاختبارات، زي ما الـharness بتاع الويب بيقود العملاء
  // الحقيقيين — من غير Supabase فعلي.

  /// تجاوز جولات buildRounds في الاختبارات (زي setQuestions في
  /// هارنس الويب) — بيخلّي سيناريوهات المعالجة النايمة (تصويت)
  /// قابلة للاختبار بعد ما اتلغت من التوليد.
  @visibleForTesting
  List<RoundDef>? debugRoundsOverride;

  @visibleForTesting
  void debugRoster(List<PlayerInfo> list) => _onRoster(list);

  @visibleForTesting
  void debugAnswerBroadcast(Map<String, dynamic> payload) =>
      _onAnswerBroadcast(payload);

  @visibleForTesting
  void debugState(Map<String, dynamic> state) => _applyState(state);

  @visibleForTesting
  void debugMeta(Map<String, dynamic> meta) => _applyMeta(meta);

  @visibleForTesting
  void debugPeerJoin() => _onPeerJoin();

  @visibleForTesting
  GameEngine get debugEngine => _engine;

  @visibleForTesting
  int get debugQuestionIndex => _idx;

  /// هل أنا شغال كمضيف على Supabase؟ (للتشخيص في الواجهة)
  bool get supabaseReady {
    try {
      Supabase.instance.client;
      return true;
    } catch (_) {
      return false;
    }
  }
}
