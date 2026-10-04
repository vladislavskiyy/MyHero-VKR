import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'application/session_controller.dart';
import 'data/ai_service.dart';
import 'data/repository.dart';
import 'data/reminders.dart';
import 'ui/home.dart';
import 'ui/auth.dart';

const demoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: true);
const emulatorMode = bool.fromEnvironment('USE_EMULATORS');
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? bootError;
  if (!demoMode) {
    try {
      const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
      if (apiKey.isEmpty) throw StateError('Не задана конфигурация Firebase');
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: apiKey,
          appId: String.fromEnvironment('FIREBASE_APP_ID'),
          messagingSenderId: String.fromEnvironment(
            'FIREBASE_MESSAGING_SENDER_ID',
          ),
          projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
          authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
          storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
        ),
      );
      if (emulatorMode) {
        const host = String.fromEnvironment(
          'EMULATOR_HOST',
          defaultValue: '10.0.2.2',
        );
        await FirebaseAuth.instance.useAuthEmulator(host, 9099);
        FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
        FirebaseFunctions.instanceFor(region: 'europe-west1')
            .useFunctionsEmulator(host, 5001);
      }
      if (!kIsWeb && !emulatorMode) {
        await FirebaseAppCheck.instance.activate(
          providerAndroid:
              kDebugMode || const bool.fromEnvironment('APP_CHECK_DEBUG')
              ? const AndroidDebugProvider()
              : const AndroidPlayIntegrityProvider(),
        );
        FlutterError.onError = (details) {
          FlutterError.presentError(details);
          unawaited(
            FirebaseCrashlytics.instance.recordError(
              'flutter_error',
              details.stack,
              fatal: true,
            ),
          );
        };
        PlatformDispatcher.instance.onError = (error, stack) {
          unawaited(
            FirebaseCrashlytics.instance.recordError(
              error.runtimeType.toString(),
              stack,
              fatal: true,
            ),
          );
          return true;
        };
      }
    } catch (_) {
      bootError = 'Не удалось подключить Firebase. Проверьте config/firebase.json и настройки проекта по README.';
    }
  }
  runApp(ProviderScope(child: MyHeroApp(bootError: bootError)));
}

class MyHeroApp extends StatelessWidget {
  const MyHeroApp({super.key, this.bootError});
  final String? bootError;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MyHero',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF526B47)),
      scaffoldBackgroundColor: const Color(0xFFF7F8F2),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.symmetric(vertical: 6),
      ),
    ),
    home: bootError != null
        ? Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(bootError!),
              ),
            ),
          )
        : demoMode
        ? const DemoGate()
        : StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              final user = snapshot.data;
              return user == null
                  ? const AuthScreen()
                  : SessionShell(
                      key: ValueKey(user.uid),
                      repository: FirestoreRepository(
                        FirebaseFirestore.instance,
                        user.uid,
                      ),
                      ai: FirebaseAiService(
                        FirebaseFunctions.instanceFor(region: 'europe-west1'),
                      ),
                      demo: false,
                    );
            },
          ),
  );
}

class DemoGate extends StatefulWidget {
  const DemoGate({super.key});
  @override
  State<DemoGate> createState() => _DemoGateState();
}

class _DemoGateState extends State<DemoGate> {
  late final _repository = DemoRepository.open();
  @override
  Widget build(BuildContext context) => FutureBuilder<DemoRepository>(
    future: _repository,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Scaffold(
          body: Center(child: Text('Не удалось открыть локальные демоданные.')),
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return SessionShell(
        repository: snapshot.data!,
        ai: UnavailableAiService(),
        demo: true,
      );
    },
  );
}

class SessionShell extends StatefulWidget {
  const SessionShell({
    super.key,
    required this.repository,
    required this.ai,
    required this.demo,
  });
  final HeroRepository repository;
  final AiService ai;
  final bool demo;
  @override
  State<SessionShell> createState() => _SessionShellState();
}

class _SessionShellState extends State<SessionShell>
    with WidgetsBindingObserver {
  late final SessionController controller;
  final reminders = ReminderService();
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller = SessionController(
      widget.repository,
      widget.ai,
      analytics: widget.demo || emulatorMode
          ? null
          : FirebaseAnalytics.instance,
    );
    controller.addListener(_changed);
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(controller.materialize());
      if (mounted) setState(() {});
    });
  }

  void _changed() {
    if (controller.loaded) {
      unawaited(
        reminders.sync(controller.snapshot, controller.now).catchError((
          Object _,
        ) {
          if (mounted && controller.error == null) {
            setState(() {
              controller.error =
                  'Напоминания недоступны. Проверьте разрешения Android.';
            });
          }
        }),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(controller.materialize());
      _changed();
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    controller.removeListener(_changed);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [sessionProvider.overrideWithValue(controller)],
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) =>
          HomeScreen(demo: widget.demo, reminders: reminders),
    ),
  );
}
