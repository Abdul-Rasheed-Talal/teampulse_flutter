class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.channelId,
    required this.senderId,
    required this.content,
    this.messageType = 'text',
    this.voiceDurationSeconds,
    this.attachmentFileId,
    this.deliveredTo = const [],
    this.readBy = const [],
    required this.createdAt,
  });

  final String id;
  final String channelId;
  final String senderId;
  final String content;
  final String messageType; // 'text', 'file', or 'voice'
  final int? voiceDurationSeconds;
  final String? attachmentFileId;
  final List<String> deliveredTo;
  final List<String> readBy;
  final DateTime createdAt;

  bool get isVoice => messageType == 'voice';

  List<String> get deliveredRecipients =>
      deliveredTo.where((id) => id != senderId).toList();

  List<String> get readRecipients =>
      readBy.where((id) => id != senderId).toList();

  bool get isDelivered =>
      deliveredRecipients.isNotEmpty || readRecipients.isNotEmpty;

  bool get isRead => readRecipients.isNotEmpty;

  ChatMessage copyWith({
    List<String>? deliveredTo,
    List<String>? readBy,
  }) {
    return ChatMessage(
      id: id,
      channelId: channelId,
      senderId: senderId,
      content: content,
      messageType: messageType,
      voiceDurationSeconds: voiceDurationSeconds,
      attachmentFileId: attachmentFileId,
      deliveredTo: deliveredTo ?? this.deliveredTo,
      readBy: readBy ?? this.readBy,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'channel_id': channelId,
      'sender_id': senderId,
      'content': content,
      'message_type': messageType,
      'voice_duration_seconds': voiceDurationSeconds,
      'attachment_file_id': attachmentFileId,
      'delivered_to': deliveredTo,
      'read_by': readBy,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    final rawDelivered = map['delivered_to'];
    final rawRead = map['read_by'];
    return ChatMessage(
      id: map['id'] as String,
      channelId: map['channel_id'] as String,
      senderId: map['sender_id'] as String,
      content: (map['content'] as String?) ?? '',
      messageType: (map['message_type'] as String?) ?? 'text',
      voiceDurationSeconds: (map['voice_duration_seconds'] as num?)?.toInt(),
      attachmentFileId: map['attachment_file_id'] as String?,
      deliveredTo: rawDelivered is List
          ? rawDelivered.map((e) => e.toString()).toList()
          : const [],
      readBy: rawRead is List
          ? rawRead.map((e) => e.toString()).toList()
          : const [],
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
