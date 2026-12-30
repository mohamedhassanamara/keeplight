import 'dart:io';

import 'package:camera/camera.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../domain/milestones.dart';
import '../domain/types.dart';
import '../services/haptics.dart';
import '../services/media.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';

/// Full-screen front camera for /selfie/:milestoneId. Capture → preview →
/// Retake or Use photo. Kept photos are copied into documents/selfies/.
class SelfieScreen extends StatefulWidget {
  const SelfieScreen({super.key, required this.milestoneId});
  final String milestoneId;

  @override
  State<SelfieScreen> createState() => _SelfieScreenState();
}

enum _CameraAccess { loading, granted, denied, permanentlyDenied }

class _SelfieScreenState extends State<SelfieScreen>
    with WidgetsBindingObserver {
  _CameraAccess _access = _CameraAccess.loading;
  CameraController? _controller;
  String? _cameraError;
  String? _capturedPath; // temporary, in cache
  bool _busy = false;

  Milestone? get _milestone => findMilestone(widget.milestoneId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission(request: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  // Coming back from system Settings: re-check, and release the camera in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_access != _CameraAccess.granted) {
        _checkPermission(request: false);
      } else if (_controller == null && _capturedPath == null) {
        _startCamera();
      }
    } else if (state == AppLifecycleState.inactive) {
      final c = _controller;
      _controller = null;
      c?.dispose();
      if (mounted) setState(() {});
    }
  }

  Future<void> _checkPermission({required bool request}) async {
    var status = await Permission.camera.status;
    if (!status.isGranted && request) {
      status = await Permission.camera.request();
    }
    if (!mounted) return;
    setState(() {
      _access = status.isGranted
          ? _CameraAccess.granted
          : status.isPermanentlyDenied
          ? _CameraAccess.permanentlyDenied
          : _CameraAccess.denied;
    });
    if (status.isGranted && _controller == null) await _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() => _cameraError = 'No camera was found on this device.');
        }
        return;
      }
      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        front,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _cameraError = null;
      });
    } catch (e) {
      debugPrint('Camera start failed: $e');
      if (mounted) {
        setState(
          () => _cameraError = 'The camera could not be started. Close this screen and try again.',
        );
      }
    }
  }

  void _close() {
    Media.deleteTemp(_capturedPath);
    context.pop();
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy) return;
    setState(() => _busy = true);
    try {
      final photo = await c.takePicture();
      Haptics.tap();
      if (mounted) setState(() => _capturedPath = photo.path);
    } catch (e) {
      debugPrint('takePicture failed: $e');
      if (mounted) {
        await infoDialog(
          context,
          'Could not take the photo',
          'Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _retake() {
    Media.deleteTemp(_capturedPath);
    setState(() => _capturedPath = null);
  }

  Future<void> _keep() async {
    final captured = _capturedPath;
    final milestone = _milestone;
    if (captured == null || milestone == null) return;
    final store = context.read<AppStore>();
    setState(() => _busy = true);
    try {
      final relative = await Media.importIntoDocuments(
        captured,
        'selfies',
        'selfie-${milestone.id}',
      );
      await store.setSelfie(
        MilestoneSelfie(
          milestoneId: milestone.id,
          path: relative,
          takenAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      _capturedPath = null;
      if (mounted) context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      debugPrint('Saving selfie failed: $e');
      await infoDialog(
        context,
        'Could not save the selfie',
        'Please try again.',
      );
    }
  }

  Widget _message(
    String title, {
    String? body,
    String? actionLabel,
    VoidCallback? onAction,
  }) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.md,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: FontSizes.title,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (body != null)
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: FontSizes.body,
                  height: 1.4,
                ),
              ),
            if (actionLabel != null && onAction != null)
              PrimaryButton(title: actionLabel, onPressed: onAction),
            PrimaryButton(
              variant: ButtonVariant.secondary,
              title: 'Close',
              onPressed: _close,
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final milestone = _milestone;
    final settings = context.select<AppStore, Settings?>((s) => s.settings);

    // ----- guard states -----
    if (milestone == null || settings == null) {
      return _message('Milestone not found');
    }
    if (!isUnlocked(
      milestone,
      DateTime.now().millisecondsSinceEpoch - settings.quitAt,
    )) {
      return _message(
        'Still locked',
        body: 'You can take this selfie once the milestone unlocks.',
      );
    }
    switch (_access) {
      case _CameraAccess.loading:
        return const Scaffold(backgroundColor: Colors.black);
      case _CameraAccess.denied:
      case _CameraAccess.permanentlyDenied:
        final canAsk = _access == _CameraAccess.denied;
        return _message(
          'Camera access',
          body: 'Intercept uses the front camera only for milestone selfies. Photos never leave this phone.',
          actionLabel: canAsk ? 'Allow camera' : 'Open Settings',
          onAction: canAsk
              ? () => _checkPermission(request: true)
              : openAppSettings,
        );
      case _CameraAccess.granted:
        break;
    }
    if (_cameraError != null) {
      return _message('Camera unavailable', body: _cameraError);
    }

    // ----- preview after capture -----
    final captured = _capturedPath;
    if (captured != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.md),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.lg),
                    child: Semantics(
                      label: 'Your selfie preview',
                      image: true,
                      child: Image.file(
                        File(captured),
                        fit: BoxFit.cover,
                        width: double.infinity,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Spacing.lg),
                child: Row(
                  spacing: Spacing.md,
                  children: [
                    Expanded(
                      child: PrimaryButton(
                        variant: ButtonVariant.secondary,
                        title: 'Retake',
                        disabled: _busy,
                        onPressed: _retake,
                      ),
                    ),
                    Expanded(
                      child: PrimaryButton(
                        title: _busy ? 'Saving…' : 'Use photo',
                        disabled: _busy,
                        onPressed: _keep,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // ----- live camera -----
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${milestone.label}: ${milestone.title}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: FontSizes.body,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close camera',
                    onPressed: _close,
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.lg),
                  child: ready
                      ? Center(child: CameraPreview(controller))
                      : const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Spacing.xl),
              child: Semantics(
                button: true,
                label: 'Take selfie',
                enabled: ready && !_busy,
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: ready && !_busy ? _capture : null,
                  child: Opacity(
                    opacity: ready && !_busy ? 1 : 0.5,
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary, width: 5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
