import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../services/backup.dart';
import '../../store/app_store.dart';

/// One file with everything: entries, photos and recordings.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  String? _busy;

  Future<void> _save() async {
    setState(() => _busy = tr('Packing everything…'));
    File? file;
    try {
      file = await Backup.export(DateTime.now());
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/zip')],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          tr('The backup could not be made. Is there free space left?'),
        );
      }
    } finally {
      try {
        file?.deleteSync();
      } catch (_) {
        // The system clears this folder itself.
      }
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _restore() async {
    final store = context.read<AppStore>();
    final picked = await FilePicker.pickFiles();
    final path = picked.firstOrNull?.path;
    if (path == null || !mounted) return;
    if (store.onboarded) {
      final yes = await confirm(
        context,
        title: tr('Replace everything in the app?'),
        body: tr(
          'What is in Intercept now is replaced by the backup. If you are not sure, save a backup of now first.',
        ),
        yes: tr('Replace it'),
      );
      if (!yes || !mounted) return;
    }
    setState(() => _busy = tr('Bringing everything back…'));
    String said;
    var ok = false;
    try {
      await Backup.restore(File(path));
      await store.reload();
      said = tr('Everything is back.');
      ok = true;
    } on BackupException catch (e) {
      said = switch (e.problem) {
        BackupProblem.notABackup => tr(
          'That file is not an Intercept backup. Nothing was changed.',
        ),
        BackupProblem.damaged => tr(
          'That backup is damaged. Nothing was changed.',
        ),
        BackupProblem.newer => tr(
          'That backup comes from a newer version of Intercept. Update the app first. Nothing was changed.',
        ),
      };
    } catch (_) {
      await store.reload();
      said = tr('That did not work. Your data is as it was before.');
    }
    if (!mounted) return;
    setState(() => _busy = null);
    showToast(context, said);
    if (ok) feelDone();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final busy = _busy;
    return PopScope(
      canPop: busy == null,
      child: SubPage(
        title: tr('Backup and restore'),
        children: [
          Text(
            tr(
              'A backup is one file with your entries, photos and recordings. Keep it somewhere safe, for example before you change phones.',
            ),
            style: Type.body.copyWith(color: context.c.muted),
          ),
          const SizedBox(height: 20),
          if (busy != null)
            Panel(
              child: Row(
                spacing: 16,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: context.c.light,
                    ),
                  ),
                  Expanded(child: Text(busy, style: Type.strong)),
                ],
              ),
            )
          else ...[
            if (store.onboarded) ...[
              LampButton(
                tr('Save a backup'),
                icon: Ic.share,
                onTap: () => unawaited(_save()),
              ),
              const SizedBox(height: 10),
            ],
            SoftButton(
              tr('Restore a backup'),
              icon: Ic.undo,
              onTap: () => unawaited(_restore()),
            ),
          ],
          const SizedBox(height: 20),
          Note(
            tr(
              'The file is not encrypted: whoever has it can open your photos and recordings.',
            ),
            icon: Ic.warning,
          ),
          if (store.onboarded && busy == null) ...[
            const SizedBox(height: 28),
            TextAction(
              tr('Delete everything'),
              color: context.c.coral,
              onTap: () async {
                final yes = await confirm(
                  context,
                  title: tr('Delete everything?'),
                  body: tr(
                    'All entries, photos and recordings are removed from this phone and can’t be brought back, unless you saved a backup.',
                  ),
                  yes: tr('Delete everything'),
                );
                if (yes) await store.resetAll();
              },
            ),
          ],
        ],
      ),
    );
  }
}
