// ============================================================
// لمّة — مراقب وصول إجابة الضيف (نفس pendingAnswer في نسخة
// الويب): إجابة الضيف بتتبعت للمضيف مرة واحدة، وبنستنى تأكيد
// وصولها في رسائل meta (فيها ids اللي جاوبوا). لو التأكيد
// ماوصلش بنعيد الإرسال تلقائيًا على فترات — عشان أي رسالة
// تضيع في الطريق ما تضيّعش إجابة لاعب وهو فاكر إنه جاوب.
// المضيف بيمنع تكرار نفس اللاعب، فإعادة الإرسال آمنة.
// ============================================================
import 'dart:async';

class AnswerWatchdog {
  Object? _choice;
  int _elapsedMs = 0;
  int _index = -1;
  bool _pending = false;
  final List<Timer> _timers = [];

  /// في إجابة معلّقة لسه ما اتأكدش وصولها عند المضيف؟
  bool get hasPending => _pending;

  /// رقم السؤال اللي الإجابة المعلّقة تخصه.
  int get pendingIndex => _index;

  /// مواعيد إعادة الإرسال بعد الإرسال الأول (نفس نسخة الويب).
  static const List<int> resendDelaysMs = [2000, 4500, 7000, 10000, 14000];

  /// تسليح المراقب بعد إرسال إجابة: بيعيد الإرسال في المواعيد
  /// المجدولة طول ما الإجابة معلّقة و[canResend] بيرجع true
  /// (لسه على نفس السؤال).
  void arm({
    required Object choice,
    required int elapsedMs,
    required int index,
    required bool Function() canResend,
    required void Function(Object choice, int elapsedMs) resend,
  }) {
    _choice = choice;
    _elapsedMs = elapsedMs;
    _index = index;
    _pending = true;
    _cancelTimers();
    for (final ms in resendDelaysMs) {
      _timers.add(
        Timer(Duration(milliseconds: ms), () {
          if (!_pending || !canResend()) return;
          final c = _choice;
          if (c == null) return;
          resend(c, _elapsedMs);
        }),
      );
    }
  }

  /// ميتا وصلت من المضيف: لو ids فيها معرّفي يبقى إجابتي
  /// وصلت واتسجلت — خلاص، مفيش إعادة إرسال.
  void checkMeta(Object? ids, String myId) {
    if (!_pending || ids is! List) return;
    if (ids.any((e) => e.toString() == myId)) clear();
  }

  /// سؤال جديد برقم مختلف بدأ: الإجابة المعلّقة بقت قديمة.
  void onQuestionIndex(int index) {
    if (_pending && index != _index) clear();
  }

  /// تصفير المراقب وإلغاء كل مواعيد إعادة الإرسال.
  void clear() {
    _pending = false;
    _choice = null;
    _cancelTimers();
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }
}
