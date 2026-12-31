import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/feel.dart';
import 'core/l10n.dart';
import 'core/motion.dart';
import 'core/theme.dart';
import 'debug/demo.dart';
import 'features/coast/coast_page.dart';
import 'features/journey/journey_page.dart';
import 'features/journey/milestone_page.dart';
import 'features/journey/money_page.dart';
import 'features/journey/photos.dart';
import 'features/keeper/collection_page.dart';
import 'features/keeper/keeper_page.dart';
import 'features/keeper/shop_page.dart';
import 'features/moments/moment_screen.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/patterns/history_page.dart';
import 'features/patterns/patterns_page.dart';
import 'features/patterns/week_page.dart';
import 'features/plan/plan_edit_page.dart';
import 'features/plan/plan_page.dart';
import 'features/plan/reasons_page.dart';
import 'features/settings/about_page.dart';
import 'features/settings/backup_page.dart';
import 'features/settings/care_page.dart';
import 'features/settings/reminders_page.dart';
import 'features/settings/settings_page.dart';
import 'features/slip/new_date_page.dart';
import 'features/slip/slip_page.dart';
import 'features/sos/sos_screen.dart';
import 'features/today/checkin_page.dart';
import 'features/today/lessons_page.dart';
import 'features/today/today_page.dart';
import 'services/native.dart';
import 'services/notifications.dart';
import 'shell.dart';
import 'store/app_store.dart';

class KeeplightApp extends StatefulWidget {
  const KeeplightApp({super.key, this.opensSos = false});
  final bool opensSos;

  @override
  State<KeeplightApp> createState() => _KeeplightAppState();
}

