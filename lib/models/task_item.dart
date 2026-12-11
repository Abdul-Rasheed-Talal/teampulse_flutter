import 'package:flutter/material.dart';

enum TaskPriority {
  low,
  medium,
  high,
  urgent;

  String get label => switch (this) {
        TaskPriority.low => 'Low',
        TaskPriority.medium => 'Medium',
        TaskPriority.high => 'High',
        TaskPriority.urgent => 'Urgent',
      };

  Color get color => switch (this) {
        TaskPriority.low => const Color(0xFF64748B),
        TaskPriority.medium => const Color(0xFF2563EB),
        TaskPriority.high => const Color(0xFFD97706),
        TaskPriority.urgent => const Color(0xFFDC2626),
      };

  static TaskPriority fromString(String? value) {
    return TaskPriority.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TaskPriority.medium,
    );
  }
}

class TaskComment {
  const TaskComment({
    required this.id,
    required this.taskId,
    required this.authorId,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String taskId;
  final String authorId;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'task_id': taskId,
      'author_id': authorId,
      'content': content,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory TaskComment.fromMap(Map<String, dynamic> map) {
    return TaskComment(
      id: map['id'] as String,
      taskId: map['task_id'] as String,
      authorId: map['author_id'] as String,
      content: (map['content'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.description,
    required this.statusId,
    required this.assigneeId,
    required this.createdById,
    required this.priority,
    this.projectId,
    this.dueDate,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String statusId;
  final String assigneeId;
  final String createdById;
  final TaskPriority priority;
  final String? projectId;
  final DateTime? dueDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  TaskItem copyWith({
    String? id,
    String? title,
    String? description,
    String? statusId,
    String? assigneeId,
    String? createdById,
    TaskPriority? priority,
    String? projectId,
    bool clearProjectId = false,
    DateTime? dueDate,
    bool clearDueDate = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      statusId: statusId ?? this.statusId,
      assigneeId: assigneeId ?? this.assigneeId,
      createdById: createdById ?? this.createdById,
      priority: priority ?? this.priority,
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'status_id': statusId,
      'assignee_id': assigneeId,
      'created_by_id': createdById,
      'priority': priority.name,
      'project_id': projectId,
      'due_date': dueDate?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory TaskItem.fromMap(Map<String, dynamic> map) {
    return TaskItem(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      statusId: map['status_id'] as String,
      assigneeId: map['assignee_id'] as String,
      createdById: map['created_by_id'] as String,
      priority: TaskPriority.fromString(map['priority'] as String?),
      projectId: map['project_id'] as String?,
      dueDate: map['due_date'] != null
          ? DateTime.tryParse(map['due_date'] as String)
          : null,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((map['updated_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
