import 'dart:ui' as ui;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/sos/sos_screen.dart';
import 'screens/about_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/log_screen.dart';
import 'screens/milestones_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/selfie_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/slip_screen.dart';
import 'screens/today_screen.dart';
import 'services/haptics.dart';
import 'store/app_store.dart';
import 'theme/theme.dart';
import 'widgets/motion.dart';

/// Routes that exist only before onboarding, and routes reachable either way.
const _onboardingOnly = {'/onboarding'};
const _alwaysAllowed = {'/about'};

GoRouter buildRouter(AppStore store, {String initialLocation = '/'}) => GoRouter(
  initialLocation: initialLocation,
  // Re-run `redirect` whenever the store changes: when `onboarded` flips,
  // the router moves the user with no manual navigation call.
  refreshListenable: store,
  redirect: (context, state) {
    final path = state.matchedLocation;
    if (_alwaysAllowed.contains(path)) return null;
    if (!store.onboarded) {
      return _onboardingOnly.contains(path) ? null : '/onboarding';
    }
    if (_onboardingOnly.contains(path)) return '/';
    return null;
  },
  routes: [
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
    GoRoute(path: '/about', builder: (_, _) => const AboutScreen()),
    GoRoute(
      path: '/sos',
      pageBuilder: (_, state) => CustomTransitionPage(
        key: state.pageKey,
        fullscreenDialog: true,
        child: const SosScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    ),
    GoRoute(
      path: '/slip',
      pageBuilder: (_, state) => MaterialPage(
        key: state.pageKey,
        fullscreenDialog: true,
        child: const SlipScreen(),
      ),
    ),
    GoRoute(
      path: '/selfie/:milestoneId',
      pageBuilder: (_, state) => MaterialPage(
        key: state.pageKey,
        fullscreenDialog: true,
        child: SelfieScreen(milestoneId: state.pathParameters['milestoneId']!),
      ),
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => TabsShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/', builder: (_, _) => const TodayScreen())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/milestones',
              builder: (_, _) => const MilestonesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/log', builder: (_, _) => const LogScreen())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/insights',
              builder: (_, _) => const InsightsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (_, _) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

class TabsShell extends StatelessWidget {
  const TabsShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _tabs = [
    (
      label: 'Today',
      icon: Icons.monitor_heart_outlined,
      active: Icons.monitor_heart,
    ),
    (
      label: 'Milestones',
      icon: Icons.emoji_events_outlined,
      active: Icons.emoji_events,
    ),
    (label: 'Log', icon: Icons.edit_note_outlined, active: Icons.edit_note),
    (
      label: 'Insights',
      icon: Icons.insert_chart_outlined,
      active: Icons.insert_chart,
    ),
    (label: 'Settings', icon: Icons.settings_outlined, active: Icons.settings),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    backgroundColor: Colors.transparent,
    body: AmbientBackground(child: shell),
    bottomNavigationBar: ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.72),
            border: Border(
              top: BorderSide(color: AppColors.border.withValues(alpha: 0.6)),
            ),
          ),
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            height: 68,
            indicatorColor: AppColors.primaryDim,
            animationDuration: const Duration(milliseconds: 450),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (s) => TextStyle(
                fontSize: 12,
                fontWeight: s.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: s.contains(WidgetState.selected)
                    ? AppColors.text
                    : AppColors.textMuted,
              ),
            ),
            selectedIndex: shell.currentIndex,
            onDestinationSelected: (i) {
              if (i != shell.currentIndex) Haptics.tap();
              shell.goBranch(i, initialLocation: i == shell.currentIndex);
            },
            destinations: [
              for (final t in _tabs)
                NavigationDestination(
                  icon: Icon(t.icon, color: AppColors.textMuted),
                  selectedIcon: Icon(t.active, color: AppColors.primary),
                  label: t.label,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class InterceptApp extends StatelessWidget {
  const InterceptApp({super.key, required this.router});
  final GoRouter router;

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Intercept',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    themeMode: ThemeMode.dark,
    routerConfig: router,
  );
}
