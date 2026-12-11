import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/shared_file.dart';
import '../theme/app_theme.dart';
import 'formatters.dart';

class PickedFileData {
  const PickedFileData({
    required this.name,
    required this.bytes,
    required this.mimeType,
    this.localPath,
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;
  final String? localPath;
}

class FileHelper {
  static Future<PickedFileData?> pickFile() async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    return PickedFileData(
      name: file.name,
      bytes: bytes,
      mimeType: AppFormatters.mimeTypeFromName(file.name),
      localPath: file.path,
    );
  }

  static IconData iconForFile(SharedFile file) {
    if (file.isImage) return Icons.image_outlined;
    if (file.isAudio) return Icons.mic_none_rounded;
    return switch (file.extension) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'xls' || 'xlsx' || 'csv' => Icons.table_chart_outlined,
      'doc' || 'docx' || 'md' || 'txt' => Icons.description_outlined,
      'zip' || 'rar' => Icons.folder_zip_outlined,
      'json' || 'dart' || 'sql' => Icons.code_rounded,
      _ => Icons.insert_drive_file_outlined,
    };
  }

  static Color colorForFile(SharedFile file, {bool isDark = false}) {
    final base = file.isImage
        ? const Color(0xFF7C3AED)
        : file.isAudio
            ? const Color(0xFF0D9488)
            : switch (file.extension) {
                'pdf' => const Color(0xFFDC2626),
                'xls' || 'xlsx' || 'csv' => const Color(0xFF059669),
                'doc' || 'docx' || 'md' || 'txt' => const Color(0xFF2563EB),
                'zip' || 'rar' => const Color(0xFFD97706),
                _ => const Color(0xFF4338CA),
              };
    return isDark ? Color.lerp(base, Colors.white, 0.25)! : base;
  }

  static Future<void> openFilePreview(
    BuildContext context, {
    required SharedFile file,
    required String uploaderName,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.colors;
        final accent = colorForFile(file, isDark: ctx.isDarkMode);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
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
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(iconForFile(file), color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            file.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${AppFormatters.fileSize(file.sizeBytes)} • Shared by $uploaderName • ${AppFormatters.relativeTime(file.createdAt)}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (file.isImage && file.url != null && file.url!.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: Image.network(
                        file.url!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => _metadataBox(ctx, file),
                      ),
                    ),
                  )
                else if (file.textPreview != null &&
                    file.textPreview!.trim().isNotEmpty)
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 260),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.canvas,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.border),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        file.textPreview!,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          height: 1.45,
                          color: c.ink,
                        ),
                      ),
                    ),
                  )
                else
                  _metadataBox(ctx, file),
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (file.url != null && file.url!.isNotEmpty)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            final uri = Uri.tryParse(file.url!);
                            if (uri != null) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Open / Download'),
                        ),
                      )
                    else
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Close Preview'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _metadataBox(BuildContext context, SharedFile file) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Type: ${file.mimeType}',
            style: TextStyle(fontSize: 13, color: c.ink),
          ),
          const SizedBox(height: 4),
          Text(
            'Size: ${AppFormatters.fileSize(file.sizeBytes)}',
            style: TextStyle(fontSize: 13, color: c.ink),
          ),
          if (file.localPath != null && file.localPath!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Stored locally: ${file.localPath}',
              style: TextStyle(fontSize: 12, color: c.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}
