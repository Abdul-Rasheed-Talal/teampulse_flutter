import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_opener.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/voice_recorder.dart';
import '../../models/chat_message.dart';
import '../../models/shared_file.dart';
import '../../repositories/workspace_repository.dart';
import '../../state/workspace_controller.dart';
import '../widgets/file_card.dart';
import '../widgets/member_avatar.dart';
import '../widgets/voice_message_bubble.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.controller,
    required this.channelId,
  });

  final WorkspaceController controller;
  final String channelId;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _voiceRecorder = VoiceNoteRecorder();

  PickedFileData? _pendingFile;
  bool _sending = false;
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  Timer? _typingStopTimer;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.setActiveChatChannel(widget.channelId);
    _lastMessageCount =
        widget.controller.messagesForChannel(widget.channelId).length;
    _msgCtrl.addListener(_onTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.markChannelMessagesRead(widget.channelId);
      _scrollToBottom(jump: true);
    });
  }

  @override
  void dispose() {
    widget.controller.setActiveChatChannel(null);
    _msgCtrl.removeListener(_onTextChanged);
    _typingStopTimer?.cancel();
    _recordTimer?.cancel();
    _voiceRecorder.dispose();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (!mounted) return;
    final hasText = _msgCtrl.text.trim().isNotEmpty;
    setState(() {});
    if (hasText) {
      widget.controller.sendTypingSignal(
        channelId: widget.channelId,
        isTyping: true,
      );
      _typingStopTimer?.cancel();
      _typingStopTimer = Timer(const Duration(seconds: 3), () {
        widget.controller.sendTypingSignal(
          channelId: widget.channelId,
          isTyping: false,
        );
      });
    } else {
      _typingStopTimer?.cancel();
      widget.controller.sendTypingSignal(
        channelId: widget.channelId,
        isTyping: false,
      );
    }
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final target = _scrollCtrl.position.maxScrollExtent + 120;
      if (jump) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      } else {
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickFile() async {
    final picked = await FileHelper.pickFile();
    if (picked != null) {
      setState(() => _pendingFile = picked);
    }
  }

  Future<void> _startVoiceRecording() async {
    try {
      final started = await _voiceRecorder.start();
      if (!started) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Microphone permission is needed to record voice notes.',
              ),
            ),
          );
        }
        return;
      }

      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });

      unawaited(
        widget.controller.sendTypingSignal(
          channelId: widget.channelId,
          isTyping: true,
          isRecording: true,
        ),
      );

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _recordSeconds++);
        if (_recordSeconds % 3 == 0) {
          unawaited(
            widget.controller.sendTypingSignal(
              channelId: widget.channelId,
              isTyping: true,
              isRecording: true,
            ),
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start recording: $e')),
        );
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTimer?.cancel();
    await _voiceRecorder.cancel();
    unawaited(
      widget.controller.sendTypingSignal(
        channelId: widget.channelId,
        isTyping: false,
        isRecording: false,
      ),
    );
    if (mounted) {
      setState(() {
        _isRecording = false;
        _recordSeconds = 0;
      });
    }
  }

  Future<void> _stopAndSendVoiceNote() async {
    _recordTimer?.cancel();
    setState(() {
      _isRecording = false;
      _sending = true;
    });
    unawaited(
      widget.controller.sendTypingSignal(
        channelId: widget.channelId,
        isTyping: false,
        isRecording: false,
      ),
    );

    try {
      final recorded = await _voiceRecorder.stop();
      if (recorded == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Voice note was too short or empty.')),
          );
        }
        return;
      }

      await widget.controller.sendVoiceMessage(
        channelId: widget.channelId,
        fileName: recorded.fileName,
        bytes: recorded.bytes,
        mimeType: recorded.mimeType,
        durationSeconds: recorded.durationSeconds,
        localPath: recorded.localPath,
      );
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send voice note: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _recordSeconds = 0;
        });
      }
    }
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty && _pendingFile == null) return;

    _typingStopTimer?.cancel();
    unawaited(
      widget.controller.sendTypingSignal(
        channelId: widget.channelId,
        isTyping: false,
      ),
    );

    setState(() => _sending = true);
    try {
      SharedFile? uploaded;
      if (_pendingFile != null) {
        uploaded = await widget.controller.uploadFile(
          name: _pendingFile!.name,
          bytes: _pendingFile!.bytes,
          mimeType: _pendingFile!.mimeType,
          localPath: _pendingFile!.localPath,
          channelId: widget.channelId,
        );
      }

      await widget.controller.sendMessage(
        channelId: widget.channelId,
        content: text,
        attachment: uploaded,
      );

      _msgCtrl.clear();
      setState(() => _pendingFile = null);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send message: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _showMessageActions(ChatMessage msg) async {
    final canDelete = widget.controller.canDeleteMessage(msg);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.colors;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (msg.content.isNotEmpty)
                  ListTile(
                    leading: Icon(Icons.copy_rounded, color: c.ink),
                    title: const Text('Copy text'),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: msg.content));
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Copied to clipboard')),
                        );
                      }
                    },
                  ),
                ListTile(
                  leading: Icon(Icons.done_all_rounded, color: c.primary),
                  title: const Text('Message Info (Delivered & Read)'),
                  subtitle: Text(
                    'Read by ${msg.readRecipients.length} • Delivered to ${msg.deliveredRecipients.length}',
                    style: TextStyle(fontSize: 12, color: c.inkMuted),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showMessageInfoSheet(msg);
                  },
                ),
                if (canDelete)
                  ListTile(
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: c.danger,
                    ),
                    title: Text(
                      'Delete message',
                      style: TextStyle(
                        color: c.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      Navigator.of(ctx).pop();
                      try {
                        await widget.controller.deleteMessage(msg.id);
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Could not delete message: $e'),
                            ),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showMessageInfoSheet(ChatMessage msg) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.colors;
        final readIds = msg.readRecipients;
        final deliveredOnlyIds = msg.deliveredRecipients
            .where((id) => !readIds.contains(id))
            .toList();

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Message Info',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.done_all_rounded,
                      size: 18,
                      color: Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Read by (${readIds.length})',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (readIds.isEmpty)
                  Text(
                    'Not read yet',
                    style: TextStyle(fontSize: 13, color: c.inkMuted),
                  )
                else
                  ...readIds.map((id) {
                    final m = widget.controller.memberById(id);
                    if (m == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          MemberAvatar(
                            member: m,
                            radius: 14,
                            showPresence: false,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            m.fullName,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.done_all_rounded, size: 18, color: c.inkMuted),
                    const SizedBox(width: 8),
                    Text(
                      'Delivered to (${deliveredOnlyIds.length})',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (deliveredOnlyIds.isEmpty)
                  Text(
                    readIds.isNotEmpty
                        ? 'All delivered recipients have read this'
                        : 'Pending delivery',
                    style: TextStyle(fontSize: 13, color: c.inkMuted),
                  )
                else
                  ...deliveredOnlyIds.map((id) {
                    final m = widget.controller.memberById(id);
                    if (m == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          MemberAvatar(
                            member: m,
                            radius: 14,
                            showPresence: false,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            m.fullName,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final channel = widget.controller.channels
            .where((ch) => ch.id == widget.channelId)
            .firstOrNull;
        if (channel == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Chat')),
            body: const Center(child: Text('Conversation not found.')),
          );
        }

        final partner = widget.controller.directChannelPartner(channel);
        final messages = widget.controller.messagesForChannel(channel.id);
        final typers = widget.controller.typingIndicatorsForChannel(channel.id);
        final meId = widget.controller.currentUser?.id;

        if (messages.length > _lastMessageCount) {
          _lastMessageCount = messages.length;
          widget.controller.markChannelMessagesRead(widget.channelId);
          _scrollToBottom();
        }

        final hasContentToSend =
            _msgCtrl.text.trim().isNotEmpty || _pendingFile != null;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 4,
            title: Row(
              children: [
                if (partner != null) ...[
                  MemberAvatar(member: partner, radius: 17),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.controller.channelDisplayName(channel),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        partner != null
                            ? '${partner.presence.label} • ${partner.currentActivity.isNotEmpty ? partner.currentActivity : partner.title}'
                            : (channel.description.isNotEmpty
                                ? channel.description
                                : '${widget.controller.members.length} team members'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: c.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _RealtimeStatusPill(state: widget.controller.connectionState),
                const SizedBox(width: 10),
              ],
            ),
          ),
          body: Column(
            children: [
              const Divider(),
              Expanded(
                child: messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.forum_outlined,
                                size: 42,
                                color: c.inkMuted.withValues(alpha: 0.45),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Start the conversation',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Send a message, voice note, or file. Long-press any message for read receipts or delete.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: c.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final msg = messages[index];
                          final showDateHeader = index == 0 ||
                              !_isSameDay(
                                messages[index - 1].createdAt,
                                msg.createdAt,
                              );
                          final isMe = msg.senderId == meId;
                          final sender =
                              widget.controller.memberById(msg.senderId);
                          final file = msg.attachmentFileId != null
                              ? widget.controller.fileById(
                                  msg.attachmentFileId!,
                                )
                              : null;

                          return Column(
                            children: [
                              if (showDateHeader)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: c.border),
                                    ),
                                    child: Text(
                                      AppFormatters.shortDate(msg.createdAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: c.inkMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: GestureDetector(
                                  onLongPress: () => _showMessageActions(msg),
                                  child: Row(
                                    mainAxisAlignment: isMe
                                        ? MainAxisAlignment.end
                                        : MainAxisAlignment.start,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (!isMe && sender != null) ...[
                                        MemberAvatar(
                                          member: sender,
                                          radius: 15,
                                          showPresence: false,
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Flexible(
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxWidth: MediaQuery.of(context)
                                                    .size
                                                    .width *
                                                0.78,
                                          ),
                                          child: Column(
                                            crossAxisAlignment: isMe
                                                ? CrossAxisAlignment.end
                                                : CrossAxisAlignment.start,
                                            children: [
                                              if (!isMe)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    left: 4,
                                                    bottom: 3,
                                                  ),
                                                  child: Text(
                                                    sender?.fullName ??
                                                        'Teammate',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: c.inkMuted,
                                                    ),
                                                  ),
                                                ),
                                              if (msg.isVoice && file != null)
                                                VoiceMessageBubble(
                                                  file: file,
                                                  isMe: isMe,
                                                  durationSeconds:
                                                      msg.voiceDurationSeconds,
                                                )
                                              else ...[
                                                if (msg.content.isNotEmpty)
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 14,
                                                      vertical: 10,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isMe
                                                          ? c.primaryButton
                                                          : c.surface,
                                                      borderRadius:
                                                          BorderRadius.only(
                                                        topLeft:
                                                            const Radius
                                                                .circular(16),
                                                        topRight:
                                                            const Radius
                                                                .circular(16),
                                                        bottomLeft:
                                                            Radius.circular(
                                                          isMe ? 16 : 4,
                                                        ),
                                                        bottomRight:
                                                            Radius.circular(
                                                          isMe ? 4 : 16,
                                                        ),
                                                      ),
                                                      border: isMe
                                                          ? null
                                                          : Border.all(
                                                              color: c.border,
                                                            ),
                                                    ),
                                                    child: Text(
                                                      msg.content,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        height: 1.4,
                                                        color: isMe
                                                            ? Colors.white
                                                            : c.ink,
                                                      ),
                                                    ),
                                                  ),
                                                if (file != null) ...[
                                                  if (msg.content.isNotEmpty)
                                                    const SizedBox(height: 6),
                                                  FileCard(
                                                    file: file,
                                                    compact: true,
                                                    uploaderName:
                                                        sender?.fullName ??
                                                            'Teammate',
                                                  ),
                                                ],
                                              ],
                                              const SizedBox(height: 3),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      AppFormatters.messageTime(
                                                        msg.createdAt,
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        color: c.inkMuted,
                                                      ),
                                                    ),
                                                    if (isMe) ...[
                                                      const SizedBox(width: 4),
                                                      MessageTickIcon(
                                                        message: msg,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),

              // Live Typing / Voice Recording indicator
              if (typers.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  color: c.canvas,
                  child: Row(
                    children: [
                      Icon(
                        typers.any((t) => t.isRecording)
                            ? Icons.mic_rounded
                            : Icons.more_horiz_rounded,
                        size: 15,
                        color: c.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _formatTypingLabel(typers),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.primary,
                        ),
                      ),
                    ],
                  ),
                ),

              // Composer bar
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(top: BorderSide(color: c.border)),
                  ),
                  child: _isRecording
                      ? _RecordingBar(
                          seconds: _recordSeconds,
                          onCancel: _cancelVoiceRecording,
                          onSend: _stopAndSendVoiceNote,
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_pendingFile != null)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.attach_file_rounded,
                                      size: 17,
                                      color: c.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${_pendingFile!.name} (${AppFormatters.fileSize(_pendingFile!.bytes.length)})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: c.primary,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () =>
                                          setState(() => _pendingFile = null),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: c.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed: _sending ? null : _pickFile,
                                  icon: const Icon(Icons.attach_file_rounded),
                                  tooltip: 'Attach file',
                                  color: c.inkMuted,
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _msgCtrl,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    minLines: 1,
                                    maxLines: 4,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Message, file, or voice note...',
                                      isDense: true,
                                    ),
                                    onSubmitted: (_) => _send(),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (hasContentToSend)
                                  IconButton.filled(
                                    onPressed: _sending ? null : _send,
                                    style: IconButton.styleFrom(
                                      backgroundColor: c.primaryButton,
                                      foregroundColor: Colors.white,
                                    ),
                                    tooltip: 'Send message',
                                    icon: _sending
                                        ? const SizedBox(
                                            width: 17,
                                            height: 17,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.send_rounded,
                                            size: 19,
                                          ),
                                  )
                                else
                                  IconButton.filled(
                                    onPressed:
                                        _sending ? null : _startVoiceRecording,
                                    style: IconButton.styleFrom(
                                      backgroundColor: c.primaryButton,
                                      foregroundColor: Colors.white,
                                    ),
                                    tooltip: 'Record voice note',
                                    icon: const Icon(
                                      Icons.mic_rounded,
                                      size: 20,
                                    ),
                                  ),
                              ],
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

  String _formatTypingLabel(List<TypingIndicator> typers) {
    final names = typers
        .map(
          (t) =>
              widget.controller
                  .memberById(t.memberId)
                  ?.fullName
                  .split(' ')
                  .first ??
              'Someone',
        )
        .toSet()
        .toList();
    final anyRecording = typers.any((t) => t.isRecording);
    final verb = anyRecording ? 'recording a voice note...' : 'typing...';
    if (names.length == 1) {
      return '${names.first} is $verb';
    }
    return '${names.join(', ')} are $verb';
  }
}

class MessageTickIcon extends StatelessWidget {
  const MessageTickIcon({super.key, required this.message, this.size = 15});

  final ChatMessage message;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (message.isRead) {
      return Icon(
        Icons.done_all_rounded,
        size: size,
        color: const Color(0xFF38BDF8), // Crisp blue double ticks
      );
    }
    if (message.isDelivered) {
      return Icon(
        Icons.done_all_rounded,
        size: size,
        color: context.colors.inkMuted, // Grey double ticks
      );
    }
    return Icon(
      Icons.done_rounded,
      size: size,
      color: context.colors.inkMuted, // Single sent tick
    );
  }
}

class _RecordingBar extends StatelessWidget {
  const _RecordingBar({
    required this.seconds,
    required this.onCancel,
    required this.onSend,
  });

  final int seconds;
  final VoidCallback onCancel;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.danger.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.delete_outline_rounded),
            color: c.danger,
            tooltip: 'Cancel recording',
          ),
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: c.danger,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            AppFormatters.duration(seconds),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: c.danger,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Recording voice note...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: c.ink,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: onSend,
            style: FilledButton.styleFrom(
              backgroundColor: c.primaryButton,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              minimumSize: Size.zero,
            ),
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Send', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _RealtimeStatusPill extends StatelessWidget {
  const _RealtimeStatusPill({required this.state});

  final RealtimeConnectionState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (label, color) = switch (state) {
      RealtimeConnectionState.connected => ('Live WS', c.success),
      RealtimeConnectionState.connecting => ('Connecting', c.warning),
      RealtimeConnectionState.disconnected => ('Offline', c.danger),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
