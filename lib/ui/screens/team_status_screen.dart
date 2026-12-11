import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/team_member.dart';
import '../../state/workspace_controller.dart';
import '../widgets/create_announcement_sheet.dart';
import '../widgets/create_task_sheet.dart';
import '../widgets/member_avatar.dart';
import '../widgets/member_detail_sheet.dart';
import '../widgets/status_badge.dart';
import '../widgets/update_my_status_sheet.dart';
import 'chat_room_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';

class TeamStatusScreen extends StatelessWidget {
  const TeamStatusScreen({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final me = controller.currentUser;
    final members = controller.members;
    final activeMembersCount =
        members.where((m) => m.presence != PresenceStatus.offline).length;
    final completedCount = controller.tasks.where((t) {
      final st = controller.statusById(t.statusId);
      return st?.isCompleted ?? false;
    }).length;
    final openCount = controller.tasks.length - completedCount;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('TeamPulse'),
            Text(
              me != null ? '${me.fullName} • ${me.role.label}' : 'Team Workspace',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: context.colors.inkMuted,
              ),
            ),
          ],
        ),
        actions: [
          if (controller.isLeader)
            IconButton(
              onPressed: () =>
                  showCreateAnnouncementSheet(context, controller),
              icon: const Icon(Icons.campaign_outlined),
              tooltip: 'Post Team Announcement',
            ),
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NotificationsScreen(controller: controller),
                ),
              );
            },
            icon: Badge(
              isLabelVisible: controller.unreadNotificationCount > 0,
              label: Text(
                controller.unreadNotificationCount > 9
                    ? '9+'
                    : '${controller.unreadNotificationCount}',
              ),
              child: const Icon(Icons.notifications_outlined),
            ),
            tooltip: 'Notifications',
          ),
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(controller: controller),
                ),
              );
            },
            icon: Icon(Icons.settings_outlined),
            tooltip: 'Workspace Settings',
          ),
          SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.refreshWorkspace,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          // Summary Metrics Row
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Active Now',
                  value: '$activeMembersCount/${members.length}',
                  icon: Icons.people_outline_rounded,
                  color: context.colors.primary,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: 'In Progress',
                  value: '$openCount',
                  icon: Icons.pending_actions_rounded,
                  color: context.colors.warning,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: 'Completed',
                  value: '$completedCount',
                  icon: Icons.task_alt_rounded,
                  color: context.colors.success,
                ),
              ),
            ],
          ),
          SizedBox(height: 16),

          // My Current Status Card
          if (me != null) ...[
            _MyStatusBanner(
              me: me,
              onUpdate: () => showUpdateMyStatusSheet(context, controller),
            ),
            SizedBox(height: 18),
          ],

          // Team Announcements Section
          if (controller.announcements.isNotEmpty || controller.isLeader) ...[
            Row(
              children: [
                Icon(
                  Icons.campaign_rounded,
                  size: 18,
                  color: context.colors.warning,
                ),
                SizedBox(width: 6),
                Text(
                  'Announcements',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: context.colors.ink,
                  ),
                ),
                Spacer(),
                if (controller.isLeader)
                  TextButton.icon(
                    onPressed: () =>
                        showCreateAnnouncementSheet(context, controller),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      'Announce',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 8),
            if (controller.announcements.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.border),
                ),
                child: Text(
                  'No team announcements yet. Tap "Announce" to notify everyone.',
                  style: TextStyle(fontSize: 12.5, color: context.colors.inkMuted),
                ),
              )
            else
              ...controller.announcements.take(3).map((ann) {
                final author = controller.memberById(ann.createdById);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: context.colors.warningSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: context.colors.warning.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ann.title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: context.colors.ink,
                                ),
                              ),
                            ),
                            if (controller.isLeader)
                              InkWell(
                                onTap: () =>
                                    controller.deleteAnnouncement(ann.id),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 17,
                                  color: context.colors.inkMuted,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: 4),
                        Text(
                          ann.body,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: context.colors.ink,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          '${author?.fullName ?? 'Team Leader'} • ${AppFormatters.relativeTime(ann.createdAt)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: context.colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            SizedBox(height: 14),
          ],

          // Team Status Section Header
          Row(
            children: [
              Text(
                'What Everyone Is Doing',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: context.colors.ink,
                ),
              ),
              Spacer(),
              Text(
                '${members.length} members',
                style: TextStyle(
                  fontSize: 12.5,
                  color: context.colors.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          ...members.map((member) {
            final isMe = member.id == me?.id;
            final activeTasks = controller.activeTasksForMember(member.id);
            final currentTask = member.currentTaskId != null
                ? controller.taskById(member.currentTaskId!)
                : (activeTasks.isNotEmpty ? activeTasks.first : null);
            final currentTaskStatus = currentTask != null
                ? controller.statusById(currentTask.statusId)
                : null;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => showMemberDetailSheet(
                    context,
                    controller: controller,
                    member: member,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MemberAvatar(member: member, radius: 22),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          isMe
                                              ? '${member.fullName} (You)'
                                              : member.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: context.colors.ink,
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: 6),
                                      RoleBadge(role: member.role),
                                    ],
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    member.title,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.colors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!isMe)
                              IconButton(
                                onPressed: () async {
                                  final ch = await controller
                                      .openOrCreateDirectChannel(member.id);
                                  if (ch != null && context.mounted) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ChatRoomScreen(
                                          controller: controller,
                                          channelId: ch.id,
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 20,
                                  color: context.colors.primary,
                                ),
                                tooltip: 'Message ${member.fullName}',
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.colors.canvas,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  PresenceBadge(presence: member.presence),
                                  Spacer(),
                                  Text(
                                    AppFormatters.relativeTime(
                                      member.updatedAt,
                                    ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.colors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 7),
                              Text(
                                member.currentActivity.isNotEmpty
                                    ? member.currentActivity
                                    : 'No status message yet',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.35,
                                  color: context.colors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (currentTask != null) ...[
                          SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(
                                Icons.subdirectory_arrow_right_rounded,
                                size: 15,
                                color: context.colors.inkMuted,
                              ),
                              SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  currentTask.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: context.colors.ink,
                                  ),
                                ),
                              ),
                              if (currentTaskStatus != null) ...[
                                SizedBox(width: 8),
                                TaskStatusBadge(
                                  status: currentTaskStatus,
                                  compact: true,
                                ),
                              ],
                            ],
                          ),
                        ],
                        SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              '${activeTasks.length} active task${activeTasks.length == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.colors.inkMuted,
                              ),
                            ),
                            const Spacer(),
                            if (controller.isLeader)
                              TextButton.icon(
                                onPressed: () => showCreateTaskSheet(
                                  context,
                                  controller: controller,
                                  preselectedAssigneeId: member.id,
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(
                                  Icons.add_task_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Assign Task',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: context.colors.ink,
              letterSpacing: -0.4,
            ),
          ),
          SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: context.colors.inkMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _MyStatusBanner extends StatelessWidget {
  const _MyStatusBanner({
    required this.me,
    required this.onUpdate,
  });

  final TeamMember me;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          MemberAvatar(member: me, radius: 20),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Your Status',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.colors.primary,
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      '• ${me.presence.label}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: me.presence.color,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 3),
                Text(
                  me.currentActivity.isNotEmpty
                      ? me.currentActivity
                      : 'Tap update to share what you are working on',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: context.colors.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onUpdate,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              minimumSize: Size.zero,
            ),
            child: const Text('Update', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
