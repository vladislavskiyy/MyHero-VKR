import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide HeroController;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../controller.dart';
import '../domain/models.dart';

part 'components.dart';
part 'editors.dart';
part 'pages.dart';

const _purple = Color(0xFF7161D8);
const _ink = Color(0xFF28273F);
const _muted = Color(0xFF767589);
const _line = Color(0xFFECEBF3);
const _green = Color(0xFF3B8D75);
const _background = Color(0xFFF7F7FB);

class MyHeroApp extends StatelessWidget {
  const MyHeroApp({super.key, required this.controller});
  final HeroController controller;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MyHero',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: _background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _purple,
        primary: _purple,
        surface: Colors.white,
        onSurface: _ink,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 36,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.2,
          color: _ink,
        ),
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.7,
          color: _ink,
        ),
        titleLarge: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: _ink,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: _ink,
        ),
        bodyLarge: TextStyle(fontSize: 16, height: 1.5, color: _ink),
        bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: _ink),
        bodySmall: TextStyle(fontSize: 12, height: 1.4, color: _muted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _purple, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          side: const BorderSide(color: _line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(color: _line, space: 1),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Color(0xFFECE8FF),
        elevation: 0,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    home: AnimatedBuilder(
      animation: controller,
      builder: (context, _) => controller.data.onboarded
          ? _Shell(controller: controller)
          : _Onboarding(controller: controller),
    ),
  );
}

class _Shell extends StatefulWidget {
  const _Shell({required this.controller});
  final HeroController controller;
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> with WidgetsBindingObserver {
  int selected = 0;
  Timer? ticker;
  static const labels = [
    'Сегодня',
    'Входящие',
    'Календарь',
    'Привычки',
    'Мой прогресс',
  ];
  static const icons = [
    Icons.wb_sunny_outlined,
    Icons.inbox_outlined,
    Icons.calendar_month_outlined,
    Icons.spa_outlined,
    Icons.auto_awesome_outlined,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = Timer.periodic(
      const Duration(minutes: 1),
      (_) => widget.controller.refreshDate(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.refreshDate();
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final pages = <Widget>[
      _TodayPage(controller: c, onInbox: () => setState(() => selected = 1)),
      _InboxPage(controller: c),
      _CalendarPage(controller: c),
      _HabitsPage(controller: c),
      _ProgressPage(controller: c),
    ];
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              Container(
                width: 228,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(right: BorderSide(color: _line)),
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    const _Brand(),
                    const SizedBox(height: 48),
                    for (var i = 0; i < labels.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: selected == i
                              ? const Color(0xFFF0EDFF)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() => selected = i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 15,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    icons[i],
                                    color: selected == i ? _purple : _muted,
                                    size: 21,
                                  ),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: Text(
                                      labels[i],
                                      style: TextStyle(
                                        color: selected == i ? _purple : _muted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    if (c.data.gamification)
                      _Panel(
                        color: const Color(0xFFF6F4FF),
                        padding: 18,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _HeroBadge(size: 44),
                            const SizedBox(height: 14),
                            Text(
                              'Уровень ${c.data.level}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _XpBar(data: c.data),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    TextButton.icon(
                      onPressed: () => _settings(context, c),
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: const Text('Настройки'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Маленькие шаги.\nТвой собственный темп.',
                      style: TextStyle(
                        fontSize: 12,
                        color: _muted,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Column(
                children: [
                  if (!wide)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                      child: Row(
                        children: [
                          const _Brand(small: true),
                          const Spacer(),
                          IconButton(
                            onPressed: () => _settings(context, c),
                            tooltip: 'Настройки',
                            icon: const Icon(Icons.tune_rounded),
                          ),
                        ],
                      ),
                    ),
                  if (c.error != null)
                    MaterialBanner(
                      content: Text(c.error!),
                      actions: [
                        TextButton(
                          onPressed: c.dismissError,
                          child: const Text('Понятно'),
                        ),
                      ],
                    ),
                  SizedBox(
                    height: 2,
                    child: c.saving ? const LinearProgressIndicator() : null,
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: pages[selected],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: selected,
              onDestinationSelected: (i) => setState(() => selected = i),
              destinations: [
                for (var i = 0; i < labels.length; i++)
                  NavigationDestination(
                    icon: Icon(icons[i]),
                    label: i == 4 ? 'Прогресс' : labels[i],
                  ),
              ],
            ),
    );
  }
}

class _Onboarding extends StatefulWidget {
  const _Onboarding({required this.controller});
  final HeroController controller;
  @override
  State<_Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<_Onboarding> {
  final name = TextEditingController();
  int budget = 120;
  bool game = true;
  bool examples = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Brand(),
                const SizedBox(height: 36),
                const _HeroBadge(size: 90),
                const SizedBox(height: 24),
                Text(
                  'Твой день.\nТвой ритм.',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Выгрузи дела из головы. MyHero поможет выбрать главное и собрать план, на который хватит сил.',
                  style: TextStyle(color: _muted, fontSize: 16, height: 1.6),
                ),
                const SizedBox(height: 28),
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: name,
                        maxLength: 40,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Как тебя называть?',
                          hintText: 'Имя или ник',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'Сколько времени выделим на задачи?',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final value in [60, 120, 180])
                            ChoiceChip(
                              label: Text('${value ~/ 60} ч'),
                              selected: budget == value,
                              onSelected: (_) => setState(() => budget = value),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Это время на задачи поверх встреч и занятий. Его можно менять каждый день.',
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: game,
                        onChanged: (v) => setState(() => game = v),
                        title: const Text('XP и уровни'),
                        subtitle: const Text(
                          'Прогресс без штрафов за пропуски',
                        ),
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: examples,
                        onChanged: (v) => setState(() => examples = v ?? false),
                        title: const Text('Добавить примеры для знакомства'),
                        subtitle: const Text('3 задачи и 1 привычка'),
                      ),
                      if (widget.controller.error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            widget.controller.error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const Key('onboarding_start'),
                          onPressed: widget.controller.saving
                              ? null
                              : () => widget.controller.onboard(
                                  name: name.text,
                                  budget: budget,
                                  gamification: game,
                                  examples: examples,
                                ),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text('Начать свой путь'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Center(
                  child: Text(
                    'Без регистрации. Данные сохраняются на этом устройстве.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
