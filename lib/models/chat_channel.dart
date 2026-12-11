enum ChannelType {
  team,
  direct;

  static ChannelType fromString(String? value) {
    return value == 'direct' ? ChannelType.direct : ChannelType.team;
  }
}

class ChatChannel {
  const ChatChannel({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.memberIds,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String description;
  final ChannelType type;
  final List<String> memberIds;
  final DateTime createdAt;

  bool get isDirect => type == ChannelType.direct;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'type': type.name,
      'member_ids': memberIds,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ChatChannel.fromMap(Map<String, dynamic> map) {
    final rawMembers = map['member_ids'];
    final memberIds = rawMembers is List
        ? rawMembers.map((e) => e.toString()).toList()
        : <String>[];
    return ChatChannel(
      id: map['id'] as String,
      name: (map['name'] as String?) ?? 'General',
      description: (map['description'] as String?) ?? '',
      type: ChannelType.fromString(map['type'] as String?),
      memberIds: memberIds,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
