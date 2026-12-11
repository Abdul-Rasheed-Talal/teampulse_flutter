import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/team_member.dart';
import '../../state/workspace_controller.dart';
import '../screens/chat_room_screen.dart';
import '../screens/task_detail_screen.dart';
import 'create_task_sheet.dart';
import 'member_avatar.dart';
import 'status_badge.dart';

Future<void> showMemberDetailSheet(
  BuildContext context, {
  required WorkspaceController controller,
  required TeamMember member,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final freshMember = controller.memberById(member.id) ?? member;
          final tasks = controller.tasksForMember(freshMember.id);
          final me = controller.currentUser;
          final isMe = me?.id == freshMember.id;
          final isLeader = controller.isLeader;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.82,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        MemberAvatar(member: freshMember, radius: 26),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      freshMember.fullName,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  RoleBadge(role: freshMember.role),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${freshMember.title} • ${freshMember.email}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.inkMuted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              PresenceBadge(presence: freshMember.presence),
                              const Spacer(),
                              Text(
                                'Updated ${AppFormatters.relativeTime(freshMember.updatedAt)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            freshMember.currentActivity.isNotEmpty
                                ? freshMember.currentActivity
                                : 'No current activity note set.',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (!isMe)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final channel = await controller
                                    .openOrCreateDirectChannel(freshMember.id);
                                if (channel != null && context.mounted) {
                                  Navigator.of(ctx).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ChatRoomScreen(
                                        controller: controller,
                                        channelId: channel.id,
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 17,
                              ),
                              label: const Text('Message'),
                            ),
                          ),
                        if (!isMe && isLeader) const SizedBox(width: 10),
                        if (isLeader)
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                showCreateTaskSheet(
                                  context,
                                  controller: controller,
                                  preselectedAssigneeId: freshMember.id,
                                );
                              },
                              icon: const Icon(Icons.add_task_rounded, size: 17),
                              label: const Text('Assign Task'),
                            ),
                          ),
                      ],
                    ),
                    if (isLeader && !isMe) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: () async {
                            final nextRole = freshMember.isLeader
                                ? MemberRole.member
                                : MemberRole.leader;
                            await controller.updateMemberRole(
                              freshMember.id,
                              nextRole,
                            );
                          },
                          child: Text(
                            freshMember.isLeader
                                ? 'Change Role to Team Member'
                                : 'Promote to Team Leader',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'Assigned Tasks (${tasks.length})',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (tasks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No tasks assigned yet.',
                          style: TextStyle(color: AppColors.inkMuted),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: tasks.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final t = tasks[idx];
                            final status = controller.statusById(t.statusId);
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: AppColors.border),
                              ),
                              title: Text(
                                t.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: status != null
                                  ? Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: TaskStatusBadge(
                                          status: status,
                                          compact: true,
                                        ),
                                      ),
                                    )
                                  : null,
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                              ),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => TaskDetailScreen(
                                      controller: controller,
                                      taskId: t.id,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
