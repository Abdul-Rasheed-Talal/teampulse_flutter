class TeamAnnouncement {
  const TeamAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    required this.createdById,
    required this.isPinned,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String createdById;
  final bool isPinned;
  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'created_by_id': createdById,
      'is_pinned': isPinned,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory TeamAnnouncement.fromMap(Map<String, dynamic> map) {
    return TeamAnnouncement(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      createdById: map['created_by_id'] as String,
      isPinned: (map['is_pinned'] as bool?) ?? true,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
