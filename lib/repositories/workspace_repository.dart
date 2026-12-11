import 'dart:typed_data';

import '../models/announcement.dart';
import '../models/app_notification.dart';
import '../models/app_release.dart';
import '../models/chat_channel.dart';
import '../models/chat_message.dart';
import '../models/project_space.dart';
import '../models/shared_file.dart';
import '../models/task_item.dart';
import '../models/task_status.dart';
import '../models/team_member.dart';

enum RealtimeConnectionState {
  connecting,
  connected,
  disconnected,
}

class TypingIndicator {
  const TypingIndicator({
    required this.channelId,
    required this.memberId,
    required this.isRecording,
    required this.updatedAt,
  });

  final String channelId;
  final String memberId;
  final bool isRecording;
  final DateTime updatedAt;
}

class WorkspaceSnapshot {
  const WorkspaceSnapshot({
    required this.members,
    required this.statuses,
    required this.tasks,
    required this.comments,
    required this.channels,
    required this.messages,
    required this.files,
    required this.announcements,
    required this.notifications,
    this.projects = const [],
    this.projectFolders = const [],
    this.projectItems = const [],
    this.projectItemComments = const [],
    this.latestRelease,
    required this.currentUserId,
  });

  final List<TeamMember> members;
  final List<TaskStatus> statuses;
  final List<TaskItem> tasks;
  final List<TaskComment> comments;
  final List<ChatChannel> channels;
  final List<ChatMessage> messages;
  final List<SharedFile> files;
  final List<TeamAnnouncement> announcements;
  final List<AppNotification> notifications;
  final List<ProjectSpace> projects;
  final List<ProjectFolder> projectFolders;
  final List<ProjectItem> projectItems;
  final List<ProjectItemComment> projectItemComments;
  final AppRelease? latestRelease;
  final String currentUserId;

  static const empty = WorkspaceSnapshot(
    members: [],
    statuses: [],
    tasks: [],
    comments: [],
    channels: [],
    messages: [],
    files: [],
    announcements: [],
    notifications: [],
    projects: [],
    projectFolders: [],
    projectItems: [],
    projectItemComments: [],
    currentUserId: '',
  );
}

abstract class WorkspaceRepository {
  Stream<WorkspaceSnapshot> watchSnapshot();

  Stream<RealtimeConnectionState> watchConnectionState();

  Stream<List<TypingIndicator>> watchTypingIndicators();

  Stream<AppNotification> watchIncomingNotifications();

  Future<WorkspaceSnapshot> loadSnapshot();

  Future<void> refresh();

  Future<void> updateMyProfile({
    required String fullName,
    required String title,
  });

  Future<void> updateMyStatus({
    required PresenceStatus presence,
    required String currentActivity,
    String? currentTaskId,
    bool clearCurrentTaskId = false,
  });

  Future<void> updateMemberRole(String memberId, MemberRole role);

  Future<TaskStatus> createStatus({
    required String name,
    required int colorHex,
    required String iconKey,
    required bool isCompleted,
  });

  Future<void> updateStatus(TaskStatus status);

  Future<void> deleteStatus(
    String statusId, {
    required String fallbackStatusId,
  });

  Future<TaskItem> createTask({
    required String title,
    required String description,
    required String assigneeId,
    required String statusId,
    required TaskPriority priority,
    String? projectId,
    DateTime? dueDate,
  });

  Future<void> updateTask(TaskItem task);

  Future<void> updateTaskStatus(String taskId, String newStatusId);

  Future<void> deleteTask(String taskId);

  Future<TaskComment> addTaskComment({
    required String taskId,
    required String content,
  });

  Future<TeamAnnouncement> createAnnouncement({
    required String title,
    required String body,
  });

  Future<void> deleteAnnouncement(String announcementId);

  Future<void> markNotificationRead(String notificationId);

  Future<void> markAllNotificationsRead();

  Future<void> clearReadNotifications();

  Future<ProjectSpace> createProject({
    required String name,
    required String description,
    required int colorHex,
    bool createStarterFolders = true,
  });

  Future<void> deleteProject(String projectId);

  Future<ProjectFolder> createProjectFolder({
    required String projectId,
    required String name,
    required String description,
    required int colorHex,
    required String iconKey,
  });

  Future<void> deleteProjectFolder(String folderId);

  Future<ProjectItem> createProjectItem({
    required String projectId,
    required String folderId,
    required String title,
    required String content,
    required String categoryTag,
  });

  Future<void> updateProjectItem(ProjectItem item);

  Future<void> toggleProjectItemUpvote(String itemId);

  Future<void> deleteProjectItem(String itemId);

  Future<ProjectItemComment> addProjectItemComment({
    required String itemId,
    required String content,
  });

  Future<ChatChannel> openOrCreateDirectChannel(String otherMemberId);

  Future<ChatChannel> createTeamChannel({
    required String name,
    required String description,
  });

  Future<ChatMessage> sendMessage({
    required String channelId,
    required String content,
    SharedFile? attachment,
  });

  Future<ChatMessage> sendVoiceMessage({
    required String channelId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required int durationSeconds,
    String? localPath,
  });

  Future<void> deleteMessage(String messageId);

  Future<void> markChannelMessagesRead(String channelId);

  Future<AppRelease> publishAppRelease({
    required String versionName,
    required int buildNumber,
    required String releaseNotes,
    required Uint8List apkBytes,
    required String fileName,
    bool isMandatory = false,
  });

  Future<void> sendTypingSignal({
    required String channelId,
    required bool isTyping,
    bool isRecording = false,
  });

  Future<SharedFile> uploadFile({
    required String name,
    required Uint8List bytes,
    required String mimeType,
    String? localPath,
    String? channelId,
    String? taskId,
  });

  Future<void> deleteFile(String fileId);

  Future<void> dispose();
}
