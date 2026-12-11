import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:teampulse/app.dart';
import 'package:teampulse/core/config/supabase_config.dart';
import 'package:teampulse/core/theme/app_theme.dart';
import 'package:teampulse/core/theme/theme_controller.dart';
import 'package:teampulse/models/announcement.dart';
import 'package:teampulse/models/app_notification.dart';
import 'package:teampulse/models/app_release.dart';
import 'package:teampulse/models/chat_channel.dart';
import 'package:teampulse/models/chat_message.dart';
import 'package:teampulse/models/project_space.dart';
import 'package:teampulse/models/shared_file.dart';
import 'package:teampulse/models/task_item.dart';
import 'package:teampulse/models/task_status.dart';
import 'package:teampulse/models/team_member.dart';
import 'package:teampulse/repositories/workspace_repository.dart';
import 'package:teampulse/state/workspace_controller.dart';

/// Test-only in-memory repository so tests run offline without shipping any
/// dummy data in production app code.
class _InMemoryTestRepository implements WorkspaceRepository {
  _InMemoryTestRepository({required WorkspaceSnapshot initial})
      : _snapshot = initial;

  static const _uuid = Uuid();
  WorkspaceSnapshot _snapshot;
  final _controller = StreamController<WorkspaceSnapshot>.broadcast(sync: true);
  final _connectionController =
      StreamController<RealtimeConnectionState>.broadcast(sync: true);
  final _typingController =
      StreamController<List<TypingIndicator>>.broadcast(sync: true);
  final _incomingNotificationController =
      StreamController<AppNotification>.broadcast(sync: true);

