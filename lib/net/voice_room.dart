// ============================================================
// لمّة — الروم الصوتي (LiveKit): مكالمة صوتية جماعية جوّه غرفة
// اللعبة نفسها — العيلة تتكلم وتضحك وهي بتلعب، صوت بس (مفيش
// كاميرا أبدًا)، والدخول اختياري لكل لاعب، وشاشة العرض ما
// بتدخلش الروم خالص.
//
// التفعيل مربوط بالإعدادات: الثوابت في main.dart
// (kVoiceEnabled / kVoiceTokenEndpoint) وبتتوصل هنا من
// AppShell. لحد ما دالة التوكن (supabase/functions/livekit-token
// في مشروع الويب) تتنشر وتتظبط أسرارها، الروم «مش متفعل»:
// الدخول بيرجع notConfigured والواجهة تقول «هيتفعل قريب» —
// واللعبة مش بتتأثر بأي شكل.
// ============================================================
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:permission_handler/permission_handler.dart';

/// اسم غرفة الصوت المشتق من كود غرفة اللعبة — نفس الصيغة في
/// نسخة الويب (voiceRoomName في sound.js)، ودالة التوكن بترفض
/// أي اسم بره الصيغة دي.
String voiceRoomNameFor(String code) => 'lamma-voice-$code';

/// إعدادات الروم الصوتي: بتتبني من ثوابت main.dart وبتتحقن في
/// الخدمة. [gatewayKey] هو مفتاح Supabase العمومي (anon) —
/// بيتبعت كهيدر بوابة مع طلب التوكن، مش سر.
class VoiceConfig {
  const VoiceConfig({
    this.enabled = false,
    this.tokenEndpoint = '',
    this.gatewayKey = '',
  });

  final bool enabled;
  final String tokenEndpoint;
  final String gatewayKey;

  /// الروم جاهز للاستخدام؟ (متفعل + نقطة نهاية متظبطة)
  bool get isReady => enabled && tokenEndpoint.isNotEmpty;
}

/// نتيجة محاولة الدخول — المتحكم بيترجمها لرسالة للمستخدم.
enum VoiceJoinResult { joined, notConfigured, failed }

/// توكن دخول + عنوان خادم LiveKit، من دالة التوكن.
class VoiceToken {
  const VoiceToken({required this.token, required this.url});

  final String token;
  final String url;
}

/// أضيق واجهة لجلب التوكن — بتعزل الشبكة عن منطق الخدمة عشان
/// الاختبارات تقدر تستبدلها.
abstract interface class VoiceTokenFetcher {
  Future<VoiceToken> fetchToken({
    required String room,
    required String identity,
    required String name,
  });
}

/// جالب الإنتاج: POST JSON لدالة Supabase Edge Function، ومعاه
/// هيدرز البوابة (Authorization + apikey بمفتاح anon العمومي).
class HttpVoiceTokenFetcher implements VoiceTokenFetcher {
  HttpVoiceTokenFetcher({required this.endpoint, required this.gatewayKey});

  final String endpoint;
  final String gatewayKey;

  @override
  Future<VoiceToken> fetchToken({
    required String room,
    required String identity,
    required String name,
  }) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse(endpoint));
      req.headers.contentType = ContentType.json;
      if (gatewayKey.isNotEmpty) {
        req.headers.set('Authorization', 'Bearer $gatewayKey');
        req.headers.set('apikey', gatewayKey);
      }
      req.write(
        jsonEncode({'room': room, 'identity': identity, 'name': name}),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        throw HttpException('token endpoint: ${res.statusCode}');
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('token response shape');
      }
      final token = decoded['token']?.toString() ?? '';
      final url = decoded['url']?.toString() ?? '';
      if (token.isEmpty || url.isEmpty) {
        throw const FormatException('token response missing fields');
      }
      return VoiceToken(token: token, url: url);
    } finally {
      client.close(force: true);
    }
  }
}

/// أضيق واجهة لاتصال LiveKit نفسه — الخدمة بتتكلم مع دي بس،
/// فالاختبارات بتستبدل الغرفة الحقيقية ببديل وهمي.
abstract interface class VoiceConnection {
  /// بث هويات اللي بيتكلموا دلوقتي (بيتحدث مع ActiveSpeakers).
  Stream<Set<String>> get speakersStream;

  /// اتنده لما الاتصال يقع من نفسه (مش بخروج مقصود).
  set onDisconnected(void Function()? handler);

  bool get micOn;

  Future<void> connect(String url, String token);

  Future<void> setMic(bool on);

  /// توجيه الصوت: سبيكر خارجي (true) أو سماعة الأذن (false)
  /// — وضع «قعدة واحدة» بيقفل السبيكر عشان صدى نفس الأوضة.
  Future<void> setSpeaker(bool on);

  Future<void> disconnect();
}

