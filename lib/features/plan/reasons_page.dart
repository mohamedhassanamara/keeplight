import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/types.dart';
import '../../services/media.dart';
import '../../store/app_store.dart';
import '../journey/photos.dart' show takePhoto;
import '../sos/tools.dart' show ReasonCard;
import 'recorder.dart';

/// Reasons with a face: words, a photo or a recording.
class ReasonsPage extends StatelessWidget {
  const ReasonsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return SubPage(
      title: tr('My reasons'),
      children: [
        Text(
          tr(
            'Small and real works best. Not “my health”, but “the fourth floor without stopping”.',
          ),
          style: Type.body.copyWith(color: context.c.muted),
        ),
        const SizedBox(height: 20),
        for (final r in store.reasons)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Stack(
              children: [
                SizedBox(
                  height: r.kind == ReasonKind.photo ? 220 : 150,
                  width: double.infinity,
                  child: ReasonCard(r),
                ),
                PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: IconTap(
                    Ic.trash,
                    label: tr('Delete this reason'),
                    filled: true,
                    onTap: () async {
                      final yes = await confirm(
                        context,
                        title: tr('Delete this reason?'),
                        body: tr(
                          'It is removed from this phone and can’t be brought back.',
                        ),
                        yes: tr('Delete it'),
                      );
                      if (yes) await store.removeReason(r);
                    },
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        SoftButton(
          tr('Write one'),
          icon: Ic.edit,
          onTap: () => unawaited(_write(context)),
        ),
        const SizedBox(height: 10),
        SoftButton(
          tr('Take a photo'),
          icon: Ic.camera,
          onTap: () async {
            final path = await takePhoto(context, folder: 'reasons');
            if (path == null || !context.mounted) return;
            await _write(context, photo: path);
          },
        ),
        const SizedBox(height: 10),
        SoftButton(
          tr('Say one out loud'),
          icon: Ic.voice,
          onTap: () => unawaited(
            showPanel<void>(
              context,
              builder: (context) => Column(
                spacing: 20,
                children: [
                  Text(tr('Why are you doing this?'), style: Type.title),
                  Recorder(
                    folder: 'reasons',
                    onKeep: (p) async {
                      await store.addReason(
                        Reason(
                          kind: ReasonKind.audio,
                          path: p,
                          createdAt: store.now,
                        ),
                      );
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Note(tr('Everything here stays on this phone.'), icon: Ic.lock),
      ],
    );
  }

  Future<void> _write(BuildContext context, {String? photo}) async {
    final store = context.read<AppStore>();
    final words = await showPanel<String>(
      context,
      builder: (_) => _Words(photo: photo),
    );
    if (words == null || (photo == null && words.isEmpty)) {
      if (photo != null && words == null) Media.deleteDocumentFile(photo);
      return;
    }
    await store.addReason(
      Reason(
        kind: photo == null ? ReasonKind.text : ReasonKind.photo,
        body: words,
        path: photo,
        createdAt: store.now,
      ),
    );
    feelDone();
  }
}

class _Words extends StatefulWidget {
  const _Words({this.photo});
  final String? photo;
  @override
  State<_Words> createState() => _WordsState();
}

class _WordsState extends State<_Words> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      Text(
        widget.photo == null
            ? tr('Why are you doing this?')
            : tr('A few words with it?'),
        style: Type.title,
      ),
      if (widget.photo != null)
        ClipRRect(
          borderRadius: BorderRadius.circular(Corner.card),
          child: Image.file(
            Media.resolve(widget.photo!),
            height: 180,
            fit: BoxFit.cover,
            cacheWidth: 1000,
          ),
        ),
      Semantics(
        container: true,
        child: TextField(
          controller: _text,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          maxLength: 160,
          style: Type.body,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: tr('Lina asking me to come and play'),
            counterStyle: Type.label.copyWith(color: context.c.muted),
          ),
        ),
      ),
      LampButton(tr('Keep it'), onTap: () => context.pop(_text.text.trim())),
    ],
  );
}
