import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/task_item.dart';
import '../../state/workspace_controller.dart';
import 'manage_statuses_sheet.dart';

Future<void> showStatusPickerSheet(
  BuildContext context, {
  required WorkspaceController controller,
  required TaskItem task,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Update Task Status',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.colors.ink,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Choose any status or create a custom one.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      showManageStatusesSheet(context, controller);
                    },
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: const Text('Customize'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: controller.statuses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, index) {
                    final status = controller.statuses[index];
                    final selected = status.id == task.statusId;
                    return Material(
                      color: selected
                          ? status.color.withValues(alpha: 0.1)
                          : context.colors.surface,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          Navigator.of(ctx).pop();
                          await controller.updateTaskStatus(task.id, status.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Status changed to "${status.name}"',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? status.color
                                  : context.colors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(status.icon, color: status.color, size: 20),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  status.name,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: context.colors.ink,
                                  ),
                                ),
                              ),
                              if (status.isCompleted)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.colors.successSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Completed',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.colors.success,
                                    ),
                                  ),
                                ),
                              if (selected) ...[
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.check_rounded,
                                  color: status.color,
                                  size: 20,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
