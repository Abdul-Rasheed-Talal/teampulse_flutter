class AppRelease {
  const AppRelease({
    required this.id,
    required this.versionName,
    required this.buildNumber,
    required this.releaseNotes,
    required this.apkUrl,
    required this.isMandatory,
    this.createdById,
    required this.createdAt,
  });

  final String id;
  final String versionName;
  final int buildNumber;
  final String releaseNotes;
  final String apkUrl;
  final bool isMandatory;
  final String? createdById;
  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'version_name': versionName,
      'build_number': buildNumber,
      'release_notes': releaseNotes,
      'apk_url': apkUrl,
      'is_mandatory': isMandatory,
      'created_by_id': createdById,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory AppRelease.fromMap(Map<String, dynamic> map) {
    return AppRelease(
      id: map['id'] as String,
      versionName: (map['version_name'] as String?) ?? '1.0.0',
      buildNumber: (map['build_number'] as num?)?.toInt() ?? 1,
      releaseNotes: (map['release_notes'] as String?) ?? '',
      apkUrl: (map['apk_url'] as String?) ?? '',
      isMandatory: (map['is_mandatory'] as bool?) ?? false,
      createdById: map['created_by_id'] as String?,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
