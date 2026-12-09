// ============================================================
// لمّة — خدمة الغرفة على Supabase Realtime
// نفس بروتوكول نسخة الويب بالحرف: قناة `lamma-<CODE>`، حضور
// (presence) بمفتاح = id اللاعب، وبث بأحداث state / meta / answer
// و broadcast self: false. كده موبايل Flutter وموبايل ويب
// يقدروا يلعبوا في نفس الغرفة.
// ============================================================
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../game/engine.dart';

class RoomService {
  RealtimeChannel? _channel;

  bool get isConnected => _channel != null;

  // بارامترات آخر انضمام ناجح — بتتخزن عشان لو القناة ماتت بعد
  // ما الاشتراك نجح (النت وقع ورجع مثلًا) نقدر نفكّك وننضم من
  // جديد بنفس البارامترات من غير ما اللاعب يخرج ويدخل بنفسه.
  String? _joinCode;
  PlayerInfo? _joinMe;
  void Function(List<PlayerInfo> roster)? _cbRoster;
  void Function(Map<String, dynamic> payload)? _cbState;
  void Function(Map<String, dynamic> payload)? _cbMeta;
  void Function(Map<String, dynamic> payload)? _cbAnswer;
  void Function(Map<String, dynamic> payload)? _cbSyncRequest;
  void Function()? _cbJoin;
  void Function()? _cbSubscribed;

  /// القناة ماتت بعد نجاح الاشتراك وبنحاول نرجّعها دلوقتي.
  bool _rejoining = false;

  /// القطع المقصود (killConnection): حالة «مغلقة» واصلة من
  /// فك الاشتراك بتاعنا نفسه ما ترجّعش القناة من الموت.
  bool _closedIntentionally = false;

