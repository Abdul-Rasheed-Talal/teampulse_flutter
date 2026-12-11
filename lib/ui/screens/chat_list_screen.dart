import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/chat_channel.dart';
import '../../state/workspace_controller.dart';
import '../widgets/member_avatar.dart';
import 'chat_room_screen.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key, required this.controller});

  final WorkspaceController controller;

  Future<void> _showNewChannelDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Team Channel'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Channel name',
                hintText: 'e.g., Design, Releases, QA',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Topic (optional)',
                hintText: 'What is this channel for?',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (created == true && nameCtrl.text.trim().isNotEmpty) {
      final ch = await controller.createTeamChannel(
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
      );
      if (ch != null && context.mounted) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ChatRoomScreen(controller: controller, channelId: ch.id),
          ),
        );
      }
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meId = controller.currentUser?.id;
    final teamChannels =
        controller.channels.where((c) => !c.isDirect).toList();
    final directChannels = controller.channels
        .where((c) => c.isDirect && (meId == null || c.memberIds.contains(meId)))
        .toList();
    final otherMembers =
        controller.members.where((m) => m.id != meId).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Team Chat'),
        actions: [
          IconButton(
            onPressed: () => _showNewChannelDialog(context),
            icon: Icon(Icons.add_comment_outlined),
            tooltip: 'New Team Channel',
          ),
          SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.refreshWorkspace,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Quick Start Direct Message row
          if (otherMembers.isNotEmpty) ...[
            Text(
              'Start Direct Message',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: context.colors.inkMuted,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: otherMembers.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final member = otherMembers[index];
                  return GestureDetector(
                    onTap: () async {
                      final ch =
                          await controller.openOrCreateDirectChannel(member.id);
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
                    child: SizedBox(
                      width: 68,
                      child: Column(
                        children: [
                          MemberAvatar(member: member, radius: 24),
                          SizedBox(height: 6),
                          Text(
                            member.fullName.split(' ').first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.colors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: 14),
          ],

          // Team Channels
          Text(
            'Team Channels',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: context.colors.inkMuted,
            ),
          ),
          SizedBox(height: 8),
          ...teamChannels.map(
            (channel) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ChannelTile(
                controller: controller,
                channel: channel,
              ),
            ),
          ),

          SizedBox(height: 16),
          Text(
            'Direct Messages',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: context.colors.inkMuted,
            ),
          ),
          SizedBox(height: 8),
          if (directChannels.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Tap any teammate above to start a direct chat or share files.',
                style: TextStyle(fontSize: 13, color: context.colors.inkMuted),
              ),
            )
          else
            ...directChannels.map(
              (channel) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ChannelTile(
                  controller: controller,
                  channel: channel,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    required this.controller,
    required this.channel,
  });

  final WorkspaceController controller;
  final ChatChannel channel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lastMsg = controller.lastMessageForChannel(channel.id);
    final unreadCount = controller.unreadMessagesForChannel(channel.id);
    final meId = controller.currentUser?.id;
    final isLastFromMe = lastMsg != null && lastMsg.senderId == meId;
    final partner = controller.directChannelPartner(channel);
    final lastSender =
        lastMsg != null ? controller.memberById(lastMsg.senderId) : null;
    final lastFile = lastMsg?.attachmentFileId != null
        ? controller.fileById(lastMsg!.attachmentFileId!)
        : null;

    String preview;
    if (lastMsg == null) {
      preview = channel.description.isNotEmpty
          ? channel.description
          : 'No messages yet';
    } else if (lastMsg.isVoice) {
      final dur = AppFormatters.duration(lastMsg.voiceDurationSeconds ?? 0);
      preview = channel.isDirect || isLastFromMe
          ? 'Voice note ($dur)'
          : '${lastSender?.fullName.split(' ').first ?? 'Member'}: Voice note ($dur)';
    } else if (lastMsg.content.isNotEmpty) {
      preview = channel.isDirect || isLastFromMe
          ? lastMsg.content
          : '${lastSender?.fullName.split(' ').first ?? 'Member'}: ${lastMsg.content}';
    } else if (lastFile != null) {
      preview = 'Shared file: ${lastFile.name}';
    } else {
      preview = 'Sent an attachment';
    }

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: partner != null
            ? MemberAvatar(member: partner, radius: 22)
            : Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.tag_rounded,
                  color: c.primary,
                ),
              ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                controller.channelDisplayName(channel),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                ),
              ),
            ),
            if (lastMsg != null)
              Text(
                AppFormatters.relativeTime(lastMsg.createdAt),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: unreadCount > 0 ? FontWeight.w700 : FontWeight.w500,
                  color: unreadCount > 0 ? c.primary : c.inkMuted,
                ),
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(
            children: [
              if (isLastFromMe) ...[
                MessageTickIcon(message: lastMsg, size: 14),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        unreadCount > 0 ? FontWeight.w600 : FontWeight.w400,
                    color: unreadCount > 0 ? c.ink : c.inkMuted,
                  ),
                ),
              ),
              if (unreadCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.primaryButton,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ChatRoomScreen(
                controller: controller,
                channelId: channel.id,
              ),
            ),
          );
        },
      ),
    );
  }
}
