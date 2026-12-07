// ============================================================
// لمّة — شريط الروم الصوتي (LiveKit): زر الدخول، تبديل المايك،
// الخروج، وسطر «بيتكلم دلوقتي». بيظهر في اللوبي (كامل) وفي
// شاشة اللعب والمنصة (مضغوط). حالة الروم في controller.voice
// وأي تغيير فيها بيعيد بناء الشاشات عن طريق المتحكم نفسه.
// ============================================================
import 'package:material_ui/material_ui.dart';

import '../game/controller.dart';
import '../theme.dart';

/// سطر حالة الكلام: مين بيتكلم دلوقتي، أو تأكيد إن الروم شغال.
String voiceSpeakingLine(GameController c) {
  final v = c.voice;
  if (!v.joined) return '';
  final namesById = {for (final p in c.roster) p.id: p.name};
  final names = v.speakers
      .map((id) => namesById[id])
      .whereType<String>()
      .toList();
  if (names.isEmpty) return '🎙️ الروم الصوتي شغال — اتكلموا براحتكم';
  return '🎙️ بيتكلم دلوقتي: ${names.join('، ')}';
}

class VoiceBar extends StatelessWidget {
  const VoiceBar({
    super.key,
    required this.controller,
    this.compact = false,
    this.padding,
  });

  final GameController controller;
  final bool compact;

  /// حشوة الوضع المضغوط — الشاشات اللي محتواها محشو أصلًا
  /// (زي المنصة) بتمرر EdgeInsets.zero.
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.lamma;
    final v = controller.voice;
    if (compact) return _compact(context, c);
    if (!v.joined) {
      return OutlinedButton.icon(
        onPressed: v.busy ? null : () => controller.joinVoice(),
        icon: const Text('🎙️'),
        label: Text(
          v.busy ? 'بندخل الروم…' : 'الروم الصوتي — ادخل واتكلم مع العيلة',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => v.toggleMic(),
                icon: Text(v.micOn ? '🎤' : '🔇'),
                label: Text(v.micOn ? 'المايك شغال' : 'المايك مقفول'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => v.leave(),
                icon: const Text('🚪'),
                label: const Text('اخرج من الروم'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          voiceSpeakingLine(controller),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.gold,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _compact(BuildContext context, LammaColors c) {
    final v = controller.voice;
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Row(
        children: [
          if (!v.joined)
            TextButton.icon(
              onPressed: v.busy ? null : () => controller.joinVoice(),
              icon: const Text('🎙️'),
              label: const Text('الروم الصوتي'),
            )
          else ...[
            TextButton.icon(
              onPressed: () => v.toggleMic(),
              icon: Text(v.micOn ? '🎤' : '🔇'),
              label: Text(v.micOn ? 'المايك شغال' : 'مقفول'),
            ),
            TextButton.icon(
              onPressed: () => v.leave(),
              icon: const Text('🚪'),
              label: const Text('اخرج'),
            ),
          ],
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              voiceSpeakingLine(controller),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.gold,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