  /// الانضمام لقناة الغرفة وتتبّع الحضور. لو أول محاولة فشلت
  /// بنستنى ثانية وربع وبنعيد باتصال Realtime جديد خالص (تفكيك
  /// القنوات وقطع الاتصال القديم) — نفس منطق نسخة الويب، عشان
  /// لو الاتصال القديم مات ما نعيدش على نفس الجثة. بيرمي خطأ
  /// لو المحاولة التانية كمان فشلت.
  Future<void> join({
    required String code,
    required PlayerInfo me,
    required void Function(List<PlayerInfo> roster) onRoster,
    required void Function(Map<String, dynamic> payload) onState,
    required void Function(Map<String, dynamic> payload) onMeta,
    required void Function(Map<String, dynamic> payload) onAnswer,
    void Function()? onJoin,
    void Function(Map<String, dynamic> payload)? onSyncRequest,
    void Function()? onSubscribed,
  }) async {
    _closedIntentionally = false;
    _joinCode = code;
    _joinMe = me;
    _cbRoster = onRoster;
    _cbState = onState;
    _cbMeta = onMeta;
    _cbAnswer = onAnswer;
    _cbSyncRequest = onSyncRequest;
    _cbJoin = onJoin;
    _cbSubscribed = onSubscribed;
    try {
      await _joinOnce(
        code: code,
        me: me,
        onRoster: onRoster,
        onState: onState,
        onMeta: onMeta,
        onAnswer: onAnswer,
        onJoin: onJoin,
        onSyncRequest: onSyncRequest,
        onSubscribed: onSubscribed,
      );
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 1250));
      await _resetConnection();
      await _joinOnce(
        code: code,
        me: me,
        onRoster: onRoster,
        onState: onState,
        onMeta: onMeta,
        onAnswer: onAnswer,
        onJoin: onJoin,
        onSyncRequest: onSyncRequest,
        onSubscribed: onSubscribed,
      );
    }
  }

  /// القناة ماتت بعد ما الاشتراك كان ناجح (closed / channelError
  /// / timedOut في نص اللعبة): بنفكّك الاتصال بالكامل وبننضم من
  /// جديد بنفس البارامترات — نفس نمط إعادة محاولة الدخول — وبعد
  /// نجاح الاشتراك الجديد onSubscribed بيتنادى، فالمتحكم بيبعت
  /// sync-request والمضيف يرد عليه بآخر حالة كاملة. محاولتين
  /// بس في كل موتة عشان ما نلفش للأبد على شبكة ميتة.
  Future<void> _onChannelDeath() async {
    if (_closedIntentionally || _rejoining) return;
    final code = _joinCode;
    final me = _joinMe;
    final onRoster = _cbRoster;
    final onState = _cbState;
    final onMeta = _cbMeta;
    final onAnswer = _cbAnswer;
    if (code == null ||
        me == null ||
        onRoster == null ||
        onState == null ||
        onMeta == null ||
        onAnswer == null) {
      return;
    }
    _rejoining = true;
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        if (_closedIntentionally) return;
        if (attempt > 0) {
          await Future<void>.delayed(const Duration(milliseconds: 2500));
          if (_closedIntentionally) return;
        }
        try {
          await _resetConnection();
          await _joinOnce(
            code: code,
            me: me,
            onRoster: onRoster,
            onState: onState,
            onMeta: onMeta,
            onAnswer: onAnswer,
            onJoin: _cbJoin,
            onSyncRequest: _cbSyncRequest,
            onSubscribed: _cbSubscribed,
          );
          return; // رجعنا — onSubscribed اتنادى جوه _joinOnce
        } catch (_) {
          // المحاولة دي فشلت — اللي بعدها بعد مهلة، أو خلاص
        }
      }
    } finally {
      _rejoining = false;
    }
  }

  /// تفكيك اتصال الـRealtime الحالي بالكامل: كل القنوات بتتشال
  /// والاتصال بيتقطع، فالمحاولة اللي بعدها بتفتح اتصال جديد
  /// من الصفر (الاشتراك الجديد بيعيد الاتصال تلقائيًا).
  Future<void> _resetConnection() async {
    _channel = null;
    SupabaseClient? client;
    try {
      client = Supabase.instance.client;
    } catch (_) {}
    if (client == null) return;
    try {
      await client.removeAllChannels();
    } catch (_) {}
    try {
      await client.realtime.disconnect();
    } catch (_) {}
  }

  Future<void> _joinOnce({
    required String code,
    required PlayerInfo me,
    required void Function(List<PlayerInfo> roster) onRoster,
    required void Function(Map<String, dynamic> payload) onState,
    required void Function(Map<String, dynamic> payload) onMeta,
    required void Function(Map<String, dynamic> payload) onAnswer,
    void Function()? onJoin,
    void Function(Map<String, dynamic> payload)? onSyncRequest,
    void Function()? onSubscribed,
  }) async {
    final client = Supabase.instance.client;
    final channel = client.channel(
      'lamma-$code',
      opts: RealtimeChannelConfig(key: me.id, self: false),
    );
    _channel = channel;

    channel.onPresenceSync((payload) {
      onRoster(_rosterOf(channel));
    });
    channel.onPresenceJoin((payload) {
      onJoin?.call();
    });
    channel.onBroadcast(
      event: 'state',
      callback: (payload) => onState(payload),
    );
    channel.onBroadcast(event: 'meta', callback: (payload) => onMeta(payload));
    channel.onBroadcast(
      event: 'answer',
      callback: (payload) => onAnswer(payload),
    );
    if (onSyncRequest != null) {
      channel.onBroadcast(
        event: 'sync-request',
        callback: (payload) => onSyncRequest(payload),
      );
    }

    final completer = Completer<void>();
    channel.subscribe((status, error) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        try {
          await channel.track(me.toPresence());
        } catch (_) {}
        if (!completer.isCompleted) completer.complete();
        // كل اشتراك ناجح — الأول أو بعد رجوع قناة ماتت — بيبلّغ
        // المتحكم عشان يطلب مزامنة الحالة من المضيف.
        onSubscribed?.call();
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut ||
          status == RealtimeSubscribeStatus.closed) {
        if (!completer.isCompleted) {
          completer.completeError(StateError('net'));
        } else {
          // الاشتراك كان ناجح والقناة ماتت في النص: بنرجّعها
          // من جديد بدل ما اللاعب يفضل معلّق على حالة قديمة.
          unawaited(_onChannelDeath());
        }
      }
    });
    try {
      // شبكة أمان فوق مهلة الـRealtime نفسها (٢٠ ثانية من إعدادات
      // العميل في main.dart): لو حالة الاشتراك ما وصلتش خالص
      // بنفشل المحاولة بدل ما نعلّق للأبد.
      await completer.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw StateError('net'),
      );
    } catch (_) {
      // القناة الفاشلة بتتشال من العميل قبل ما المحاولة تترمي —
      // نفس تنظيف نسخة الويب.
      if (identical(_channel, channel)) _channel = null;
      try {
        await client.removeChannel(channel);
      } catch (_) {}
      rethrow;
    }
  }

  List<PlayerInfo> _rosterOf(RealtimeChannel channel) {
    final raw = <PlayerInfo>[];
    for (final state in channel.presenceState()) {
      for (final presence in state.presences) {
        raw.add(PlayerInfo.fromPresence(presence.payload));
      }
    }
    return dedupeRoster(raw);
  }

  /// تنضيف قايمة الحضور: لاعب واحد لكل معرّف (آخر نسخة بتكسب)،
  /// وأي حضور من غير معرّف بيترمي — نفس نسخة الويب. كده أي
  /// حضور مكرر لنفس اللاعب (إعادة اتصال، محاولة مزدوجة…)
  /// ما يظهرش مرتين في الغرفة.
  static List<PlayerInfo> dedupeRoster(Iterable<PlayerInfo> raw) {
    final byId = <String, PlayerInfo>{};
    for (final p in raw) {
      if (p.id.isEmpty) continue;
      byId[p.id] = p;
    }
    return byId.values.toList();
  }

  void broadcast(String event, Map<String, dynamic> payload) {
    final channel = _channel;
    if (channel == null) return;
    channel.sendBroadcastMessage(event: event, payload: payload);
  }

  /// تحديث حضور اللاعب الحالي في نفس القناة (بيانات جديدة
  /// بنفس المعرّف) — بيستخدم لما «مضيف» اكتشف إن الغرفة
  /// مفتوحة أصلًا بمضيف تاني فنزّل نفسه لاعب (حارس تصادم
  /// كود العيلة الثابت).
  Future<void> retrack(PlayerInfo me) async {
    final channel = _channel;
    if (channel == null) return;
    try {
      await channel.track(me.toPresence());
    } catch (_) {}
  }

  /// قطع الاتصال بالكامل (نفس killConnection في نسخة الويب):
  /// إلغاء اشتراك القناة الحالية، شيل كل القنوات، وقطع اتصال
  /// الـRealtime نفسه. بيستخدم بعد أي محاولة دخول فاشلة وعند
  /// الخروج من الغرفة — عشان ما يفضلش حضور «شبح» حي ورانا.
  /// آمن حتى لو Supabase مش مهيّأ أصلًا.
  Future<void> killConnection() async {
    // القطع مقصود: أي حالة «مغلقة» توصل من فك الاشتراك ده ما
    // ترجّعش القناة (حارس موت القناة بيشوف العلم ده الأول).
    _closedIntentionally = true;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      try {
        await channel.unsubscribe();
      } catch (_) {}
    }
    await _resetConnection();
  }
}
