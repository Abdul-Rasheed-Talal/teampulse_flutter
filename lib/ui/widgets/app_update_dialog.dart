import 'package:flutter/material.dart';

import '../../core/services/app_updater.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/file_opener.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_release.dart';
import '../../state/workspace_controller.dart';

Future<void> showAppUpdateSheet(
  BuildContext context, {
  required AppRelease release,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: !release.isMandatory,
    enableDrag: !release.isMandatory,
    showDragHandle: !release.isMandatory,
    builder: (ctx) => _AppUpdateSheetContent(release: release),
  );
}

class _AppUpdateSheetContent extends StatefulWidget {
  const _AppUpdateSheetContent({required this.release});

  final AppRelease release;

  @override
  State<_AppUpdateSheetContent> createState() => _AppUpdateSheetContentState();
}

class _AppUpdateSheetContentState extends State<_AppUpdateSheetContent> {
  bool _downloading = false;
  double _progress = 0;
  String? _error;

  Future<void> _startDownload() async {
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
    });

    try {
      await AppUpdater.downloadAndInstall(
        widget.release,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _downloading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pct = (_progress * 100).round();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.successSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.system_update_rounded,
                    color: c.success,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TeamPulse v${widget.release.versionName}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                      Text(
                        'Build ${widget.release.buildNumber} • Updates in-place without losing data',
                        style: TextStyle(fontSize: 12, color: c.inkMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (widget.release.releaseNotes.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "What's New",
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.release.releaseNotes,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: c.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            if (_downloading) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    pct >= 100
                        ? 'Launching installer...'
                        : 'Downloading update...',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 7,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(fontSize: 12.5, color: c.danger),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                if (!widget.release.isMandatory && !_downloading) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Later'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _downloading ? null : _startDownload,
                    icon: const Icon(Icons.download_rounded, size: 19),
                    label: Text(
                      _downloading ? 'Downloading...' : 'Download & Update',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPublishUpdateSheet(
  BuildContext context,
  WorkspaceController controller,
) async {
  final formKey = GlobalKey<FormState>();
  final nextBuild = (controller.latestRelease?.buildNumber ??
          AppVersionInfo.currentBuildNumber) +
      1;
  final versionCtrl = TextEditingController(
    text: '1.$nextBuild.0',
  );
  final buildCtrl = TextEditingController(text: '$nextBuild');
  final notesCtrl = TextEditingController();
  PickedFileData? pickedApk;
  bool mandatory = false;
  bool uploading = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final c = ctx.colors;
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Publish App Update',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Upload a new release APK to Supabase. Every teammate gets an instant update notification and can update in-app.',
                      style: TextStyle(fontSize: 12.5, color: c.inkMuted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: versionCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Version Name',
                              hintText: '1.2.0',
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Required'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: buildCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Build Number',
                              hintText: '3',
                            ),
                            validator: (v) {
                              final parsed = int.tryParse(v ?? '');
                              if (parsed == null ||
                                  parsed <= AppVersionInfo.currentBuildNumber) {
                                return '> ${AppVersionInfo.currentBuildNumber}';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesCtrl,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Release Notes',
                        hintText: 'What changed in this update?',
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: uploading
                          ? null
                          : () async {
                              final picked = await FileHelper.pickFile();
                              if (picked != null) {
                                setSheetState(() => pickedApk = picked);
                              }
                            },
                      icon: const Icon(Icons.android_rounded, size: 19),
                      label: Text(
                        pickedApk == null
                            ? 'Select Release APK File'
                            : '${pickedApk!.name} (${AppFormatters.fileSize(pickedApk!.bytes.length)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Mandatory update',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Requires teammates to install before dismissing',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: mandatory,
                      onChanged: (v) => setSheetState(() => mandatory = v),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: uploading || pickedApk == null
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setSheetState(() => uploading = true);
                                try {
                                  await controller.publishAppRelease(
                                    versionName: versionCtrl.text.trim(),
                                    buildNumber: int.parse(buildCtrl.text),
                                    releaseNotes: notesCtrl.text.trim(),
                                    apkBytes: pickedApk!.bytes,
                                    fileName: pickedApk!.name,
                                    isMandatory: mandatory,
                                  );
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Update published & team notified!',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Publish failed: $e',
                                        ),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setSheetState(() => uploading = false);
                                  }
                                }
                              },
                        child: uploading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Publish Update to Team'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  versionCtrl.dispose();
  buildCtrl.dispose();
  notesCtrl.dispose();
}