/// اتصال الإنتاج: بيغلّف lk.Room — صوت بس، بنسمع المتكلمين من
/// حدث ActiveSpeakersChanged وبنفتح المايك المحلي.
class LiveKitVoiceConnection implements VoiceConnection {
  lk.Room? _room;
  lk.EventsListener<lk.RoomEvent>? _listener;
  final StreamController<Set<String>> _speakers =
      StreamController<Set<String>>.broadcast();
  bool _micOn = true;
  void Function()? _onDisconnected;

  @override
  Stream<Set<String>> get speakersStream => _speakers.stream;

  @override
  set onDisconnected(void Function()? handler) => _onDisconnected = handler;

  @override
  bool get micOn => _micOn;

  @override
  Future<void> connect(String url, String token) async {
    // خيارات صريحة بدل الافتراضي الصامت (تشخيص الصدى): إلغاء
    // صدى + كتم ضوضاء + كسب تلقائي + فلتر ترددات واطية في
    // الالتقاط، وDTX + RED في النشر — القيم دي هي الافتراضية
    // أصلًا، والتثبيت الصريح بيحميها من أي تغيير في الـSDK.
    final room = lk.Room(
      roomOptions: const lk.RoomOptions(
        defaultAudioCaptureOptions: lk.AudioCaptureOptions(
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          highPassFilter: true,
        ),
        defaultAudioPublishOptions: lk.AudioPublishOptions(
          dtx: true,
          red: true,
        ),
      ),
    );
    _room = room;
    final listener = room.createListener();
    _listener = listener;
    listener.on<lk.ActiveSpeakersChangedEvent>((e) {
      if (!_speakers.isClosed) {
        _speakers.add(e.speakers.map((p) => p.identity).toSet());
      }
    });
    listener.on<lk.RoomDisconnectedEvent>((_) {
      _onDisconnected?.call();
    });
    await room.connect(url, token);
    await room.localParticipant?.setMicrophoneEnabled(true);
    _micOn = true;
  }

  @override
  Future<void> setMic(bool on) async {
    await _room?.localParticipant?.setMicrophoneEnabled(on);
    _micOn = on;
  }

  @override
  Future<void> setSpeaker(bool on) async {
    await lk.AudioManager.instance.setSpeakerOutputPreferred(on);
  }

  @override
  Future<void> disconnect() async {
    final listener = _listener;
    _listener = null;
    if (listener != null) await listener.dispose();
    final room = _room;
    _room = null;
    if (room != null) await room.disconnect();
  }
}

/// طلب إذن المايك الافتراضي: permission_handler الأول، ولو
/// المنصة ما عندهاش بوابة أذونات بنسيب الـSDK يطلب بنفسه وقت
/// فتح المايك (getUserMedia بيظهر طلب النظام).
Future<bool> _defaultMicPermission() async {
  try {
    final status = await Permission.microphone.request();
    return status.isGranted || status.isLimited;
  } catch (_) {
    return true;
  }
}

/// خدمة الروم الصوتي: حالة الدخول والمايك والمتكلمين، وبتبلّغ
/// الواجهة بالتغييرات. إنشاء الخدمة نفسها ما بيفتحش أي قناة
/// منصة — كل حاجة بتتبني بكسلان وقت الدخول الفعلي.
class VoiceRoomService extends ChangeNotifier {
  VoiceRoomService({
    VoiceConfig initialConfig = const VoiceConfig(),
    VoiceTokenFetcher? fetcher,
    VoiceConnection Function()? connectionFactory,
    Future<bool> Function()? micPermission,
  })  : _config = initialConfig,
        _tokenFetcher = fetcher,
        _connectionFactory =
            connectionFactory ?? (() => LiveKitVoiceConnection()),
        _micPermission = micPermission ?? _defaultMicPermission;

  VoiceConfig _config;
  final VoiceTokenFetcher? _tokenFetcher;
  final VoiceConnection Function() _connectionFactory;
  final Future<bool> Function() _micPermission;

  VoiceConnection? _connection;
  StreamSubscription<Set<String>>? _speakersSub;

  bool joined = false;
  bool busy = false;
  bool micOn = true;
  Set<String> speakers = const {};

  /// وضع «قعدة واحدة»: العيلة في أوضة واحدة فعلًا — السبيكر
  /// بيتقفل على الجهاز ده (الصوت من سماعة الأذن) عشان صوت
  /// باقي التليفونات ما يرجعش للمايك كصدى. اختياري، مقفول
  /// افتراضيًا، والسلوك العادي ما بيتغيرش طول ما هو مقفول.
  bool oneRoomMode = false;

  /// وضع «اضغط واتكلم»: المايك مقفول دايمًا إلا واللاعب
  /// دايس على زرار المايك. اختياري، مقفول افتراضيًا — وطول
  /// ما هو مقفول زرار المايك بيشتغل تبديل عادي زي دايمًا.
  bool pttMode = false;

  VoiceConfig get config => _config;

