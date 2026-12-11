import 'package:flutter/material.dart';

enum MemberRole {
  leader,
  member;

  String get label => switch (this) {
        MemberRole.leader => 'Team Leader',
        MemberRole.member => 'Team Member',
      };

  static MemberRole fromString(String? value) {
    return value == 'leader' ? MemberRole.leader : MemberRole.member;
  }
}

enum PresenceStatus {
  online,
  working,
  inMeeting,
  busy,
  away,
  offline;

  String get label => switch (this) {
        PresenceStatus.online => 'Available',
        PresenceStatus.working => 'Working',
        PresenceStatus.inMeeting => 'In a Meeting',
        PresenceStatus.busy => 'Focused / Busy',
        PresenceStatus.away => 'Away',
        PresenceStatus.offline => 'Offline',
      };

  Color get color => switch (this) {
        PresenceStatus.online => const Color(0xFF16A34A),
        PresenceStatus.working => const Color(0xFF2563EB),
        PresenceStatus.inMeeting => const Color(0xFF7C3AED),
        PresenceStatus.busy => const Color(0xFFDC2626),
        PresenceStatus.away => const Color(0xFFD97706),
        PresenceStatus.offline => const Color(0xFF94A3B8),
      };

  IconData get icon => switch (this) {
        PresenceStatus.online => Icons.check_circle_rounded,
        PresenceStatus.working => Icons.laptop_mac_rounded,
        PresenceStatus.inMeeting => Icons.videocam_rounded,
        PresenceStatus.busy => Icons.do_not_disturb_on_rounded,
        PresenceStatus.away => Icons.schedule_rounded,
        PresenceStatus.offline => Icons.radio_button_unchecked_rounded,
      };

  static PresenceStatus fromString(String? value) {
    return PresenceStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PresenceStatus.online,
    );
  }
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.fullName,
    required this.email,
    required this.title,
    required this.role,
    required this.presence,
    required this.currentActivity,
    this.currentTaskId,
    required this.avatarColorHex,
    required this.updatedAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String title;
  final MemberRole role;
  final PresenceStatus presence;
  final String currentActivity;
  final String? currentTaskId;
  final int avatarColorHex;
  final DateTime updatedAt;

  bool get isLeader => role == MemberRole.leader;

  Color get avatarColor => Color(avatarColorHex);

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  TeamMember copyWith({
    String? id,
    String? fullName,
    String? email,
    String? title,
    MemberRole? role,
    PresenceStatus? presence,
    String? currentActivity,
    String? currentTaskId,
    bool clearCurrentTaskId = false,
    int? avatarColorHex,
    DateTime? updatedAt,
  }) {
    return TeamMember(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      title: title ?? this.title,
      role: role ?? this.role,
      presence: presence ?? this.presence,
      currentActivity: currentActivity ?? this.currentActivity,
      currentTaskId:
          clearCurrentTaskId ? null : (currentTaskId ?? this.currentTaskId),
      avatarColorHex: avatarColorHex ?? this.avatarColorHex,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'title': title,
      'role': role.name,
      'presence': presence.name,
      'current_activity': currentActivity,
      'current_task_id': currentTaskId,
      'avatar_color_hex': avatarColorHex,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory TeamMember.fromMap(Map<String, dynamic> map) {
    return TeamMember(
      id: map['id'] as String,
      fullName: (map['full_name'] as String?) ?? 'Unknown',
      email: (map['email'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Team Member',
      role: MemberRole.fromString(map['role'] as String?),
      presence: PresenceStatus.fromString(map['presence'] as String?),
      currentActivity: (map['current_activity'] as String?) ?? '',
      currentTaskId: map['current_task_id'] as String?,
      avatarColorHex:
          (map['avatar_color_hex'] as num?)?.toInt() ?? 0xFF4F46E5,
      updatedAt: DateTime.tryParse((map['updated_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
