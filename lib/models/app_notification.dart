import 'package:flutter/material.dart';

enum NotificationType {
  message,
  voice,
  announcement,
  taskAssigned,
  taskStatus,
  taskComment,
  fileShared,
  projectUpdate,
  appUpdate;

  String get dbValue => switch (this) {
        NotificationType.message => 'message',
        NotificationType.voice => 'voice',
        NotificationType.announcement => 'announcement',
        NotificationType.taskAssigned => 'task_assigned',
        NotificationType.taskStatus => 'task_status',
        NotificationType.taskComment => 'task_comment',
        NotificationType.fileShared => 'file_shared',
        NotificationType.projectUpdate => 'project_update',
        NotificationType.appUpdate => 'app_update',
      };

  String get label => switch (this) {
        NotificationType.message => 'Message',
        NotificationType.voice => 'Voice Note',
        NotificationType.announcement => 'Announcement',
        NotificationType.taskAssigned => 'Task Assigned',
        NotificationType.taskStatus => 'Task Update',
        NotificationType.taskComment => 'Task Comment',
        NotificationType.fileShared => 'Shared File',
        NotificationType.projectUpdate => 'Project Idea',
        NotificationType.appUpdate => 'App Update',
      };

  IconData get icon => switch (this) {
        NotificationType.message => Icons.chat_bubble_rounded,
        NotificationType.voice => Icons.mic_rounded,
        NotificationType.announcement => Icons.campaign_rounded,
        NotificationType.taskAssigned => Icons.assignment_ind_rounded,
        NotificationType.taskStatus => Icons.task_alt_rounded,
        NotificationType.taskComment => Icons.comment_rounded,
        NotificationType.fileShared => Icons.attach_file_rounded,
        NotificationType.projectUpdate => Icons.lightbulb_rounded,
        NotificationType.appUpdate => Icons.system_update_rounded,
      };

  Color get color => switch (this) {
        NotificationType.message => const Color(0xFF4338CA),
        NotificationType.voice => const Color(0xFF0D9488),
        NotificationType.announcement => const Color(0xFFD97706),
        NotificationType.taskAssigned => const Color(0xFF2563EB),
        NotificationType.taskStatus => const Color(0xFF059669),
        NotificationType.taskComment => const Color(0xFF7C3AED),
        NotificationType.fileShared => const Color(0xFF0284C7),
        NotificationType.projectUpdate => const Color(0xFFEA580C),
        NotificationType.appUpdate => const Color(0xFF16A34A),
      };

  static NotificationType fromString(String? value) {
    return switch (value) {
      'voice' => NotificationType.voice,
      'announcement' => NotificationType.announcement,
      'task_assigned' => NotificationType.taskAssigned,
      'task_status' => NotificationType.taskStatus,
      'task_comment' => NotificationType.taskComment,
      'file_shared' => NotificationType.fileShared,
      'project_update' => NotificationType.projectUpdate,
      'app_update' => NotificationType.appUpdate,
      _ => NotificationType.message,
    };
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.recipientId,
    this.actorId,
    required this.type,
    required this.title,
    required this.body,
    this.referenceId,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String recipientId;
  final String? actorId;
  final NotificationType type;
  final String title;
  final String body;
  final String? referenceId;
  final bool isRead;
  final DateTime createdAt;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      recipientId: recipientId,
      actorId: actorId,
      type: type,
      title: title,
      body: body,
      referenceId: referenceId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'recipient_id': recipientId,
      'actor_id': actorId,
      'type': type.dbValue,
      'title': title,
      'body': body,
      'reference_id': referenceId,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: map['id'] as String,
      recipientId: map['recipient_id'] as String,
      actorId: map['actor_id'] as String?,
      type: NotificationType.fromString(map['type'] as String?),
      title: (map['title'] as String?) ?? 'TeamPulse',
      body: (map['body'] as String?) ?? '',
      referenceId: map['reference_id'] as String?,
      isRead: (map['is_read'] as bool?) ?? false,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
