import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'content/content.dart';
import 'core/l10n.dart';
import 'debug/demo.dart';
import 'services/media.dart';
import 'services/native.dart';
import 'services/notifications.dart';
import 'store/app_store.dart';

Future<void> main() async {
  final since = Stopwatch()..start();
  final binding = WidgetsFlutterBinding.ensureInitialized();
  if (!kReleaseMode) {
    binding.addPostFrameCallback(
      (_) => debugPrint('First frame after ${since.elapsedMilliseconds} ms'),
    );
  }
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Readex Pro', 'ReadexPro-OFL'),
      ('Phosphor Icons', 'Phosphor-LICENSE'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/fonts/$file.txt'));
    }
    yield const LicenseEntryWithLineBreaks(
      ['Kokoro-82M (recorded voice)'],
      'The guide’s voice was generated with Kokoro-82M v1.0, '
      'https://huggingface.co/hexgrad/Kokoro-82M, Apache License 2.0. '
      'The model is not part of this app.',
    );
  });

  // Only what the first frame needs. The database opens behind it, so SOS
  // is there at once.
  final place = Native.launch();
  L10n.hours24 = binding.platformDispatcher.alwaysUse24HourFormat;
  await L10n.load(binding.platformDispatcher.locales);
  await Content.load();
  await Demo.start();
  final store = AppStore();
  runApp(
    ChangeNotifierProvider.value(
      value: store,
      child: InterceptApp(opensSos: await place == 'sos'),
    ),
  );
  unawaited(
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
  );
  unawaited(_open(store));
}

Future<void> _open(AppStore store) async {
  if (!await Demo.prepare()) await Media.init();
  await store.boot();
  try {
    final route = await Notifications.init();
    if (route != null) Notifications.onTap?.call(route);
  } catch (_) {
    // Reminders are optional; the app works without them.
  }
}
