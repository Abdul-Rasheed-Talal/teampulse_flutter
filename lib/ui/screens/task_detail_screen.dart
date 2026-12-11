import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_opener.dart';
import '../../core/utils/formatters.dart';
import '../../state/workspace_controller.dart';
import '../widgets/create_task_sheet.dart';
import '../widgets/file_card.dart';
import '../widgets/member_avatar.dart';
import '../widgets/status_badge.dart';
import '../widgets/status_picker_sheet.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({
    super.key,
    required this.controller,
    required this.taskId,
  });

  final WorkspaceController controller;
  final String taskId;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _commentCtrl = TextEditingController();
  bool _sendingComment = false;
  bool _uploadingFile = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sendingComment = true);
    try {
      await widget.controller.addTaskComment(
        taskId: widget.taskId,
        content: text,
      );
      _commentCtrl.clear();
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  Future<void> _attachFile() async {
    final picked = await FileHelper.pickFile();
    if (picked == null) return;
    setState(() => _uploadingFile = true);
    try {
      await widget.controller.uploadFile(
        name: picked.name,
        bytes: picked.bytes,
        mimeType: picked.mimeType,
        localPath: picked.localPath,
        taskId: widget.taskId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Attached "${picked.name}"')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not upload file: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingFile = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final task = widget.controller.taskById(widget.taskId);
        if (task == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Task')),
            body: const Center(child: Text('This task was removed.')),
          );
        }

        final status = widget.controller.statusById(task.statusId) ??
            widget.controller.statuses.first;
        final assignee = widget.controller.memberById(task.assigneeId);
        final creator = widget.controller.memberById(task.createdById);
        final comments = widget.controller.commentsForTask(task.id);
        final files = widget.controller.filesForTask(task.id);
        final canChange = widget.controller.canModifyTaskStatus(task);
        final doneStatus = widget.controller.completedStatus;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Task Details'),
            actions: [
              if (widget.controller.isLeader) ...[
                IconButton(
                  onPressed: () => showCreateTaskSheet(
                    context,
                    controller: widget.controller,
                    existingTask: task,
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit task',
                ),
                IconButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete Task?'),
                        content: Text('Delete "${task.title}" permanently?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.danger,
                            ),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && context.mounted) {
                      await widget.controller.deleteTask(task.id);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete task',
                ),
              ],
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Status Action Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                TaskStatusBadge(
                                  status: status,
                                  onTap: canChange
                                      ? () => showStatusPickerSheet(
                                            context,
                                            controller: widget.controller,
                                            task: task,
                                          )
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                PriorityBadge(priority: task.priority),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              task.title,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            if (task.description.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                task.description,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.5,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                            if (canChange) ...[
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => showStatusPickerSheet(
                                        context,
                                        controller: widget.controller,
                                        task: task,
                                      ),
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Change Status'),
                                    ),
                                  ),
                                  if (!status.isCompleted &&
                                      doneStatus != null) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: () async {
                                          await widget.controller
                                              .updateTaskStatus(
                                            task.id,
                                            doneStatus.id,
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Status updated to ${doneStatus.name}',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.success,
                                        ),
                                        icon: const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Mark Done'),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // People & Dates Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            _InfoRow(
                              label: 'Assigned to',
                              child: assignee != null
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        MemberAvatar(
                                          member: assignee,
                                          radius: 12,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          assignee.fullName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    )
                                  : const Text('Unassigned'),
                            ),
                            const Divider(height: 20),
                            _InfoRow(
                              label: 'Assigned by',
                              child: Text(
                                creator?.fullName ?? 'Team Leader',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            if (task.dueDate != null) ...[
                              const Divider(height: 20),
                              _InfoRow(
                                label: 'Due date',
                                child: Text(
                                  AppFormatters.shortDate(task.dueDate!),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                            const Divider(height: 20),
                            _InfoRow(
                              label: 'Last updated',
                              child: Text(
                                AppFormatters.relativeTime(task.updatedAt),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Attached Files Section
                    Row(
                      children: [
                        Text(
                          'Files (${files.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _uploadingFile ? null : _attachFile,
                          icon: _uploadingFile
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.attach_file_rounded, size: 17),
                          label: const Text('Attach File'),
                        ),
                      ],
                    ),
                    if (files.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'No files attached to this task yet.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      )
                    else
                      ...files.map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: FileCard(
                            file: f,
                            compact: true,
                            uploaderName:
                                widget.controller.memberById(f.uploadedById)
                                        ?.fullName ??
                                    'Member',
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),

                    // Comments Section
                    Text(
                      'Updates & Comments (${comments.length})',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (comments.isEmpty)
                      const Text(
                        'No updates yet. Post a quick progress note below.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.inkMuted,
                        ),
                      )
                    else
                      ...comments.map((c) {
                        final author = widget.controller.memberById(c.authorId);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (author != null) ...[
                                      MemberAvatar(
                                        member: author,
                                        radius: 11,
                                        showPresence: false,
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Text(
                                      author?.fullName ?? 'Member',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      AppFormatters.relativeTime(c.createdAt),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  c.content,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.4,
                                    color: AppColors.ink,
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

              // Add comment composer
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentCtrl,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Write a task update...',
                            isDense: true,
                          ),
                          onSubmitted: (_) => _sendComment(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sendingComment ? null : _sendComment,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.primary,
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.inkMuted,
          ),
        ),
        const Spacer(),
        child,
      ],
    );
  }
}