  /// الإعدادات بتوصل من AppShell بعد الإنشاء (ثوابت main.dart).
  void configure(VoiceConfig config) {
    _config = config;
  }

  VoiceTokenFetcher get _fetcher =>
      _tokenFetcher ??
      HttpVoiceTokenFetcher(
        endpoint: _config.tokenEndpoint,
        gatewayKey: _config.gatewayKey,
      );

  /// الدخول للروم الصوتي الخاص بغرفة اللعبة [code]. أي فشل
  /// بيرجع نتيجة مش استثناء — اللعبة ما تتأثرش أبدًا.
  Future<VoiceJoinResult> join({
    required String code,
    required String identity,
    required String name,
  }) async {
    if (joined) return VoiceJoinResult.joined;
    if (busy) return VoiceJoinResult.failed;
    if (!_config.isReady) return VoiceJoinResult.notConfigured;
    busy = true;
    notifyListeners();
    try {
      if (!await _micPermission()) return VoiceJoinResult.failed;
      final token = await _fetcher.fetchToken(
        room: voiceRoomNameFor(code),
        identity: identity,
        name: name,
      );
      final conn = _connectionFactory();
      _connection = conn;
      conn.onDisconnected = () {
        if (_connection == conn) {
          unawaited(_dropConnection());
        }
      };
      _speakersSub = conn.speakersStream.listen((ids) {
        speakers = ids;
        notifyListeners();
      });
      await conn.connect(token.url, token.token);
      joined = true;
      micOn = conn.micOn;
      // الأوضاع الاختيارية المفعّلة قبل الدخول بتتطبق فورًا:
      // قعدة واحدة = سماعة أذن، واضغط واتكلم = مايك مقفول.
      if (oneRoomMode) {
        try {
          await conn.setSpeaker(false);
        } catch (_) {}
      }
      if (pttMode && micOn) {
        try {
          await conn.setMic(false);
          micOn = false;
        } catch (_) {}
      }
      return VoiceJoinResult.joined;
    } catch (_) {
      await _dropConnection();
      return VoiceJoinResult.failed;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> toggleMic() async {
    final conn = _connection;
    if (!joined || conn == null) return;
    final next = !micOn;
    try {
      await conn.setMic(next);
      micOn = next;
      notifyListeners();
    } catch (_) {
      // المايك يفضل على حاله — اللعبة مش بتتأثر
    }
  }

  /// تفعيل/إلغاء وضع «قعدة واحدة»: بيوجّه صوت الجهاز ده
  /// لسماعة الأذن بدل السبيكر (والعكس عند الإلغاء) فورًا لو
  /// إحنا جوّه الروم، وبيتطبق عند الدخول لو اتفعّل قبله.
  Future<void> setOneRoomMode(bool on) async {
    if (oneRoomMode == on) return;
    oneRoomMode = on;
    notifyListeners();
    final conn = _connection;
    if (!joined || conn == null) return;
    try {
      await conn.setSpeaker(!on);
    } catch (_) {
      // التوجيه يفضل على حاله — اللعبة مش بتتأثر
    }
  }

  /// تفعيل/إلغاء وضع «اضغط واتكلم»: التفعيل بيقفل المايك
  /// فورًا (الكلام بقى بالضغط بس)، والإلغاء بيرجّع زرار
  /// المايك للتبديل العادي من غير ما يفتح المايك من نفسه.
  Future<void> setPttMode(bool on) async {
    if (pttMode == on) return;
    pttMode = on;
    notifyListeners();
    if (on && joined && micOn) {
      final conn = _connection;
      if (conn == null) return;
      try {
        await conn.setMic(false);
        micOn = false;
        notifyListeners();
      } catch (_) {}
    }
  }

  /// بداية الكلام في وضع اضغط واتكلم (الزرار اتداس).
  Future<void> pttStart() async {
    final conn = _connection;
    if (!pttMode || !joined || conn == null || micOn) return;
    try {
      await conn.setMic(true);
      micOn = true;
      notifyListeners();
    } catch (_) {}
  }

  /// نهاية الكلام في وضع اضغط واتكلم (الزرار اتساب).
  Future<void> pttStop() async {
    final conn = _connection;
    if (!pttMode || !joined || conn == null || !micOn) return;
    try {
      await conn.setMic(false);
      micOn = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> leave() async {
    await _dropConnection();
  }

  Future<void> _dropConnection() async {
    final sub = _speakersSub;
    _speakersSub = null;
    if (sub != null) await sub.cancel();
    final conn = _connection;
    _connection = null;
    if (conn != null) {
      conn.onDisconnected = null;
      try {
        await conn.disconnect();
      } catch (_) {}
    }
    if (joined || speakers.isNotEmpty) {
      joined = false;
      micOn = true;
      speakers = const {};
      notifyListeners();
    }
  }

  @override
  void dispose() {
    unawaited(_dropConnection());
    super.dispose();
  }
}
