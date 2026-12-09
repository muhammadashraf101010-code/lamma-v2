// ============================================================
// لمّة v2 — نقطة الدخول: تهيئة Supabase (نفس مشروع نسخة الويب)،
// عربي RTL، والتنقل بين الشاشات حسب حالة المتحكم.
// ============================================================
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'game/controller.dart';
import 'net/voice_room.dart';
import 'screens/display_screen.dart';
import 'screens/game_screen.dart';
import 'screens/home_screen.dart';
import 'screens/lobby_screen.dart';
import 'screens/podium_screen.dart';
import 'theme.dart';
import 'widgets/background.dart';
import 'widgets/string_lights.dart';

// نفس القيم اللي في نسخة الويب (app/config.js) — المفتاح العمومي
// (anon) آمن على الأجهزة، والحماية الفعلية من RLS وصلاحيات القناة.
// بنستخدم مفتاح anon التقليدي مش الـpublishable: الـRealtime ما
// بيشتغلش بثبات مع مفاتيح publishable الجديدة (نفس تبديل الويب).
const String kSupabaseUrl = 'https://lyrzwgzbofuywtbedlnx.supabase.co';
const String kSupabasePublishableKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx5cnp3Z3pib2Z1eXd0YmVkbG54Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY0MjQ0OTMsImV4cCI6MjExMjAwMDQ5M30.gYl15iGl8AMlZRx7GKzRJWPR1jS02_-_KFdOaxaSrc4';

// الروم الصوتي (LiveKit): لسه مش متفعل — لما دالة التوكن
// (livekit-token) تتنشر وتتظبط أسرارها، kVoiceEnabled تبقى
// true و kVoiceTokenEndpoint يبقى رابط الدالة. لحد كده زر
// الروم بيقول «هيتفعل قريب» واللعبة شغالة عادي.
const bool kVoiceEnabled = true;
const String kVoiceTokenEndpoint =
    'https://lyrzwgzbofuywtbedlnx.supabase.co/functions/v1/livekit-token';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // تهيئة LiveKit قبل أي اتصال بغرفة صوت: جلسة الصوت بوضع
  // «اتصال» (communication) من أول لحظة — أندرويد بيقرأ خصائص
  // التشغيل وقت إنشاء جهاز الصوت، والوضع ده هو اللي بيخلي
  // إلغاء الصدى وكتم الضوضاء يشتغلوا بظبطتهم الصح (تشخيص
  // الصدى). أي فشل هنا ما يوقفش اللعبة أبدًا.
  try {
    await lk.LiveKitClient.initialize(
      // ignore: experimental_member_use
      initialAudioSessionOptions: const lk.AudioSessionOptions.communication(),
    );
  } catch (_) {}
  try {
    await Supabase.initialize(
      url: kSupabaseUrl,
      publishableKey: kSupabasePublishableKey,
      // مهلة سخية لعمليات الـRealtime (الافتراضي ١٠ ثواني) — نفس
      // قيمة نسخة الويب (timeout: 20000).
      realtimeClientOptions: const RealtimeClientOptions(
        timeout: Duration(seconds: 20),
      ),
    );
  } catch (_) {
    // اللعبة بتكمل: الوضع التجريبي (روبوتات) بيشتغل من غير نت،
    // والغرف الأونلاين هتطلب النت وقت الدخول بس.
  }
  runApp(const LammaApp());
}

class LammaApp extends StatelessWidget {
  const LammaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'لمّة',
      debugShowCheckedModeBanner: false,
      theme: buildLammaTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  final GameController _controller = GameController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.voice.configure(
      const VoiceConfig(
        enabled: kVoiceEnabled,
        tokenEndpoint: kVoiceTokenEndpoint,
        gatewayKey: kSupabasePublishableKey,
      ),
    );
    _controller.init();
  }

  /// زر الرجوع (نظام أندرويد) بيتحرك جوه اللعبة بس — ما بيطلعش
  /// منها أبدًا: اللوبي بيرجع للرئيسية، والجولة الشغالة بتتلغي
  /// بأمان (المضيف بيودّي الكل للوبي، وغير المضيف بيخرج من
  /// الغرفة)، والمنصة بترجع للرئيسية، والشاشة الرئيسية نفسها
  /// بتبتلع الرجوع بتنبيه صغير.
  void _handleBack() {
    final c = _controller;
    // مشاهد الشاشة الحالية الداخلية الأول (الرئيسية مثلًا):
    // الرجوع جوّاها خطوة واحدة لورا، مش خروج من التطبيق.
    if (c.backInterceptor?.call() ?? false) return;
    switch (c.screen) {
      case AppScreen.home:
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('انت في الشاشة الرئيسية 🏠'),
              duration: Duration(milliseconds: 1600),
            ),
          );
      case AppScreen.lobby:
        c.leaveRoom();
      case AppScreen.game:
        if (c.isHost) {
          // المضيف في نص الجولة: إنهاء نضيف بيودّي الكل للوبي
          c.endRoundToLobby();
        } else {
          c.leaveRoom();
        }
      case AppScreen.podium:
        c.leaveRoom();
      case AppScreen.display:
        c.leaveRoom();
    }
  }

  /// رجوع التطبيق للواجهة: أي حالة فاتتنا وإحنا في الخلفية
  /// (القناة نايمة/النت مقطوع) بتتجاب بطلب مزامنة من المضيف.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.requestResync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _controller.toastHandler = (msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            duration: const Duration(milliseconds: 4200),
          ),
        );
    };
    final c = context.lamma;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (!_controller.banksReady) {
            return Scaffold(
              backgroundColor: c.bg,
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'لمّة',
                      style: TextStyle(
                        color: c.gold,
                        fontSize: 52,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const CircularProgressIndicator(),
                    const SizedBox(height: 14),
                    Text(
                      'بنجهّز القعدة… ☕',
                      style: TextStyle(color: c.muted, fontSize: 16),
                    ),
                  ],
                ),
              ),
            );
          }
          final screen = switch (_controller.screen) {
            AppScreen.home => HomeScreen(controller: _controller),
            AppScreen.lobby => LobbyScreen(controller: _controller),
            AppScreen.game => GameScreen(controller: _controller),
            AppScreen.podium => PodiumScreen(controller: _controller),
            AppScreen.display => DisplayScreen(controller: _controller),
          };
          return Stack(
            children: [
              // خلفية ليل v2 الحية: كحلي #101A33 + نجوم بتلمع
              // ببطء + توهج فانوس دهبي (ورا كل الشاشات زي الويب).
              const Positioned.fill(child: LammaBackground()),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: KeyedSubtree(
                  key: ValueKey(_controller.screen),
                  child: screen,
                ),
              ),
              // أنوار اللمة فوق كل الشاشات زي الويب (fixed أعلى الصفحة).
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(child: StringLights()),
              ),
            ],
          );
        },
      ),
    );
  }
}
