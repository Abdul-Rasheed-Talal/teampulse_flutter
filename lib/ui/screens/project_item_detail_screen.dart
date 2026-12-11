import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/workspace_controller.dart';
import '../widgets/create_task_sheet.dart';
import '../widgets/member_avatar.dart';

class ProjectItemDetailScreen extends StatefulWidget {
  const ProjectItemDetailScreen({
    super.key,
    required this.controller,
    required this.itemId,
  });

  final WorkspaceController controller;
  final String itemId;

  @override
  State<ProjectItemDetailScreen> createState() =>
      _ProjectItemDetailScreenState();
}

class _ProjectItemDetailScreenState extends State<ProjectItemDetailScreen> {
  final _replyCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.controller.addProjectItemComment(
        itemId: widget.itemId,
        content: text,
      );
      _replyCtrl.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final item = widget.controller.projectItemById(widget.itemId);
        if (item == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Discussion')),
            body: const Center(child: Text('This item was removed.')),
          );
        }

        final project = widget.controller.projectById(item.projectId);
        final folder = widget.controller.folderById(item.folderId);
        final author = widget.controller.memberById(item.createdById);
        final replies = widget.controller.commentsForProjectItem(item.id);
        final meId = widget.controller.currentUser?.id;
        final upvoted = meId != null && item.upvoterIds.contains(meId);
        final canDelete =
            widget.controller.isLeader || item.createdById == meId;

        return Scaffold(
          appBar: AppBar(
            title: Text(folder?.name ?? 'Idea & Discussion'),
            actions: [
              if (canDelete)
                IconButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('Delete Item?'),
                        content: Text('Delete "${item.title}"?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: FilledButton.styleFrom(
                              backgroundColor: context.colors.danger,
                            ),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && context.mounted) {
                      await widget.controller.deleteProjectItem(item.id);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  icon: Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete item',
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (folder?.color ?? context.colors.primary)
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    item.categoryTag,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: folder?.color ?? context.colors.primary,
                                    ),
                                  ),
                                ),
                                if (project != null) ...[
                                  SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      project.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.colors.inkMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            SizedBox(height: 12),
                            Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: context.colors.ink,
                              ),
                            ),
                            if (item.content.isNotEmpty) ...[
                              SizedBox(height: 8),
                              Text(
                                item.content,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.5,
                                  color: context.colors.ink,
                                ),
                              ),
                            ],
                            SizedBox(height: 14),
                            Row(
                              children: [
                                if (author != null) ...[
                                  MemberAvatar(
                                    member: author,
                                    radius: 12,
                                    showPresence: false,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    author.fullName,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.colors.ink,
                                    ),
                                  ),
                                ],
                                Spacer(),
                                Text(
                                  AppFormatters.relativeTime(item.createdAt),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.colors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 14),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => widget.controller
                                      .toggleProjectItemUpvote(item.id),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: upvoted
                                        ? context.colors.primary
                                        : context.colors.ink,
                                    side: BorderSide(
                                      color: upvoted
                                          ? context.colors.primary
                                          : context.colors.border,
                                    ),
                                    backgroundColor: upvoted
                                        ? context.colors.primarySoft
                                        : null,
                                  ),
                                  icon: Icon(
                                    upvoted
                                        ? Icons.thumb_up_rounded
                                        : Icons.thumb_up_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Upvote (${item.upvoterIds.length})',
                                  ),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => showCreateTaskSheet(
                                      context,
                                      controller: widget.controller,
                                      preselectedProjectId: item.projectId,
                                      initialTitle: item.title,
                                      initialDescription: item.content,
                                    ),
                                    icon: Icon(
                                      Icons.add_task_rounded,
                                      size: 17,
                                    ),
                                    label: Text('Turn into Task'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 18),
                    Text(
                      'Discussion (${replies.length})',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: context.colors.ink,
                      ),
                    ),
                    SizedBox(height: 8),
                    if (replies.isEmpty)
                      Text(
                        'No replies yet. Start discussing this idea with your team below.',
                        style: TextStyle(
                          fontSize: 13,
                          color: context.colors.inkMuted,
                        ),
                      )
                    else
                      ...replies.map((reply) {
                        final replyAuthor =
                            widget.controller.memberById(reply.authorId);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: context.colors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.colors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (replyAuthor != null) ...[
                                      MemberAvatar(
                                        member: replyAuthor,
                                        radius: 11,
                                        showPresence: false,
                                      ),
                                      SizedBox(width: 8),
                                    ],
                                    Text(
                                      replyAuthor?.fullName ?? 'Teammate',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Spacer(),
                                    Text(
                                      AppFormatters.relativeTime(
                                        reply.createdAt,
                                      ),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: context.colors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 6),
                                Text(
                                  reply.content,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.4,
                                    color: context.colors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    border: Border(top: BorderSide(color: context.colors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _replyCtrl,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: 'Add to the discussion...',
                            isDense: true,
                          ),
                          onSubmitted: (_) => _sendReply(),
                        ),
                      ),
                      SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : _sendReply,
                        style: IconButton.styleFrom(
                          backgroundColor: context.colors.primaryButton,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.send_rounded, size: 19),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
