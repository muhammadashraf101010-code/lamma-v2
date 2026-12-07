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
  }) async {
    try {
      await _joinOnce(
        code: code,
        me: me,
        onRoster: onRoster,
        onState: onState,
        onMeta: onMeta,
        onAnswer: onAnswer,
        onJoin: onJoin,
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
      );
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

    final completer = Completer<void>();
    channel.subscribe((status, error) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        try {
          await channel.track(me.toPresence());
        } catch (_) {}
        if (!completer.isCompleted) completer.complete();
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut ||
          status == RealtimeSubscribeStatus.closed) {
        if (!completer.isCompleted) {
          completer.completeError(StateError('net'));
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

  /// قطع الاتصال بالكامل (نفس killConnection في نسخة الويب):
  /// إلغاء اشتراك القناة الحالية، شيل كل القنوات، وقطع اتصال
  /// الـRealtime نفسه. بيستخدم بعد أي محاولة دخول فاشلة وعند
  /// الخروج من الغرفة — عشان ما يفضلش حضور «شبح» حي ورانا.
  /// آمن حتى لو Supabase مش مهيّأ أصلًا.
  Future<void> killConnection() async {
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
