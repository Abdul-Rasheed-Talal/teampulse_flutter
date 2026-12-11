import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_opener.dart';
import '../../core/utils/formatters.dart';
import '../../models/shared_file.dart';

class FileCard extends StatelessWidget {
  const FileCard({
    super.key,
    required this.file,
    required this.uploaderName,
    this.subtitleTag,
    this.onTap,
    this.onDelete,
    this.compact = false,
  });

  final SharedFile file;
  final String uploaderName;
  final String? subtitleTag;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = FileHelper.colorForFile(file, isDark: context.isDarkMode);

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap ??
            () => FileHelper.openFilePreview(
                  context,
                  file: file,
                  uploaderName: uploaderName,
                ),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: EdgeInsets.all(compact ? 10 : 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                width: compact ? 36 : 42,
                height: compact ? 36 : 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  FileHelper.iconForFile(file),
                  color: accent,
                  size: compact ? 19 : 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 13 : 14,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        AppFormatters.fileSize(file.sizeBytes),
                        uploaderName,
                        ?subtitleTag,
                        AppFormatters.relativeTime(file.createdAt),
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: c.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: c.inkMuted,
                  ),
                  tooltip: 'Delete file',
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: c.inkMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
