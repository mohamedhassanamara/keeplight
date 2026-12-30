import 'package:flutter/foundation.dart';

import '../db/repository.dart' as repo;
import '../domain/types.dart';
import '../services/media.dart';
import '../services/notifications.dart';

/// The app's single source of state. Screens read from it and call its
/// actions; only the store talks to the repository and media files.
class AppStore extends ChangeNotifier {
  bool ready = false;
  String? error;
  Settings? settings;
  List<CravingEvent> events = []; // newest first
  Map<String, MilestoneSelfie> selfies = {};
  List<WishItem> wishlist = [];

  bool get onboarded => settings?.onboarded ?? false;

  Future<void> boot() async {
    try {
      final results = await Future.wait([
        repo.loadSettings(),
        repo.listEvents(),
        repo.listSelfies(),
        repo.listWishlist(),
      ]);
      settings = results[0] as Settings?;
      events = results[1] as List<CravingEvent>;
      selfies = {
        for (final s in results[2] as List<MilestoneSelfie>) s.milestoneId: s,
      };
      wishlist = results[3] as List<WishItem>;
      ready = true;
      error = null;
    } catch (e) {
      error = e.toString();
      ready = false;
    }
    notifyListeners();
    await _syncReminders();
  }

  Future<void> saveSettings(Settings Function(Settings current) update) async {
    final previous = settings;
    final next = update(previous ?? defaultSettings);
    await repo.saveSettings(next);
    settings = next;
    notifyListeners();
    final windowsChanged =
        previous == null ||
        !listEquals(previous.dangerWindows, next.dangerWindows) ||
        previous.remindersEnabled != next.remindersEnabled ||
        previous.onboarded != next.onboarded;
    if (windowsChanged) await _syncReminders();
  }

  /// Keeps scheduled reminders in line with settings, whatever screen changed them.
  Future<void> _syncReminders() async {
    try {
      final s = settings;
      if (s == null || !s.onboarded) {
        await Notifications.cancelDangerWindowReminders();
      } else {
        await Notifications.syncDangerWindowReminders(
          s.dangerWindows,
          s.remindersEnabled,
        );
      }
    } catch (_) {
      // Reminders are best effort; never block the app on them.
    }
  }

  void _sortEvents() => events.sort((a, b) => b.at.compareTo(a.at));

  Future<CravingEvent> logEvent(CravingEvent input) async {
    final id = await repo.insertEvent(input);
    final event = input.withId(id);
    events = [event, ...events];
    _sortEvents();
    notifyListeners();
    return event;
  }

  Future<void> importEvents(List<CravingEvent> input) async {
    await repo.insertEvents(input);
    events = await repo.listEvents();
    notifyListeners();
  }

  Future<void> removeEvent(int id) async {
    await repo.deleteEvent(id);
    events = events.where((e) => e.id != id).toList();
    notifyListeners();
  }

  Future<void> setSelfie(MilestoneSelfie selfie) async {
    final previous = selfies[selfie.milestoneId];
    await repo.upsertSelfie(selfie);
    // Only delete the old file after the database points at the new one.
    if (previous != null && previous.path != selfie.path) {
      Media.deleteDocumentFile(previous.path);
    }
    selfies = {...selfies, selfie.milestoneId: selfie};
    notifyListeners();
  }

  Future<void> removeSelfie(String milestoneId) async {
    final previous = selfies[milestoneId];
    await repo.deleteSelfie(milestoneId);
    if (previous != null) Media.deleteDocumentFile(previous.path);
    selfies = {...selfies}..remove(milestoneId);
    notifyListeners();
  }

  Future<void> addWish(String title, double price) async {
    final item = await repo.addWishItem(title, price);
    wishlist = [...wishlist, item]..sort((a, b) => a.price.compareTo(b.price));
    notifyListeners();
  }

  Future<void> removeWish(int id) async {
    await repo.deleteWishItem(id);
    wishlist = wishlist.where((w) => w.id != id).toList();
    notifyListeners();
  }

  Future<void> resetAll() async {
    await repo.resetAllData();
    Media.deleteDocumentFolder('voice');
    Media.deleteDocumentFolder('selfies');
    settings = null;
    events = [];
    selfies = {};
    wishlist = [];
    notifyListeners();
    await _syncReminders();
  }
}
