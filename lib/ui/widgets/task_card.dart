import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/task_item.dart';
import '../../models/task_status.dart';
import '../../models/team_member.dart';
import 'member_avatar.dart';
import 'status_badge.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.status,
    required this.assignee,
    required this.canChangeStatus,
    required this.onTap,
    required this.onChangeStatusTap,
    this.onQuickComplete,
    this.commentCount = 0,
    this.fileCount = 0,
  });

  final TaskItem task;
  final TaskStatus status;
  final TeamMember? assignee;
  final bool canChangeStatus;
  final VoidCallback onTap;
  final VoidCallback onChangeStatusTap;
  final VoidCallback? onQuickComplete;
  final int commentCount;
  final int fileCount;

  @override
  Widget build(BuildContext context) {
    final isOverdue = task.dueDate != null &&
        !status.isCompleted &&
        task.dueDate!.isBefore(
          DateTime(
            DateTime.now().year,
            DateTime.now().month,
            DateTime.now().day,
          ),
        );

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: TaskStatusBadge(
                      status: status,
                      onTap: canChangeStatus ? onChangeStatusTap : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  PriorityBadge(priority: task.priority),
                  const Spacer(),
                  if (task.dueDate != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 12.5,
                          color: isOverdue
                              ? AppColors.danger
                              : AppColors.inkMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppFormatters.shortDate(task.dueDate!),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isOverdue
                                ? AppColors.danger
                                : AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                task.title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                  decoration:
                      status.isCompleted ? TextDecoration.lineThrough : null,
                  decorationColor: AppColors.inkMuted,
                ),
              ),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  task.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (assignee != null) ...[
                    MemberAvatar(
                      member: assignee!,
                      radius: 13,
                      showPresence: true,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        assignee!.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  if (fileCount > 0) ...[
                    const Icon(
                      Icons.attach_file_rounded,
                      size: 14,
                      color: AppColors.inkMuted,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '$fileCount',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (commentCount > 0) ...[
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 14,
                      color: AppColors.inkMuted,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '$commentCount',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (canChangeStatus &&
                      !status.isCompleted &&
                      onQuickComplete != null)
                    TextButton.icon(
                      onPressed: onQuickComplete,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.success,
                        backgroundColor: AppColors.successSoft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 15),
                      label: const Text(
                        'Mark Done',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
