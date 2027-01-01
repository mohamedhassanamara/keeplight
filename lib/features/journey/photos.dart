import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../content/content.dart';
import '../../content/labels.dart';
import '../../core/draw.dart';
import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/milestones.dart';
import '../../domain/types.dart';
import '../../services/media.dart';
import '../../store/app_store.dart';

/// Takes a photo into the app's own folder: never the gallery, never sent
/// anywhere, never looked at by any code. Returns its relative path.
Future<String?> takePhoto(
  BuildContext context, {
  required String folder,
  bool face = false,
  String? ghost,
}) async {
  final file = await Navigator.of(context, rootNavigator: true).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _Camera(face: face, ghost: ghost),
    ),
  );
  if (file == null) return null;
  return Media.importIntoDocuments(file, folder, face ? 'selfie' : 'photo');
}

Future<void> addSelfie(BuildContext context, Milestone m) async {
  final store = context.read<AppStore>();
  final before = store.selfies.values.toList()
    ..sort((a, b) => a.takenAt.compareTo(b.takenAt));
  final path = await takePhoto(
    context,
    folder: 'selfies',
    face: true,
    ghost: before.where((s) => Media.exists(s.path)).firstOrNull?.path,
  );
  if (path == null) return;
  await store.setSelfie(
    MilestoneSelfie(milestoneId: m.name, path: path, takenAt: store.now),
  );
  feelDone();
}

class _Camera extends StatefulWidget {
  const _Camera({required this.face, this.ghost});
  final bool face;

  /// An earlier photo, shown very lightly to line up with.
  final String? ghost;
  @override
  State<_Camera> createState() => _CameraState();
}

enum _Access { wait, ok, denied, blocked, none }

