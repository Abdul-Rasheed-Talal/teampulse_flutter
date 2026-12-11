import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/team_member.dart';
import '../../state/workspace_controller.dart';
import '../widgets/add_member_sheet.dart';
import '../widgets/create_task_sheet.dart';
import '../widgets/member_avatar.dart';
import '../widgets/member_detail_sheet.dart';
import '../widgets/status_badge.dart';
import '../widgets/update_my_status_sheet.dart';
import 'chat_room_screen.dart';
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
            const Text('Team Pulse'),
            Text(
              controller.isLiveCloud
                  ? 'Supabase Live Sync'
                  : 'Local Workspace • ${me?.fullName ?? ""}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppColors.inkMuted,
              ),
            ),
          ],
        ),
        actions: [
          if (controller.isLeader)
            IconButton(
              onPressed: () => showAddMemberSheet(context, controller),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              tooltip: 'Add / Invite Member',
            ),
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(controller: controller),
                ),
              );
            },
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Workspace Settings',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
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
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: 'In Progress',
                  value: '$openCount',
                  icon: Icons.pending_actions_rounded,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: 'Completed',
                  value: '$completedCount',
                  icon: Icons.task_alt_rounded,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // My Current Status Card
          if (me != null) ...[
            _MyStatusBanner(
              me: me,
              onUpdate: () => showUpdateMyStatusSheet(context, controller),
            ),
            const SizedBox(height: 20),
          ],

          // Team Status Section Header
          Row(
            children: [
              const Text(
                'What Everyone Is Doing',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const Spacer(),
              Text(
                '${members.length} members',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.inkMuted,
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
                            const SizedBox(width: 12),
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
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      RoleBadge(role: member.role),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    member.title,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.inkMuted,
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
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 20,
                                  color: AppColors.primary,
                                ),
                                tooltip: 'Message ${member.fullName}',
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  PresenceBadge(presence: member.presence),
                                  const Spacer(),
                                  Text(
                                    AppFormatters.relativeTime(
                                      member.updatedAt,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text(
                                member.currentActivity.isNotEmpty
                                    ? member.currentActivity
                                    : 'No status message yet',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  height: 1.35,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (currentTask != null) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(
                                Icons.subdirectory_arrow_right_rounded,
                                size: 15,
                                color: AppColors.inkMuted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  currentTask.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                              if (currentTaskStatus != null) ...[
                                const SizedBox(width: 8),
                                TaskStatusBadge(
                                  status: currentTaskStatus,
                                  compact: true,
                                ),
                              ],
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              '${activeTasks.length} active task${activeTasks.length == 1 ? '' : 's'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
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
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.inkMuted,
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
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          MemberAvatar(member: me, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Your Status',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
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
                const SizedBox(height: 3),
                Text(
                  me.currentActivity.isNotEmpty
                      ? me.currentActivity
                      : 'Tap update to share what you are working on',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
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
