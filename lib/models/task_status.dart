import 'package:flutter/material.dart';

class TaskStatus {
  const TaskStatus({
    required this.id,
    required this.name,
    required this.colorHex,
    required this.iconKey,
    required this.isCompleted,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final int colorHex;
  final String iconKey;
  final bool isCompleted;
  final int sortOrder;

  Color get color => Color(colorHex);

  IconData get icon => iconForKey(iconKey);

  static IconData iconForKey(String key) {
    return switch (key) {
      'circle' => Icons.radio_button_unchecked_rounded,
      'play' => Icons.play_circle_filled_rounded,
      'eye' => Icons.visibility_rounded,
      'block' => Icons.block_rounded,
      'check' => Icons.check_circle_rounded,
      'pause' => Icons.pause_circle_filled_rounded,
      'flag' => Icons.flag_rounded,
      'clock' => Icons.schedule_rounded,
      'bolt' => Icons.bolt_rounded,
      'science' => Icons.science_rounded,
      _ => Icons.label_rounded,
    };
  }

  static const Map<String, IconData> availableIcons = {
    'circle': Icons.radio_button_unchecked_rounded,
    'play': Icons.play_circle_filled_rounded,
    'eye': Icons.visibility_rounded,
    'block': Icons.block_rounded,
    'check': Icons.check_circle_rounded,
    'pause': Icons.pause_circle_filled_rounded,
    'flag': Icons.flag_rounded,
    'clock': Icons.schedule_rounded,
    'bolt': Icons.bolt_rounded,
    'science': Icons.science_rounded,
  };

  static const List<int> presetColors = [
    0xFF64748B, // Slate
    0xFF3B82F6, // Blue
    0xFF4F46E5, // Indigo
    0xFF7C3AED, // Violet
    0xFFD97706, // Amber
    0xFFEA580C, // Orange
    0xFFDC2626, // Red
    0xFFDB2777, // Pink
    0xFF0D9488, // Teal
    0xFF059669, // Emerald
  ];

  TaskStatus copyWith({
    String? id,
    String? name,
    int? colorHex,
    String? iconKey,
    bool? isCompleted,
    int? sortOrder,
  }) {
    return TaskStatus(
      id: id ?? this.id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
      iconKey: iconKey ?? this.iconKey,
      isCompleted: isCompleted ?? this.isCompleted,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'color_hex': colorHex,
      'icon_key': iconKey,
      'is_completed': isCompleted,
      'sort_order': sortOrder,
    };
  }

  factory TaskStatus.fromMap(Map<String, dynamic> map) {
    return TaskStatus(
      id: map['id'] as String,
      name: (map['name'] as String?) ?? 'Status',
      colorHex: (map['color_hex'] as num?)?.toInt() ?? 0xFF3B82F6,
      iconKey: (map['icon_key'] as String?) ?? 'circle',
      isCompleted: (map['is_completed'] as bool?) ?? false,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}