class _CameraState extends State<_Camera> with WidgetsBindingObserver {
  _Access _access = _Access.wait;
  CameraController? _cam;
  String? _shot;
  bool _busy = false, _starting = false;
  late bool _front = widget.face;
  bool _ghost = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_ask());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_cam?.dispose());
    super.dispose();
  }

  // Lets the camera go in the background, and looks again after Settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_cam == null && _shot == null) unawaited(_ask(request: false));
    } else if (state == AppLifecycleState.paused) {
      final c = _cam;
      if (mounted) setState(() => _cam = null);
      unawaited(c?.dispose());
    }
  }

  Future<void> _ask({bool request = true}) async {
    final p = request
        ? await Permission.camera.request()
        : await Permission.camera.status;
    if (!mounted) return;
    if (!p.isGranted) {
      setState(
        () =>
            _access = p.isPermanentlyDenied ? _Access.blocked : _Access.denied,
      );
      return;
    }
    await _start();
  }

  Future<void> _start() async {
    // Android's permission prompt pauses the app, so the answer and the
    // return to the app both ask for the camera.
    if (_starting) return;
    _starting = true;
    try {
      // Closed first: on Android, closing one camera stops all of them.
      final old = _cam;
      if (old != null) {
        setState(() => _cam = null);
        await old.dispose();
      }
      final all = await availableCameras();
      if (all.isEmpty) {
        if (mounted) setState(() => _access = _Access.none);
        return;
      }
      final want = _front
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final cam = CameraController(
        all.firstWhere((c) => c.lensDirection == want, orElse: () => all.first),
        ResolutionPreset.high,
        enableAudio: false,
      );
      await cam.initialize();
      if (!mounted) return await cam.dispose();
      setState(() {
        _cam = cam;
        _access = _Access.ok;
      });
    } catch (_) {
      if (mounted) setState(() => _access = _Access.none);
    } finally {
      _starting = false;
    }
  }

  Future<void> _take() async {
    final cam = _cam;
    if (cam == null || _busy) return;
    setState(() => _busy = true);
    try {
      final f = await cam.takePicture();
      Feel.medium();
      if (mounted) setState(() => _shot = f.path);
    } catch (_) {
      if (mounted) showToast(context, tr('That did not work. Try once more.'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cam = _cam;
    final shot = _shot;
    final ghost = widget.ghost;
    return Theme(
      data: buildTheme(Palette.night),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          body: DefaultTextStyle(
            style: Type.body.copyWith(
              color: context.c.text,
              fontFamily: Type.family,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (shot != null)
                  Image.file(File(shot), fit: BoxFit.cover)
                else if (_access == _Access.ok && cam != null) ...[
                  _Cover(cam),
                  if (widget.face)
                    CustomPaint(painter: _GuidePainter(context.c.light)),
                  if (ghost != null && _ghost)
                    Opacity(
                      opacity: .28,
                      child: Image.file(
                        Media.resolve(ghost),
                        fit: BoxFit.cover,
                        cacheWidth: 900,
                        errorBuilder: (_, _, _) => const SizedBox(),
                      ),
                    ),
                ] else if (_access != _Access.wait)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Empty(
                        title: _access == _Access.none
                            ? tr('No camera here')
                            : tr('The camera is off for Keeplight'),
                        body: _access == _Access.none
                            ? tr(
                                'The camera could not be started on this device.',
                              )
                            : tr(
                                'It is only used when you take a photo here. Photos stay on this phone.',
                              ),
                        action: switch (_access) {
                          _Access.blocked => tr('Open phone settings'),
                          _Access.denied => tr('Allow it'),
                          _ => null,
                        },
                        onAction: () => unawaited(
                          _access == _Access.blocked
                              ? openAppSettings()
                              : _ask(),
                        ),
                      ),
                    ),
                  ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconTap(
                              Ic.close,
                              label: tr('Close'),
                              filled: true,
                              onTap: () {
                                Media.deleteTemp(shot);
                                Navigator.pop(context);
                              },
                            ),
                            const Spacer(),
                            if (shot == null && cam != null) ...[
                              if (ghost != null)
                                IconTap(
                                  Ic.image,
                                  label: tr('Show the first photo behind'),
                                  filled: true,
                                  color: _ghost ? context.c.light : null,
                                  onTap: () => setState(() => _ghost = !_ghost),
                                ),
                              const SizedBox(width: 8),
                              IconTap(
                                Ic.undo,
                                label: tr('Turn the camera'),
                                filled: true,
                                onTap: () {
                                  _front = !_front;
                                  unawaited(_start());
                                },
                              ),
                            ],
                          ],
                        ),
                        const Spacer(),
                        if (shot != null) ...[
                          LampButton(
                            tr('Keep this one'),
                            onTap: () => Navigator.pop(context, shot),
                          ),
                          TextAction(
                            tr('Take another'),
                            color: Colors.white,
                            onTap: () {
                              Media.deleteTemp(shot);
                              setState(() => _shot = null);
                              if (_cam == null) unawaited(_start());
                            },
                          ),
                        ] else if (cam != null)
                          Press(
                            label: tr('Take the photo'),
                            onTap: _busy ? null : () => unawaited(_take()),
                            scale: .9,
                            child: Container(
                              width: 78,
                              height: 78,
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(
                                  color: context.c.light,
                                  width: 5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover(this.cam);
  final CameraController cam;
  @override
  Widget build(BuildContext context) {
    final s = cam.value.previewSize;
    if (s == null) return const SizedBox();
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: math.min(s.width, s.height),
          height: math.max(s.width, s.height),
          child: CameraPreview(cam),
        ),
      ),
    );
  }
}

/// An oval and an eye line, so photos months apart can be compared.
class _GuidePainter extends CustomPainter {
  _GuidePainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final m = Offset(s.width / 2, s.height * .43);
    final w = s.width * .62;
    final line = lineOf(color.withValues(alpha: .85), 2.5);
    c
      ..drawOval(Rect.fromCenter(center: m, width: w, height: w * 1.35), line)
      ..drawLine(
        m + Offset(-w * .3, -w * .12),
        m + Offset(-w * .12, -w * .12),
        line,
      )
      ..drawLine(
        m + Offset(w * .12, -w * .12),
        m + Offset(w * .3, -w * .12),
        line,
      );
  }

  @override
  bool shouldRepaint(_GuidePainter old) => false;
}

// ---------------------------------------------------------------------- lock

/// Shows [child] only after Face ID, Touch ID or the phone's code, if the
/// user turned that on. Locks again when the app goes to the background.
class PhotoLock extends StatefulWidget {
  const PhotoLock({super.key, required this.child});
  final Widget child;
  @override
  State<PhotoLock> createState() => _PhotoLockState();
}

Future<bool> unlockPhotos() async {
  try {
    return await LocalAuthentication().authenticate(
      localizedReason: tr('To see your photos'),
    );
  } catch (_) {
    return false;
  }
}

class _PhotoLockState extends State<PhotoLock> with WidgetsBindingObserver {
  bool _open = false, _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open = !context.read<AppStore>().flag('lockPhotos', or: false);
    if (!_open) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        !_asking &&
        context.read<AppStore>().flag('lockPhotos', or: false)) {
      setState(() => _open = false);
    }
  }

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    final ok = await unlockPhotos();
    _asking = false;
    if (mounted) setState(() => _open = ok);
  }

  @override
  Widget build(BuildContext context) => _open
      ? widget.child
      : SubPage(
          children: [
            const SizedBox(height: 60),
            Empty(
              art: Icon(Ic.lock, size: 48, color: context.c.muted),
              title: tr('Your photos are locked'),
              body: tr(
                'Only you can open them, with the same unlock as this phone.',
              ),
              action: tr('Unlock'),
              onAction: () => unawaited(_ask()),
            ),
          ],
        );
}

// -------------------------------------------------------------------- photos

class _Photo extends StatelessWidget {
  const _Photo(this.selfie);
  final MilestoneSelfie selfie;
  @override
  Widget build(BuildContext context) => Image.file(
    Media.resolve(selfie.path),
    fit: BoxFit.cover,
    cacheWidth: 1200,
    gaplessPlayback: true,
    semanticLabel: tr('Your photo from {date}', {
      'date': dateText(selfie.takenAt),
    }),
    errorBuilder: (_, _, _) => ColoredBox(
      color: context.c.raised,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            tr('This photo is no longer on the phone.'),
            textAlign: TextAlign.center,
            style: Type.small.copyWith(color: context.c.muted),
          ),
        ),
      ),
    ),
  );
}

