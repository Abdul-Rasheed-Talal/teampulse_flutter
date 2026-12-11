import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_opener.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/voice_recorder.dart';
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

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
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
        // Refresh recording indicator over WebSocket every 3s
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final channel = widget.controller.channels
            .where((c) => c.id == widget.channelId)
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
                  SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.controller.channelDisplayName(channel),
                        style: TextStyle(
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
                          color: context.colors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                _RealtimeStatusPill(state: widget.controller.connectionState),
                SizedBox(width: 10),
              ],
            ),
          ),
          body: Column(
            children: [
              Divider(),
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
                                color:
                                    context.colors.inkMuted.withValues(alpha: 0.45),
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Start the conversation',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.colors.ink,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Send a message, voice note, or file with instant real-time delivery.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.colors.inkMuted,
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
                          final isMe = msg.senderId == meId;
                          final sender =
                              widget.controller.memberById(msg.senderId);
                          final file = msg.attachmentFileId != null
                              ? widget.controller.fileById(
                                  msg.attachmentFileId!,
                                )
                              : null;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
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
                                  SizedBox(width: 8),
                                ],
                                Flexible(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.of(context).size.width *
                                              0.78,
                                    ),
                                    child: Column(
                                      crossAxisAlignment: isMe
                                          ? CrossAxisAlignment.end
                                          : CrossAxisAlignment.start,
                                      children: [
                                        if (!isMe)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 4,
                                              bottom: 3,
                                            ),
                                            child: Text(
                                              sender?.fullName ?? 'Teammate',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: context.colors.inkMuted,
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
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 10,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isMe
                                                    ? context.colors.primaryButton
                                                    : context.colors.surface,
                                                borderRadius: BorderRadius.only(
                                                  topLeft:
                                                      const Radius.circular(16),
                                                  topRight:
                                                      const Radius.circular(16),
                                                  bottomLeft: Radius.circular(
                                                    isMe ? 16 : 4,
                                                  ),
                                                  bottomRight: Radius.circular(
                                                    isMe ? 4 : 16,
                                                  ),
                                                ),
                                                border: isMe
                                                    ? null
                                                    : Border.all(
                                                        color: context.colors.border,
                                                      ),
                                              ),
                                              child: Text(
                                                msg.content,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  height: 1.4,
                                                  color: isMe
                                                      ? Colors.white
                                                      : context.colors.ink,
                                                ),
                                              ),
                                            ),
                                          if (file != null) ...[
                                            if (msg.content.isNotEmpty)
                                              SizedBox(height: 6),
                                            FileCard(
                                              file: file,
                                              compact: true,
                                              uploaderName: sender?.fullName ??
                                                  'Teammate',
                                            ),
                                          ],
                                        ],
                                        SizedBox(height: 3),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: Text(
                                            AppFormatters.messageTime(
                                              msg.createdAt,
                                            ),
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: context.colors.inkMuted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              // Live Typing / Voice Recording indicator (WebSocket)
              if (typers.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  color: context.colors.canvas,
                  child: Row(
                    children: [
                      Icon(
                        typers.any((t) => t.isRecording)
                            ? Icons.mic_rounded
                            : Icons.more_horiz_rounded,
                        size: 15,
                        color: context.colors.primary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        _formatTypingLabel(typers),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),

              // Composer bar (Text, File, or Voice Note Recording)
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    border: Border(top: BorderSide(color: context.colors.border)),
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
                                  color: context.colors.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.attach_file_rounded,
                                      size: 17,
                                      color: context.colors.primary,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${_pendingFile!.name} (${AppFormatters.fileSize(_pendingFile!.bytes.length)})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: context.colors.primary,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () =>
                                          setState(() => _pendingFile = null),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: context.colors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed: _sending ? null : _pickFile,
                                  icon: Icon(Icons.attach_file_rounded),
                                  tooltip: 'Attach file',
                                  color: context.colors.inkMuted,
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _msgCtrl,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    minLines: 1,
                                    maxLines: 4,
                                    decoration: InputDecoration(
                                      hintText: 'Message, file, or voice note...',
                                      isDense: true,
                                    ),
                                    onSubmitted: (_) => _send(),
                                  ),
                                ),
                                SizedBox(width: 6),
                                if (hasContentToSend)
                                  IconButton.filled(
                                    onPressed: _sending ? null : _send,
                                    style: IconButton.styleFrom(
                                      backgroundColor:
                                          context.colors.primaryButton,
                                      foregroundColor: Colors.white,
                                    ),
                                    tooltip: 'Send message',
                                    icon: _sending
                                        ? SizedBox(
                                            width: 17,
                                            height: 17,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Icon(
                                            Icons.send_rounded,
                                            size: 19,
                                          ),
                                  )
                                else
                                  IconButton.filled(
                                    onPressed:
                                        _sending ? null : _startVoiceRecording,
                                    style: IconButton.styleFrom(
                                      backgroundColor:
                                          context.colors.primaryButton,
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
              widget.controller.memberById(t.memberId)?.fullName.split(' ').first ??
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.colors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.danger.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onCancel,
            icon: Icon(Icons.delete_outline_rounded),
            color: context.colors.danger,
            tooltip: 'Cancel recording',
          ),
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: context.colors.danger,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 8),
          Text(
            AppFormatters.duration(seconds),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.colors.danger,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Recording voice note...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: context.colors.ink,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: onSend,
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.primaryButton,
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
    final (label, color) = switch (state) {
      RealtimeConnectionState.connected => ('Live WS', context.colors.success),
      RealtimeConnectionState.connecting => ('Connecting', context.colors.warning),
      RealtimeConnectionState.disconnected => ('Offline', context.colors.danger),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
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
