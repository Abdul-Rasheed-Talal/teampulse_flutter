class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.channelId,
    required this.senderId,
    required this.content,
    this.messageType = 'text',
    this.voiceDurationSeconds,
    this.attachmentFileId,
    required this.createdAt,
  });

  final String id;
  final String channelId;
  final String senderId;
  final String content;
  final String messageType; // 'text', 'file', or 'voice'
  final int? voiceDurationSeconds;
  final String? attachmentFileId;
  final DateTime createdAt;

  bool get isVoice => messageType == 'voice';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'channel_id': channelId,
      'sender_id': senderId,
      'content': content,
      'message_type': messageType,
      'voice_duration_seconds': voiceDurationSeconds,
      'attachment_file_id': attachmentFileId,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] as String,
      channelId: map['channel_id'] as String,
      senderId: map['sender_id'] as String,
      content: (map['content'] as String?) ?? '',
      messageType: (map['message_type'] as String?) ?? 'text',
      voiceDurationSeconds: (map['voice_duration_seconds'] as num?)?.toInt(),
      attachmentFileId: map['attachment_file_id'] as String?,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
