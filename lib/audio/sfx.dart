// ============================================================
// لمّة — مؤثرات صوتية هادية بس (مفيش موسيقى خلفية خالص)
// ملفات wav مولّدة محليًا بمستوى صوت منخفض، وزر كتم محفوظ.
// ============================================================
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Sfx {
  Sfx._();
  static final Sfx instance = Sfx._();

  // المشغّل بيتبنى بكسلان (lazy) عند أول استخدام فعلي — كده مجرد
  // الوصول لكلاس الصوت (مثلًا في الاختبارات) ما بيفتحش قنوات المنصة.
  AudioPlayer? _playerOrNull;
  AudioPlayer get _player => _playerOrNull ??= AudioPlayer();
  bool muted = false;
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      muted = prefs.getBool('lamma_muted') ?? false;
      await _player.setPlayerMode(PlayerMode.lowLatency);
      await _player.setVolume(0.85);
    } catch (_) {
      // الصوت اختياري — اللعبة تكمل من غيره.
    }
  }

  Future<void> setMuted(bool value) async {
    muted = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('lamma_muted', value);
    } catch (_) {}
    if (value) {
      try {
        await _playerOrNull?.stop();
      } catch (_) {}
    }
  }

  Future<void> _play(String file) async {
    if (muted) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('sfx/$file'));
    } catch (_) {
      // تجاهل أي خطأ تشغيل — المؤثرات لمسة إضافية مش أساس اللعب.
    }
  }

  /// نقرة هادية (أزرار/اختيارات/عدّ تنازلي).
  void click() => _play('click.wav');

  /// إجابة صح — رنين لطيف.
  void correct() => _play('correct.wav');

  /// إجابة غلط — نغمة واطية هادية.
  void wrong() => _play('wrong.wav');

  /// طبلة قصيرة قبل كشف الإجابة.
  void drumroll() => _play('drumroll.wav');

  /// تصفيق دافي على المنصة.
  void cheer() => _play('cheer.wav');
}
