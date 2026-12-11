class SharedFile {
  const SharedFile({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    this.storagePath,
    this.url,
    this.localPath,
    this.textPreview,
    this.base64Audio,
    required this.uploadedById,
    this.channelId,
    this.taskId,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String mimeType;
  final int sizeBytes;
  final String? storagePath;
  final String? url;
  final String? localPath;
  final String? textPreview;
  final String? base64Audio;
  final String uploadedById;
  final String? channelId;
  final String? taskId;
  final DateTime createdAt;

  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  bool get isImage {
    return mimeType.startsWith('image/') ||
        const {'png', 'jpg', 'jpeg', 'gif', 'webp'}.contains(extension);
  }

  bool get isAudio {
    return mimeType.startsWith('audio/') ||
        const {'m4a', 'wav', 'mp3', 'ogg', 'webm', 'aac', 'opus'}
            .contains(extension);
  }

  bool get isDocument {
    return const {
      'pdf',
      'doc',
      'docx',
      'xls',
      'xlsx',
      'ppt',
      'pptx',
      'txt',
      'md',
      'csv',
      'json',
    }.contains(extension);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'mime_type': mimeType,
      'size_bytes': sizeBytes,
      'storage_path': storagePath,
      'url': url,
      'local_path': localPath,
      'text_preview': textPreview,
      'base64_audio': base64Audio,
      'uploaded_by_id': uploadedById,
      'channel_id': channelId,
      'task_id': taskId,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory SharedFile.fromMap(Map<String, dynamic> map) {
    return SharedFile(
      id: map['id'] as String,
      name: (map['name'] as String?) ?? 'file',
      mimeType: (map['mime_type'] as String?) ?? 'application/octet-stream',
      sizeBytes: (map['size_bytes'] as num?)?.toInt() ?? 0,
      storagePath: map['storage_path'] as String?,
      url: map['url'] as String?,
      localPath: map['local_path'] as String?,
      textPreview: map['text_preview'] as String?,
      base64Audio: map['base64_audio'] as String?,
      uploadedById: map['uploaded_by_id'] as String,
      channelId: map['channel_id'] as String?,
      taskId: map['task_id'] as String?,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
