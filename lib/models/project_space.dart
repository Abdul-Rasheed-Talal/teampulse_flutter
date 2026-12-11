import 'package:flutter/material.dart';

class ProjectSpace {
  const ProjectSpace({
    required this.id,
    required this.name,
    required this.description,
    required this.colorHex,
    required this.createdById,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final int colorHex;
  final String createdById;
  final DateTime createdAt;
  final DateTime updatedAt;

  Color get color => Color(colorHex);

  static const List<int> presetColors = [
    0xFF4338CA, // Indigo
    0xFF0D9488, // Teal
    0xFF2563EB, // Blue
    0xFF7C3AED, // Violet
    0xFFD97706, // Amber
    0xFF059669, // Emerald
    0xFFDB2777, // Pink
    0xFFDC2626, // Red
  ];

  ProjectSpace copyWith({
    String? name,
    String? description,
    int? colorHex,
    DateTime? updatedAt,
  }) {
    return ProjectSpace(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      colorHex: colorHex ?? this.colorHex,
      createdById: createdById,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'color_hex': colorHex,
      'created_by_id': createdById,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory ProjectSpace.fromMap(Map<String, dynamic> map) {
    return ProjectSpace(
      id: map['id'] as String,
      name: (map['name'] as String?) ?? 'Untitled Project',
      description: (map['description'] as String?) ?? '',
      colorHex: (map['color_hex'] as num?)?.toInt() ?? 0xFF4338CA,
      createdById: map['created_by_id'] as String,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((map['updated_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ProjectFolder {
  const ProjectFolder({
    required this.id,
    required this.projectId,
    required this.name,
    required this.description,
    required this.colorHex,
    required this.iconKey,
    required this.createdById,
    required this.createdAt,
  });

  final String id;
  final String projectId;
  final String name;
  final String description;
  final int colorHex;
  final String iconKey;
  final String createdById;
  final DateTime createdAt;

  Color get color => Color(colorHex);
  IconData get icon => iconForKey(iconKey);

  static IconData iconForKey(String key) {
    return switch (key) {
      'lightbulb' => Icons.lightbulb_outline_rounded,
      'forum' => Icons.forum_outlined,
      'architecture' => Icons.architecture_rounded,
      'design' => Icons.palette_outlined,
      'rocket' => Icons.rocket_launch_outlined,
      'science' => Icons.science_outlined,
      'bookmark' => Icons.bookmark_border_rounded,
      'notes' => Icons.sticky_note_2_outlined,
      _ => Icons.folder_outlined,
    };
  }

  static const Map<String, IconData> availableIcons = {
    'lightbulb': Icons.lightbulb_outline_rounded,
    'forum': Icons.forum_outlined,
    'folder': Icons.folder_outlined,
    'architecture': Icons.architecture_rounded,
    'design': Icons.palette_outlined,
    'rocket': Icons.rocket_launch_outlined,
    'science': Icons.science_outlined,
    'notes': Icons.sticky_note_2_outlined,
  };

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'project_id': projectId,
      'name': name,
      'description': description,
      'color_hex': colorHex,
      'icon_key': iconKey,
      'created_by_id': createdById,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ProjectFolder.fromMap(Map<String, dynamic> map) {
    return ProjectFolder(
      id: map['id'] as String,
      projectId: map['project_id'] as String,
      name: (map['name'] as String?) ?? 'Folder',
      description: (map['description'] as String?) ?? '',
      colorHex: (map['color_hex'] as num?)?.toInt() ?? 0xFF4338CA,
      iconKey: (map['icon_key'] as String?) ?? 'folder',
      createdById: map['created_by_id'] as String,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ProjectItem {
  const ProjectItem({
    required this.id,
    required this.projectId,
    required this.folderId,
    required this.title,
    required this.content,
    required this.categoryTag,
    required this.upvoterIds,
    required this.createdById,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String projectId;
  final String folderId;
  final String title;
  final String content;
  final String categoryTag;
  final List<String> upvoterIds;
  final String createdById;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const List<String> presetTags = [
    'Future Idea',
    'Discussion',
    'Feature',
    'Research',
    'Decision',
    'Note',
  ];

  ProjectItem copyWith({
    String? title,
    String? content,
    String? categoryTag,
    List<String>? upvoterIds,
    DateTime? updatedAt,
  }) {
    return ProjectItem(
      id: id,
      projectId: projectId,
      folderId: folderId,
      title: title ?? this.title,
      content: content ?? this.content,
      categoryTag: categoryTag ?? this.categoryTag,
      upvoterIds: upvoterIds ?? this.upvoterIds,
      createdById: createdById,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'project_id': projectId,
      'folder_id': folderId,
      'title': title,
      'content': content,
      'category_tag': categoryTag,
      'upvoter_ids': upvoterIds,
      'created_by_id': createdById,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory ProjectItem.fromMap(Map<String, dynamic> map) {
    final rawUpvoters = map['upvoter_ids'];
    final upvoterIds = rawUpvoters is List
        ? rawUpvoters.map((e) => e.toString()).toList()
        : <String>[];
    return ProjectItem(
      id: map['id'] as String,
      projectId: map['project_id'] as String,
      folderId: map['folder_id'] as String,
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
      categoryTag: (map['category_tag'] as String?) ?? 'Future Idea',
      upvoterIds: upvoterIds,
      createdById: map['created_by_id'] as String,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((map['updated_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ProjectItemComment {
  const ProjectItemComment({
    required this.id,
    required this.itemId,
    required this.authorId,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String itemId;
  final String authorId;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'item_id': itemId,
      'author_id': authorId,
      'content': content,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ProjectItemComment.fromMap(Map<String, dynamic> map) {
    return ProjectItemComment(
      id: map['id'] as String,
      itemId: map['item_id'] as String,
      authorId: map['author_id'] as String,
      content: (map['content'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