class _KeeplightAppState extends State<KeeplightApp>
    with WidgetsBindingObserver {
  late final _router = _build(context.read<AppStore>());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Notifications.onTap = _go;
    Native.onOpen((place) => _go('/$place'));
    Demo.follow(_router.go);
    unawaited(Feel.prepare());
  }

  /// From outside: a widget, a shortcut or a reminder.
  void _go(String route) {
    final here = _router.routerDelegate.currentConfiguration.uri.path;
    if (here == route || here == '/sos') return;
    unawaited(_router.push(route));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(Feel.refreshPower());
    unawaited(context.read<AppStore>().refresh());
  }

  GoRouter _build(AppStore store) => GoRouter(
    initialLocation: widget.opensSos ? '/sos' : Demo.route ?? '/',
    refreshListenable: store.gate,
    redirect: (context, state) {
      final path = state.uri.path;
      if (path == '/sos') return null; // never waits for anything
      if (!store.ready) return path == '/start' ? null : '/start';
      if (!store.onboarded) {
        const open = {'/welcome', '/care', '/slip', '/settings/backup'};
        return open.contains(path) ? null : '/welcome';
      }
      if (path == '/start') return Demo.route ?? '/';
      return path == '/welcome' && !Demo.active ? '/' : null;
    },
    routes: [
      StatefulShellRoute(
        builder: (_, _, shell) => shell,
        navigatorContainerBuilder: (_, shell, children) =>
            Shell(shell: shell, children: children),
        branches: [
          for (final (path, page) in const [
            ('/', TodayPage()),
            ('/journey', JourneyPage()),
            ('/patterns', PatternsPage()),
            ('/keeper', KeeperPage()),
          ])
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: path,
                  pageBuilder: (_, _) => NoTransitionPage(child: page),
                ),
              ],
            ),
        ],
      ),
      GoRoute(path: '/start', pageBuilder: _fade(const StartScreen())),
      GoRoute(path: '/welcome', pageBuilder: _fade(const WelcomeScreen())),
      GoRoute(
        path: '/sos',
        pageBuilder: (_, s) => CustomTransitionPage(
          key: s.pageKey,
          transitionDuration: const Duration(milliseconds: 620),
          reverseTransitionDuration: const Duration(milliseconds: 420),
          child: SosScreen(practice: s.uri.queryParameters['practice'] == '1'),
          transitionsBuilder: (_, a, _, child) =>
              LightReveal(animation: a, child: child),
        ),
      ),
      GoRoute(
        path: '/moment',
        pageBuilder: (_, s) => CustomTransitionPage(
          key: s.pageKey,
          transitionDuration: Motion.slow,
          child: MomentScreen(
            moment: s.extra is Moment ? s.extra! as Moment : demoMoment(),
          ),
          transitionsBuilder: (_, a, _, child) =>
              FadeTransition(opacity: a, child: child),
        ),
      ),
      _page(
        '/slip',
        (s) => SlipPage(
          eventId: int.tryParse(s.uri.queryParameters['id'] ?? ''),
          fromSos: s.uri.queryParameters['sos'] == '1',
        ),
      ),
      _page('/newdate', (_) => const NewDatePage()),
      _page('/checkin', (_) => const CheckInPage()),
      _page('/lessons', (_) => const LessonsPage()),
      _page('/lesson/:id', (s) => LessonPage(id: s.pathParameters['id']!)),
      _page('/plan', (_) => const PlanPage()),
      _page('/plan/reasons', (_) => const ReasonsPage()),
      _page('/plan/voice', (_) => const VoiceNotePage()),
      _page(
        '/plan/edit',
        (s) => PlanEditPage(
          id: int.tryParse(s.uri.queryParameters['id'] ?? ''),
          trigger: s.uri.queryParameters['trigger'],
        ),
      ),
      _page('/money', (_) => const MoneyPage()),
      _page(
        '/milestone/:id',
        (s) => MilestonePage(id: s.pathParameters['id']!),
      ),
      _page('/photo/:id', (s) => PhotoPage(id: s.pathParameters['id']!)),
      _page('/compare', (_) => const ComparePage()),
      _page('/history', (_) => const HistoryPage()),
      GoRoute(path: '/coast', pageBuilder: _fade(const CoastPage())),
      _page('/week', (_) => const WeekPage()),
      _page('/collection', (_) => const CollectionPage()),
      _page('/shop', (_) => const ShopPage()),
      _page('/settings', (_) => const SettingsPage()),
      _page('/settings/reminders', (_) => const RemindersPage()),
      _page('/settings/backup', (_) => const BackupPage()),
      _page('/settings/about', (_) => const AboutPage()),
      _page('/care', (_) => const CarePage()),
    ],
  );

  static GoRoute _page(String path, Widget Function(GoRouterState) build) =>
      GoRoute(path: path, builder: (_, s) => build(s));

  static GoRouterPageBuilder _fade(Widget child) =>
      (_, s) => CustomTransitionPage(
        key: s.pageKey,
        transitionDuration: Motion.slow,
        child: child,
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = switch (Demo.option('light') ??
        context.select<AppStore, String?>((s) => s.pref('theme'))) {
      true || 'light' => ThemeMode.light,
      false || 'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp.router(
      title: 'Keeplight',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: buildTheme(Palette.day),
      darkTheme: buildTheme(Palette.night),
      themeMode: mode,
      themeAnimationDuration: Motion.slow,
      locale: L10n.locale,
      supportedLocales: [L10n.locale],
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        final dark = context.c.dark;
        final scale = Demo.option('text') as num?;
        Widget page = AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: context.c.ground,
              ),
          child: Directionality(
            textDirection: Demo.option('rtl') == true
                ? TextDirection.rtl
                : L10n.direction,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (e) => LastTouch.at = e.position,
              child: DefaultTextStyle(
                style: Type.body.copyWith(
                  color: context.c.text,
                  fontFamily: Type.family,
                ),
                child: child!,
              ),
            ),
          ),
        );
        if (scale != null || Demo.option('still') == true) {
          page = MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: scale == null
                  ? null
                  : TextScaler.linear(scale.toDouble()),
              disableAnimations: Demo.option('still') == true,
            ),
            child: page,
          );
        }
        // A small phone inside a bigger one, for looking at tight layouts.
        final small = Demo.option('size') as List?;
        if (small != null) {
          final size = Size(
            (small[0] as num).toDouble(),
            (small[1] as num).toDouble(),
          );
          page = Align(
            alignment: Alignment.topCenter,
            child: SizedBox.fromSize(
              size: size,
              child: ClipRect(
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    size: size,
                    padding: const EdgeInsets.only(top: 20),
                    viewPadding: const EdgeInsets.only(top: 20),
                    textScaler: scale == null
                        ? null
                        : TextScaler.linear(scale.toDouble()),
                  ),
                  child: page,
                ),
              ),
            ),
          );
        }
        return page;
      },
    );
  }
}