  void _emit(WorkspaceSnapshot next) {
    _snapshot = next;
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  WorkspaceSnapshot _copySnapshot({
    List<TeamMember>? members,
    List<TaskStatus>? statuses,
    List<TaskItem>? tasks,
    List<TaskComment>? comments,
    List<ChatChannel>? channels,
    List<ChatMessage>? messages,
    List<SharedFile>? files,
    List<TeamAnnouncement>? announcements,
    List<AppNotification>? notifications,
    List<ProjectSpace>? projects,
    List<ProjectFolder>? projectFolders,
    List<ProjectItem>? projectItems,
    List<ProjectItemComment>? projectItemComments,
    AppRelease? latestRelease,
    String? currentUserId,
  }) {
    return WorkspaceSnapshot(
      members: members ?? _snapshot.members,
      statuses: statuses ?? _snapshot.statuses,
      tasks: tasks ?? _snapshot.tasks,
      comments: comments ?? _snapshot.comments,
      channels: channels ?? _snapshot.channels,
      messages: messages ?? _snapshot.messages,
      files: files ?? _snapshot.files,
      announcements: announcements ?? _snapshot.announcements,
      notifications: notifications ?? _snapshot.notifications,
      projects: projects ?? _snapshot.projects,
      projectFolders: projectFolders ?? _snapshot.projectFolders,
      projectItems: projectItems ?? _snapshot.projectItems,
      projectItemComments: projectItemComments ?? _snapshot.projectItemComments,
      latestRelease: latestRelease ?? _snapshot.latestRelease,
      currentUserId: currentUserId ?? _snapshot.currentUserId,
    );
  }

  void switchCurrentUser(String userId) {
    _emit(_copySnapshot(currentUserId: userId));
  }

  void simulateIncomingNotification(AppNotification notification) {
    _emit(
      _copySnapshot(
        notifications: [notification, ..._snapshot.notifications],
      ),
    );
    if (!_incomingNotificationController.isClosed) {
      _incomingNotificationController.add(notification);
    }
  }

  @override
  Stream<WorkspaceSnapshot> watchSnapshot() => _controller.stream;

  @override
  Stream<RealtimeConnectionState> watchConnectionState() =>
      _connectionController.stream;

  @override
  Stream<List<TypingIndicator>> watchTypingIndicators() =>
      _typingController.stream;

  @override
  Stream<AppNotification> watchIncomingNotifications() =>
      _incomingNotificationController.stream;

  @override
  Future<WorkspaceSnapshot> loadSnapshot() async {
    _connectionController.add(RealtimeConnectionState.connected);
    return _snapshot;
  }

  @override
  Future<void> refresh() async {
    _emit(_snapshot);
  }

  @override
  Future<void> updateMyProfile({
    required String fullName,
    required String title,
  }) async {
    final next = _snapshot.members
        .map(
          (m) => m.id == _snapshot.currentUserId
              ? m.copyWith(fullName: fullName, title: title)
              : m,
        )
        .toList();
    _emit(_copySnapshot(members: next));
  }

  @override
  Future<void> updateMyStatus({
    required PresenceStatus presence,
    required String currentActivity,
    String? currentTaskId,
    bool clearCurrentTaskId = false,
  }) async {
    final next = _snapshot.members
        .map(
          (m) => m.id == _snapshot.currentUserId
              ? m.copyWith(
                  presence: presence,
                  currentActivity: currentActivity,
                  currentTaskId: currentTaskId,
                  clearCurrentTaskId: clearCurrentTaskId,
                  updatedAt: DateTime.now(),
                )
              : m,
        )
        .toList();
    _emit(_copySnapshot(members: next));
  }

  @override
  Future<void> updateMemberRole(String memberId, MemberRole role) async {
    final next = _snapshot.members
        .map((m) => m.id == memberId ? m.copyWith(role: role) : m)
        .toList();
    _emit(_copySnapshot(members: next));
  }

  @override
  Future<TaskStatus> createStatus({
    required String name,
    required int colorHex,
    required String iconKey,
    required bool isCompleted,
  }) async {
    final status = TaskStatus(
      id: _uuid.v4(),
      name: name,
      colorHex: colorHex,
      iconKey: iconKey,
      isCompleted: isCompleted,
      sortOrder: _snapshot.statuses.length,
    );
    _emit(_copySnapshot(statuses: [..._snapshot.statuses, status]));
    return status;
  }

  @override
  Future<void> updateStatus(TaskStatus status) async {}

  @override
  Future<void> deleteStatus(
    String statusId, {
    required String fallbackStatusId,
  }) async {
    final nextTasks = _snapshot.tasks
        .map(
          (t) =>
              t.statusId == statusId ? t.copyWith(statusId: fallbackStatusId) : t,
        )
        .toList();
    final nextStatuses =
        _snapshot.statuses.where((s) => s.id != statusId).toList();
    _emit(_copySnapshot(statuses: nextStatuses, tasks: nextTasks));
  }

  @override
  Future<TaskItem> createTask({
    required String title,
    required String description,
    required String assigneeId,
    required String statusId,
    required TaskPriority priority,
    String? projectId,
    DateTime? dueDate,
  }) async {
    final now = DateTime.now();
    final task = TaskItem(
      id: _uuid.v4(),
      title: title,
      description: description,
      statusId: statusId,
      assigneeId: assigneeId,
      createdById: _snapshot.currentUserId,
      priority: priority,
      projectId: projectId,
      dueDate: dueDate,
      createdAt: now,
      updatedAt: now,
    );
    _emit(_copySnapshot(tasks: [task, ..._snapshot.tasks]));
    return task;
  }

  @override
  Future<void> updateTask(TaskItem task) async {}

  @override
  Future<void> updateTaskStatus(String taskId, String newStatusId) async {
    final nextTasks = _snapshot.tasks
        .map(
          (t) => t.id == taskId
              ? t.copyWith(statusId: newStatusId, updatedAt: DateTime.now())
              : t,
        )
        .toList();
    _emit(_copySnapshot(tasks: nextTasks));
  }

  @override
  Future<void> deleteTask(String taskId) async {}

  @override
  Future<TaskComment> addTaskComment({
    required String taskId,
    required String content,
  }) async {
    final comment = TaskComment(
      id: _uuid.v4(),
      taskId: taskId,
      authorId: _snapshot.currentUserId,
      content: content,
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(comments: [..._snapshot.comments, comment]));
    return comment;
  }

  @override
  Future<TeamAnnouncement> createAnnouncement({
    required String title,
    required String body,
  }) async {
    final ann = TeamAnnouncement(
      id: _uuid.v4(),
      title: title,
      body: body,
      createdById: _snapshot.currentUserId,
      isPinned: true,
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(announcements: [ann, ..._snapshot.announcements]));
    return ann;
  }

  @override
  Future<void> deleteAnnouncement(String announcementId) async {
    _emit(
      _copySnapshot(
        announcements: _snapshot.announcements
            .where((a) => a.id != announcementId)
            .toList(),
      ),
    );
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    _emit(
      _copySnapshot(
        notifications: _snapshot.notifications
            .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
            .toList(),
      ),
    );
  }

  @override
  Future<void> markAllNotificationsRead() async {
    _emit(
      _copySnapshot(
        notifications:
            _snapshot.notifications.map((n) => n.copyWith(isRead: true)).toList(),
      ),
    );
  }

  @override
  Future<void> clearReadNotifications() async {
    _emit(
      _copySnapshot(
        notifications:
            _snapshot.notifications.where((n) => !n.isRead).toList(),
      ),
    );
  }

  @override
  Future<ProjectSpace> createProject({
    required String name,
    required String description,
    required int colorHex,
    bool createStarterFolders = true,
  }) async {
    final now = DateTime.now();
    final project = ProjectSpace(
      id: _uuid.v4(),
      name: name,
      description: description,
      colorHex: colorHex,
      createdById: _snapshot.currentUserId,
      createdAt: now,
      updatedAt: now,
    );
    final folders = List<ProjectFolder>.from(_snapshot.projectFolders);
    if (createStarterFolders) {
      folders.add(
        ProjectFolder(
          id: _uuid.v4(),
          projectId: project.id,
          name: 'Future Ideas',
          description: 'Upcoming concepts',
          colorHex: 0xFFD97706,
          iconKey: 'lightbulb',
          createdById: _snapshot.currentUserId,
          createdAt: now,
        ),
      );
    }
    _emit(
      _copySnapshot(
        projects: [project, ..._snapshot.projects],
        projectFolders: folders,
      ),
    );
    return project;
  }

  @override
  Future<void> deleteProject(String projectId) async {
    _emit(
      _copySnapshot(
        projects: _snapshot.projects.where((p) => p.id != projectId).toList(),
      ),
    );
  }

  @override
  Future<ProjectFolder> createProjectFolder({
    required String projectId,
    required String name,
    required String description,
    required int colorHex,
    required String iconKey,
  }) async {
    final folder = ProjectFolder(
      id: _uuid.v4(),
      projectId: projectId,
      name: name,
      description: description,
      colorHex: colorHex,
      iconKey: iconKey,
      createdById: _snapshot.currentUserId,
      createdAt: DateTime.now(),
    );
    _emit(
      _copySnapshot(projectFolders: [..._snapshot.projectFolders, folder]),
    );
    return folder;
  }

  @override
  Future<void> deleteProjectFolder(String folderId) async {
    _emit(
      _copySnapshot(
        projectFolders:
            _snapshot.projectFolders.where((f) => f.id != folderId).toList(),
      ),
    );
  }

  @override
  Future<ProjectItem> createProjectItem({
    required String projectId,
    required String folderId,
    required String title,
    required String content,
    required String categoryTag,
  }) async {
    final now = DateTime.now();
    final item = ProjectItem(
      id: _uuid.v4(),
      projectId: projectId,
      folderId: folderId,
      title: title,
      content: content,
      categoryTag: categoryTag,
      upvoterIds: const [],
      createdById: _snapshot.currentUserId,
      createdAt: now,
      updatedAt: now,
    );
    _emit(_copySnapshot(projectItems: [item, ..._snapshot.projectItems]));
    return item;
  }

  @override
  Future<void> updateProjectItem(ProjectItem item) async {}

  @override
  Future<void> toggleProjectItemUpvote(String itemId) async {
    final next = _snapshot.projectItems.map((i) {
      if (i.id != itemId) return i;
      final list = List<String>.from(i.upvoterIds);
      if (list.contains(_snapshot.currentUserId)) {
        list.remove(_snapshot.currentUserId);
      } else {
        list.add(_snapshot.currentUserId);
      }
      return i.copyWith(upvoterIds: list);
    }).toList();
    _emit(_copySnapshot(projectItems: next));
  }

  @override
  Future<void> deleteProjectItem(String itemId) async {}

  @override
  Future<ProjectItemComment> addProjectItemComment({
    required String itemId,
    required String content,
  }) async {
    final comment = ProjectItemComment(
      id: _uuid.v4(),
      itemId: itemId,
      authorId: _snapshot.currentUserId,
      content: content,
      createdAt: DateTime.now(),
    );
    _emit(
      _copySnapshot(
        projectItemComments: [..._snapshot.projectItemComments, comment],
      ),
    );
    return comment;
  }

  @override
  Future<ChatChannel> openOrCreateDirectChannel(String otherMemberId) async {
    final channel = ChatChannel(
      id: _uuid.v4(),
      name: 'Direct',
      description: 'Direct conversation',
      type: ChannelType.direct,
      memberIds: [_snapshot.currentUserId, otherMemberId],
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(channels: [..._snapshot.channels, channel]));
    return channel;
  }

  @override
  Future<ChatChannel> createTeamChannel({
    required String name,
    required String description,
  }) async {
    final channel = ChatChannel(
      id: _uuid.v4(),
      name: name,
      description: description,
      type: ChannelType.team,
      memberIds: const [],
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(channels: [..._snapshot.channels, channel]));
    return channel;
  }

  @override
  Future<ChatMessage> sendMessage({
    required String channelId,
    required String content,
    SharedFile? attachment,
  }) async {
    final msg = ChatMessage(
      id: _uuid.v4(),
      channelId: channelId,
      senderId: _snapshot.currentUserId,
      content: content,
      messageType: attachment != null ? 'file' : 'text',
      attachmentFileId: attachment?.id,
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(messages: [..._snapshot.messages, msg]));
    return msg;
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    _emit(
      _copySnapshot(
        messages: _snapshot.messages.where((m) => m.id != messageId).toList(),
      ),
    );
  }

  @override
  Future<void> markChannelMessagesRead(String channelId) async {
    final uid = _snapshot.currentUserId;
    final next = _snapshot.messages.map((m) {
      if (m.channelId != channelId || m.senderId == uid) return m;
      return m.copyWith(
        deliveredTo: {...m.deliveredTo, uid}.toList(),
        readBy: {...m.readBy, uid}.toList(),
      );
    }).toList();
    _emit(_copySnapshot(messages: next));
  }

  @override
  Future<AppRelease> publishAppRelease({
    required String versionName,
    required int buildNumber,
    required String releaseNotes,
    required Uint8List apkBytes,
    required String fileName,
    bool isMandatory = false,
  }) async {
    final rel = AppRelease(
      id: _uuid.v4(),
      versionName: versionName,
      buildNumber: buildNumber,
      releaseNotes: releaseNotes,
      apkUrl: 'https://example.com/$fileName',
      isMandatory: isMandatory,
      createdById: _snapshot.currentUserId,
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(latestRelease: rel));
    return rel;
  }

  @override
  Future<ChatMessage> sendVoiceMessage({
    required String channelId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required int durationSeconds,
    String? localPath,
  }) async {
    final audioFile = await uploadFile(
      name: fileName,
      bytes: bytes,
      mimeType: mimeType,
      localPath: localPath,
      channelId: channelId,
    );
    final msg = ChatMessage(
      id: _uuid.v4(),
      channelId: channelId,
      senderId: _snapshot.currentUserId,
      content: '',
      messageType: 'voice',
      voiceDurationSeconds: durationSeconds,
      attachmentFileId: audioFile.id,
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(messages: [..._snapshot.messages, msg]));
    return msg;
  }

  @override
  Future<void> sendTypingSignal({
    required String channelId,
    required bool isTyping,
    bool isRecording = false,
  }) async {}

  @override
  Future<SharedFile> uploadFile({
    required String name,
    required Uint8List bytes,
    required String mimeType,
    String? localPath,
    String? channelId,
    String? taskId,
  }) async {
    final file = SharedFile(
      id: _uuid.v4(),
      name: name,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      localPath: localPath,
      uploadedById: _snapshot.currentUserId,
      channelId: channelId,
      taskId: taskId,
      createdAt: DateTime.now(),
    );
    _emit(_copySnapshot(files: [file, ..._snapshot.files]));
    return file;
  }

  @override
  Future<void> deleteFile(String fileId) async {}

  @override
  Future<void> dispose() async {
    await _controller.close();
    await _connectionController.close();
    await _typingController.close();
    await _incomingNotificationController.close();
  }
}

WorkspaceSnapshot _buildFreshSnapshot() {
  final now = DateTime.now();
  return WorkspaceSnapshot(
    currentUserId: 'u-leader',
    members: [
      TeamMember(
        id: 'u-leader',
        fullName: 'Lead User',
        email: 'lead@team.com',
        title: 'Team Lead',
        role: MemberRole.leader,
        presence: PresenceStatus.online,
        currentActivity: '',
        avatarColorHex: 0xFF4338CA,
        updatedAt: now,
      ),
      TeamMember(
        id: 'u-member',
        fullName: 'Member User',
        email: 'member@team.com',
        title: 'Engineer',
        role: MemberRole.member,
        presence: PresenceStatus.working,
        currentActivity: 'Working on sprint tasks',
        avatarColorHex: 0xFF0D9488,
        updatedAt: now,
      ),
    ],
    statuses: const [
      TaskStatus(
        id: 'st-todo',
        name: 'To Do',
        colorHex: 0xFF64748B,
        iconKey: 'circle',
        isCompleted: false,
        sortOrder: 0,
      ),
      TaskStatus(
        id: 'st-current',
        name: 'Current',
        colorHex: 0xFF2563EB,
        iconKey: 'play',
        isCompleted: false,
        sortOrder: 1,
      ),
      TaskStatus(
        id: 'st-done',
        name: 'Done (Successful)',
        colorHex: 0xFF059669,
        iconKey: 'check',
        isCompleted: true,
        sortOrder: 2,
      ),
    ],
    tasks: const [],
    comments: const [],
    channels: [
      ChatChannel(
        id: 'ch-general',
        name: 'General',
        description: 'Team updates and announcements',
        type: ChannelType.team,
        memberIds: const [],
        createdAt: now,
      ),
    ],
    messages: const [],
    files: const [],
    announcements: const [],
    notifications: const [],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('default SupabaseConfig.production uses configured production project',
      () {
    expect(
      SupabaseConfig.production.url,
      'https://gxbpnmgmdfscasagabkj.supabase.co',
    );
    expect(
      SupabaseConfig.production.publishableKey,
      'sb_publishable_jgS2xA6BIe2FPmQJ7x74iQ_-1IE9OzW',
    );
  });

  group('Production WorkspaceController logic', () {
    test('leader assigns task and member moves it Current -> Done (Successful)',
        () async {
      final repo = _InMemoryTestRepository(initial: _buildFreshSnapshot());
      final controller = WorkspaceController(injectedRepository: repo);
      await controller.initialize();

      expect(controller.isLeader, isTrue);
      expect(controller.tasks, isEmpty);

      final created = await controller.createTask(
        title: 'Prepare production release',
        description: 'Deploy and verify Supabase tables.',
        assigneeId: 'u-member',
        statusId: 'st-current',
        priority: TaskPriority.high,
      );
      expect(created, isNotNull);
      expect(controller.taskById(created!.id)?.assigneeId, 'u-member');

      repo.switchCurrentUser('u-member');
      expect(controller.isLeader, isFalse);
      expect(controller.canModifyTaskStatus(created), isTrue);

      await controller.updateTaskStatus(created.id, 'st-done');
      expect(controller.taskById(created.id)?.statusId, 'st-done');
      expect(controller.statusOrFallback('st-done').isCompleted, isTrue);

      controller.dispose();
    });

    test('custom task statuses, live status, chat, files, and voice notes work',
        () async {
      final repo = _InMemoryTestRepository(initial: _buildFreshSnapshot());
      final controller = WorkspaceController(injectedRepository: repo);
      await controller.initialize();

      // Custom status
      final custom = await controller.createStatus(
        name: 'Waiting for Client',
        colorHex: 0xFF7C3AED,
        iconKey: 'clock',
        isCompleted: false,
      );
      expect(custom, isNotNull);

      final task = await controller.createTask(
        title: 'Client review',
        description: '',
        assigneeId: 'u-member',
        statusId: custom!.id,
        priority: TaskPriority.medium,
      );
      await controller.deleteStatus(custom.id, fallbackStatusId: 'st-todo');
      expect(controller.taskById(task!.id)?.statusId, 'st-todo');

      // Live status & profile
      await controller.updateMyStatus(
        presence: PresenceStatus.inMeeting,
        currentActivity: 'Daily standup',
      );
      expect(controller.currentUser?.presence, PresenceStatus.inMeeting);

      // File upload + message + voice note
      final dm = await controller.openOrCreateDirectChannel('u-member');
      final file = await controller.uploadFile(
        name: 'spec.txt',
        bytes: Uint8List.fromList(utf8.encode('Spec doc')),
        mimeType: 'text/plain',
        channelId: dm!.id,
      );
      await controller.sendMessage(
        channelId: dm.id,
        content: 'Here is the spec',
        attachment: file,
      );
      final voice = await controller.sendVoiceMessage(
        channelId: dm.id,
        fileName: 'note.m4a',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        mimeType: 'audio/mp4',
        durationSeconds: 9,
      );

      expect(voice?.isVoice, isTrue);
      expect(voice?.voiceDurationSeconds, 9);
      expect(controller.files.length, 2);

      // Announcements & notifications inbox
      final ann = await controller.createAnnouncement(
        title: 'Sprint Review at 4 PM',
        body: 'Join the #General call.',
      );
      expect(ann?.title, 'Sprint Review at 4 PM');
      expect(controller.announcements.length, 1);

      repo.simulateIncomingNotification(
        AppNotification(
          id: 'notif-1',
          recipientId: 'u-leader',
          type: NotificationType.taskAssigned,
          title: 'New Task Assigned',
          body: 'You were assigned a task',
          referenceId: task.id,
          isRead: false,
          createdAt: DateTime.now(),
        ),
      );
      expect(controller.unreadNotificationCount, 1);
      await controller.markAllNotificationsRead();
      expect(controller.unreadNotificationCount, 0);

      // Project Spaces, custom category folders, future ideas, discussions & project tasks
      final project = await controller.createProject(
        name: 'Mobile App v2',
        description: 'Next-gen roadmap and ideas',
        colorHex: 0xFF4338CA,
        createStarterFolders: true,
      );
      expect(project, isNotNull);
      expect(
        controller.foldersForProject(project!.id).any(
              (f) => f.name == 'Future Ideas',
            ),
        isTrue,
      );

      final customFolder = await controller.createProjectFolder(
        projectId: project.id,
        name: 'UI Concepts',
        description: 'Visual explorations',
        colorHex: 0xFF0D9488,
        iconKey: 'design',
      );
      expect(customFolder, isNotNull);

      final idea = await controller.createProjectItem(
        projectId: project.id,
        folderId: customFolder!.id,
        title: 'Dark mode theme',
        content: 'Support automatic dark theme on Android & iOS',
        categoryTag: 'Future Idea',
      );
      await controller.toggleProjectItemUpvote(idea!.id);
      expect(controller.projectItemById(idea.id)?.upvoterIds.length, 1);

      await controller.addProjectItemComment(
        itemId: idea.id,
        content: 'Great idea, let us schedule for sprint 3.',
      );
      expect(controller.commentsForProjectItem(idea.id).length, 1);

      final projectTask = await controller.createTask(
        title: 'Implement dark palette',
        description: 'Linked to Mobile App v2',
        assigneeId: 'u-member',
        statusId: 'st-current',
        priority: TaskPriority.medium,
        projectId: project.id,
      );
      expect(projectTask?.projectId, project.id);
      expect(controller.tasksForProject(project.id).length, 1);

      // Delivery/read receipts, delete message & OTA update detection
      final sent = await controller.sendMessage(
        channelId: dm.id,
        content: 'Read receipt check',
      );
      expect(sent?.isRead, isFalse);
      repo.switchCurrentUser('u-member');
      expect(controller.unreadMessagesForChannel(dm.id), greaterThan(0));
      await controller.markChannelMessagesRead(dm.id);
      expect(controller.unreadMessagesForChannel(dm.id), 0);
      final afterRead = controller
          .messagesForChannel(dm.id)
          .firstWhere((m) => m.id == sent!.id);
      expect(afterRead.isRead, isTrue);

      repo.switchCurrentUser('u-leader');
      await controller.deleteMessage(sent!.id);
      expect(
        controller.messagesForChannel(dm.id).any((m) => m.id == sent.id),
        isFalse,
      );

      await controller.publishAppRelease(
        versionName: '1.2.0',
        buildNumber: 99,
        releaseNotes: 'Performance improvements',
        apkBytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'TeamPulse.apk',
      );
      expect(controller.hasUpdateAvailable, isTrue);

      controller.dispose();
    });
  });

  group('TeamPulseApp Production UI', () {
    testWidgets('renders clean empty production workspace across all 5 tabs',
        (tester) async {
      final repo = _InMemoryTestRepository(initial: _buildFreshSnapshot());
      final controller = WorkspaceController(injectedRepository: repo);

      await tester.pumpWidget(TeamPulseApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('TeamPulse'), findsOneWidget);
      expect(find.text('What Everyone Is Doing'), findsOneWidget);

      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Team Tasks'), findsOneWidget);
      expect(find.text('No tasks yet'), findsOneWidget);

      await tester.tap(find.text('Projects'));
      await tester.pumpAndSettle();
      expect(find.text('Projects & Ideas'), findsOneWidget);
      expect(find.text('No project spaces yet'), findsOneWidget);

      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Team Chat'), findsOneWidget);
      expect(find.text('# General'), findsOneWidget);

      await tester.tap(find.text('Files'));
      await tester.pumpAndSettle();
      expect(find.text('Shared Files'), findsOneWidget);
      expect(find.text('No shared files yet'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('dark theme renders cleanly with dark AppPalette',
        (tester) async {
      await ThemeController.instance.setMode(ThemeMode.dark);
      final repo = _InMemoryTestRepository(initial: _buildFreshSnapshot());
      final controller = WorkspaceController(injectedRepository: repo);

      await tester.pumpWidget(TeamPulseApp(controller: controller));
      await tester.pumpAndSettle();

      final ctx = tester.element(find.text('TeamPulse'));
      expect(Theme.of(ctx).brightness, Brightness.dark);
      expect(ctx.colors.canvas, AppPalette.dark.canvas);
      expect(ctx.colors.surface, AppPalette.dark.surface);
      expect(ctx.colors.ink, AppPalette.dark.ink);

      await ThemeController.instance.setMode(ThemeMode.system);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });
  });
}
