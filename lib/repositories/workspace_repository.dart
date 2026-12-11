import 'dart:typed_data';

import '../models/chat_channel.dart';
import '../models/chat_message.dart';
import '../models/shared_file.dart';
import '../models/task_item.dart';
import '../models/task_status.dart';
import '../models/team_member.dart';

enum RealtimeConnectionState {
  connecting,
  connected,
  localInstant,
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
    required this.currentUserId,
  });

  final List<TeamMember> members;
  final List<TaskStatus> statuses;
  final List<TaskItem> tasks;
  final List<TaskComment> comments;
  final List<ChatChannel> channels;
  final List<ChatMessage> messages;
  final List<SharedFile> files;
  final String currentUserId;

  static const empty = WorkspaceSnapshot(
    members: [],
    statuses: [],
    tasks: [],
    comments: [],
    channels: [],
    messages: [],
    files: [],
    currentUserId: '',
  );
}

abstract class WorkspaceRepository {
  bool get isLiveCloud;

  Stream<WorkspaceSnapshot> watchSnapshot();

  Stream<RealtimeConnectionState> watchConnectionState();

  Stream<List<TypingIndicator>> watchTypingIndicators();

  Future<WorkspaceSnapshot> loadSnapshot();

  Future<void> updateMyStatus({
    required PresenceStatus presence,
    required String currentActivity,
    String? currentTaskId,
    bool clearCurrentTaskId = false,
  });

  Future<TeamMember> addMember({
    required String fullName,
    required String email,
    required String title,
    required MemberRole role,
  });

  Future<void> updateMemberRole(String memberId, MemberRole role);

  Future<void> switchDemoUser(String memberId);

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
    DateTime? dueDate,
  });

  Future<void> updateTask(TaskItem task);

  Future<void> updateTaskStatus(String taskId, String newStatusId);

  Future<void> deleteTask(String taskId);

  Future<TaskComment> addTaskComment({
    required String taskId,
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

  Future<void> resetDemoData();

  Future<void> dispose();
}
