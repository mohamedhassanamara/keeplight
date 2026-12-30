import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'debug/demo.dart';
import 'services/notifications.dart';
import 'store/app_store.dart';
import 'theme/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(
    ChangeNotifierProvider(create: (_) => AppStore(), child: const Root()),
  );
}

/// Boots storage once, then shows the app, an error, or a spinner.
class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  GoRouter? _router;
  String? _pendingPayload;

  @override
  void initState() {
    super.initState();
    Notifications.onTap = _openFromNotification;
    _boot();
  }

  Future<void> _boot() async {
    final store = context.read<AppStore>();
    await Demo.prepare();
    try {
      _pendingPayload = await Notifications.init();
    } catch (_) {
      // Notifications are optional; the app works without them.
    }
    await store.boot();
  }

  /// Opens SOS when a reminder is tapped (app running, backgrounded, or launched by it).
  void _openFromNotification(String? payload) {
    final router = _router;
    if (router == null) {
      _pendingPayload = payload; // handled once the router exists
      return;
    }
    if (Notifications.isSosPayload(payload) &&
        context.read<AppStore>().onboarded) {
      router.push('/sos');
    }
  }

  @override
  void dispose() {
    Notifications.onTap = null;
    _router?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    if (store.error != null) {
      return _Bare(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Spacing.md,
          children: [
            const Text(
              'Could not open local data',
              style: TextStyle(
                color: AppColors.danger,
                fontSize: FontSizes.title,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              store.error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: FontSizes.small,
              ),
            ),
          ],
        ),
      );
    }
    if (!store.ready) {
      return const _Bare(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_router == null) {
      _router = buildRouter(store, initialLocation: Demo.route ?? '/');
      Demo.follow(_router!.go);
      final payload = _pendingPayload;
      _pendingPayload = null;
      if (payload != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _openFromNotification(payload),
        );
      }
    }
    return InterceptApp(router: _router!);
  }
}

class _Bare extends StatelessWidget {
  const _Bare({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(Spacing.xl),
        child: Center(child: child),
      ),
    ),
  );
}