class PhotoPage extends StatelessWidget {
  const PhotoPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => PhotoLock(
    child: Builder(
      builder: (context) {
        final store = context.watch<AppStore>();
        final m = Milestone.fromId(id);
        final photo = store.selfies[id];
        if (m == null || photo == null) {
          return SubPage(
            children: [
              Empty(
                title: tr('No photo here'),
                body: tr('It was deleted, or never taken. Both are fine.'),
              ),
            ],
          );
        }
        return SubPage(
          title: Content.milestones[m]!.when,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Corner.card),
                child: _Photo(photo),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              longDate(photo.takenAt),
              style: Type.body.copyWith(color: context.c.muted),
            ),
            const SizedBox(height: 16),
            SoftButton(
              tr('Take a new one'),
              icon: Ic.camera,
              onTap: () => unawaited(addSelfie(context, m)),
            ),
            TextAction(
              tr('Delete it'),
              color: context.c.coral,
              onTap: () async {
                final yes = await confirm(
                  context,
                  title: tr('Delete this photo?'),
                  body: tr(
                    'It is removed from this phone and can’t be brought back.',
                  ),
                  yes: tr('Delete it'),
                );
                if (!yes) return;
                await store.removeSelfie(id);
                if (context.mounted) leave(context);
              },
            ),
          ],
        );
      },
    ),
  );
}

/// Two photos, one frame, and a line to pull between them.
class ComparePage extends StatefulWidget {
  const ComparePage({super.key});
  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  double _x = .5;
  int? _a, _b;

  @override
  Widget build(BuildContext context) => PhotoLock(
    child: Builder(
      builder: (context) {
        final c = context.c;
        final all = context.watch<AppStore>().selfies.values.toList()
          ..sort((a, b) => a.takenAt.compareTo(b.takenAt));
        if (all.length < 2) {
          return SubPage(
            title: tr('Your photos'),
            children: [
              Empty(
                title: tr('Two photos make a comparison'),
                body: tr(
                  'Open a place you have reached and add a photo there.',
                ),
              ),
            ],
          );
        }
        final a = all[(_a ?? 0).clamp(0, all.length - 1)];
        final b = all[(_b ?? all.length - 1).clamp(0, all.length - 1)];
        Widget pick(int at, ValueChanged<int> set) => SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, s) in all.indexed)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoicePill(
                    label: dateText(s.takenAt),
                    on: i == at,
                    onTap: () => setState(() => set(i)),
                  ),
                ),
            ],
          ),
        );
        return SubPage(
          title: tr('Your photos'),
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: LayoutBuilder(
                builder: (context, box) => Semantics(
                  slider: true,
                  label: tr('Compare {a} and {b}', {
                    'a': dateText(a.takenAt),
                    'b': dateText(b.takenAt),
                  }),
                  value: '${(_x * 100).round()}%',
                  increasedValue: '${((_x + .1).clamp(0, 1) * 100).round()}%',
                  decreasedValue: '${((_x - .1).clamp(0, 1) * 100).round()}%',
                  onIncrease: () => setState(() => _x = math.min(1, _x + .1)),
                  onDecrease: () => setState(() => _x = math.max(0, _x - .1)),
                  child: GestureDetector(
                    onTapDown: (d) =>
                        setState(() => _x = d.localPosition.dx / box.maxWidth),
                    onHorizontalDragUpdate: (d) => setState(
                      () =>
                          _x = (d.localPosition.dx / box.maxWidth).clamp(0, 1),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Corner.card),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _Photo(b),
                          ClipRect(clipper: _Left(_x), child: _Photo(a)),
                          Positioned(
                            left: box.maxWidth * _x - 1.5,
                            top: 0,
                            bottom: 0,
                            width: 3,
                            child: ColoredBox(color: c.light),
                          ),
                          Positioned(
                            left: box.maxWidth * _x - 22,
                            top: box.maxHeight / 2 - 22,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.light,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (final turn in [2, 0])
                                    RotatedBox(
                                      quarterTurns: turn,
                                      child: Icon(
                                        Ic.play,
                                        size: 14,
                                        color: c.onLight,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(tr('Left'), style: Type.label.copyWith(color: c.muted)),
            const SizedBox(height: 6),
            pick(all.indexOf(a), (i) => _a = i),
            const SizedBox(height: 12),
            Text(tr('Right'), style: Type.label.copyWith(color: c.muted)),
            const SizedBox(height: 6),
            pick(all.indexOf(b), (i) => _b = i),
            const SizedBox(height: 20),
            Note(
              tr(
                'Nobody looks at these but you. The app does not analyse them.',
              ),
              icon: Ic.lock,
            ),
          ],
        );
      },
    ),
  );
}

class _Left extends CustomClipper<Rect> {
  _Left(this.x);
  final double x;
  @override
  Rect getClip(Size s) => Rect.fromLTRB(0, 0, s.width * x, s.height);
  @override
  bool shouldReclip(_Left old) => old.x != x;
}
