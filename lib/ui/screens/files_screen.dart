import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_opener.dart';
import '../../models/shared_file.dart';
import '../../state/workspace_controller.dart';
import '../widgets/file_card.dart';

enum _FileCategory { all, documents, images, audio, other }

class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  String _search = '';
  _FileCategory _category = _FileCategory.all;
  bool _uploading = false;

  Future<void> _uploadNewFile() async {
    final picked = await FileHelper.pickFile();
    if (picked == null) return;

    setState(() => _uploading = true);
    try {
      await widget.controller.uploadFile(
        name: picked.name,
        bytes: picked.bytes,
        mimeType: picked.mimeType,
        localPath: picked.localPath,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Shared "${picked.name}" with the team')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  List<SharedFile> _filteredFiles() {
    return widget.controller.files.where((file) {
      if (_category == _FileCategory.documents && !file.isDocument) {
        return false;
      }
      if (_category == _FileCategory.images && !file.isImage) {
        return false;
      }
      if (_category == _FileCategory.audio && !file.isAudio) {
        return false;
      }
      if (_category == _FileCategory.other &&
          (file.isDocument || file.isImage || file.isAudio)) {
        return false;
      }
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        final uploader =
            widget.controller.memberById(file.uploadedById)?.fullName ?? '';
        if (!file.name.toLowerCase().contains(q) &&
            !uploader.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final files = _filteredFiles();
    final meId = widget.controller.currentUser?.id;

    return Scaffold(
      appBar: AppBar(
        title: Text('Shared Files'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _uploading ? null : _uploadNewFile,
        backgroundColor: context.colors.primaryButton,
        foregroundColor: Colors.white,
        icon: _uploading
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(Icons.upload_file_rounded),
        label: Text('Share File'),
      ),
      body: Column(
        children: [
          Container(
            color: context.colors.surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: 'Search files or team members...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
                SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _categoryChip(_FileCategory.all, 'All'),
                      _categoryChip(_FileCategory.documents, 'Documents'),
                      _categoryChip(_FileCategory.images, 'Images'),
                      _categoryChip(_FileCategory.audio, 'Voice / Audio'),
                      _categoryChip(_FileCategory.other, 'Other'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.controller.refreshWorkspace,
              child: files.isEmpty
                  ? ListView(
                      physics: AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      children: [
                        SizedBox(height: 64),
                        Icon(
                          Icons.folder_open_rounded,
                          size: 46,
                          color: context.colors.inkMuted.withValues(alpha: 0.5),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No shared files yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: context.colors.ink,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Tap "Share File" below or attach files inside Team Chat and Tasks.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.colors.inkMuted,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: files.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final file = files[index];
                        final uploader =
                            widget.controller.memberById(file.uploadedById);
                        final canDelete = widget.controller.isLeader ||
                            file.uploadedById == meId;

                        String? contextTag;
                        if (file.taskId != null) {
                          contextTag = 'Task';
                        } else if (file.channelId != null) {
                          contextTag = 'Chat';
                        }

                        return FileCard(
                          file: file,
                          uploaderName: uploader?.fullName ?? 'Member',
                          subtitleTag: contextTag,
                          onDelete: canDelete
                              ? () async {
                                  await widget.controller.deleteFile(file.id);
                                }
                              : null,
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip(_FileCategory value, String label) {
    final selected = _category == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        selected: selected,
        showCheckmark: false,
        label: Text(label),
        onSelected: (_) => setState(() => _category = value),
      ),
    );
  }
}
