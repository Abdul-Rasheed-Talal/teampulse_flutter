import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_notification.dart';
import '../../state/workspace_controller.dart';
import '../widgets/app_update_dialog.dart';
import 'chat_room_screen.dart';
import 'project_space_screen.dart';
import 'task_detail_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.controller});

  final WorkspaceController controller;

  void _openTarget(BuildContext context, AppNotification item) {
    if (!item.isRead) {
      controller.markNotificationRead(item.id);
    }

    final ref = item.referenceId;
    if (ref == null || ref.isEmpty) return;

    switch (item.type) {
      case NotificationType.message:
      case NotificationType.voice:
        if (controller.channels.any((c) => c.id == ref)) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ChatRoomScreen(
                controller: controller,
                channelId: ref,
              ),
            ),
          );
        }
      case NotificationType.taskAssigned:
      case NotificationType.taskStatus:
      case NotificationType.taskComment:
        if (controller.taskById(ref) != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TaskDetailScreen(
                controller: controller,
                taskId: ref,
              ),
            ),
          );
        }
      case NotificationType.fileShared:
        if (controller.taskById(ref) != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TaskDetailScreen(
                controller: controller,
                taskId: ref,
              ),
            ),
          );
        }
      case NotificationType.projectUpdate:
        if (controller.projectById(ref) != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ProjectSpaceScreen(
                controller: controller,
                projectId: ref,
              ),
            ),
          );
        }
      case NotificationType.announcement:
        Navigator.of(context).pop();
      case NotificationType.appUpdate:
        final rel = controller.latestRelease;
        if (rel != null) {
          showAppUpdateSheet(context, release: rel);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final items = controller.notifications;
        final hasUnread = controller.unreadNotificationCount > 0;
        final hasRead = items.any((n) => n.isRead);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (hasUnread)
                TextButton(
                  onPressed: controller.markAllNotificationsRead,
                  child: const Text('Mark all read'),
                ),
              if (hasRead)
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'clear_read') {
                      controller.clearReadNotifications();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'clear_read',
                      child: Text('Clear read notifications'),
                    ),
                  ],
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: controller.refreshWorkspace,
            child: items.isEmpty
                ? ListView(
                    physics: AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(32),
                    children: [
                      SizedBox(height: 80),
                      Icon(
                        Icons.notifications_none_rounded,
                        size: 48,
                        color: context.colors.inkMuted.withValues(alpha: 0.45),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'All caught up',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.colors.ink,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'New messages, voice notes, announcements, and task assignments will appear here.',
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
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final n = items[index];
                      return Card(
                        color: n.isRead
                            ? context.colors.surface
                            : context.colors.primarySoft.withValues(alpha: 0.55),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: n.type.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              n.type.icon,
                              color: n.type.color,
                              size: 20,
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  n.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: n.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w700,
                                    color: context.colors.ink,
                                  ),
                                ),
                              ),
                              SizedBox(width: 8),
                              Text(
                                AppFormatters.relativeTime(n.createdAt),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.colors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              n.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: context.colors.inkMuted,
                              ),
                            ),
                          ),
                          trailing: !n.isRead
                              ? Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: context.colors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                )
                              : null,
                          onTap: () => _openTarget(context, n),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
