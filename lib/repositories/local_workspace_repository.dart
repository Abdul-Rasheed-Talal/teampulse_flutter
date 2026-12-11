import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/chat_channel.dart';
import '../models/chat_message.dart';
import '../models/shared_file.dart';
import '../models/task_item.dart';
import '../models/task_status.dart';
import '../models/team_member.dart';
import 'workspace_repository.dart';

class LocalWorkspaceRepository implements WorkspaceRepository {
  LocalWorkspaceRepository([this._prefs]);

  static const _storageKey = 'teampulse_local_workspace_v1';
  static const _uuid = Uuid();

  SharedPreferences? _prefs;
  final _controller = StreamController<WorkspaceSnapshot>.broadcast(sync: true);
  final _connectionController =
      StreamController<RealtimeConnectionState>.broadcast(sync: true);
  final _typingController =
      StreamController<List<TypingIndicator>>.broadcast(sync: true);
  WorkspaceSnapshot _snapshot = WorkspaceSnapshot.empty;
  bool _initialized = false;

  @override
  bool get isLiveCloud => false;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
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
  Future<WorkspaceSnapshot> loadSnapshot() async {
    if (_initialized) {
      return _snapshot;
    }

    final prefs = await _getPrefs();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _snapshot = _decodeSnapshot(decoded);
        _initialized = true;
        _controller.add(_snapshot);
        return _snapshot;
      } catch (_) {
        // Fall through to clean seed data if stored JSON is corrupted.
      }
    }

    _snapshot = _buildSeedSnapshot();
    _initialized = true;
    await _persist();
    _connectionController.add(RealtimeConnectionState.localInstant);
    return _snapshot;
  }

  Future<void> _persist() async {
    final prefs = await _getPrefs();
    final payload = {
      'current_user_id': _snapshot.currentUserId,
      'members': _snapshot.members.map((e) => e.toMap()).toList(),
      'statuses': _snapshot.statuses.map((e) => e.toMap()).toList(),
      'tasks': _snapshot.tasks.map((e) => e.toMap()).toList(),
      'comments': _snapshot.comments.map((e) => e.toMap()).toList(),
      'channels': _snapshot.channels.map((e) => e.toMap()).toList(),
      'messages': _snapshot.messages.map((e) => e.toMap()).toList(),
      'files': _snapshot.files.map((e) => e.toMap()).toList(),
    };
    await prefs.setString(_storageKey, jsonEncode(payload));
    if (!_controller.isClosed) {
      _controller.add(_snapshot);
    }
  }

  WorkspaceSnapshot _decodeSnapshot(Map<String, dynamic> map) {
    final members = (map['members'] as List? ?? [])
        .map((e) => TeamMember.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final statuses = (map['statuses'] as List? ?? [])
        .map((e) => TaskStatus.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final tasks = (map['tasks'] as List? ?? [])
        .map((e) => TaskItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final comments = (map['comments'] as List? ?? [])
        .map((e) => TaskComment.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final channels = (map['channels'] as List? ?? [])
        .map((e) => ChatChannel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final messages = (map['messages'] as List? ?? [])
        .map((e) => ChatMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final files = (map['files'] as List? ?? [])
        .map((e) => SharedFile.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    final savedUserId = (map['current_user_id'] as String?) ?? '';
    final currentUserId = members.any((m) => m.id == savedUserId)
        ? savedUserId
        : (members.isNotEmpty ? members.first.id : '');

    return WorkspaceSnapshot(
      members: members,
      statuses: statuses,
      tasks: tasks,
      comments: comments,
      channels: channels,
      messages: messages,
      files: files,
      currentUserId: currentUserId,
    );
  }

  void _update(WorkspaceSnapshot next) {
    _snapshot = next;
  }

  @override
  Future<void> updateMyStatus({
    required PresenceStatus presence,
    required String currentActivity,
    String? currentTaskId,
    bool clearCurrentTaskId = false,
  }) async {
    final now = DateTime.now();
    final nextMembers = _snapshot.members.map((m) {
      if (m.id != _snapshot.currentUserId) return m;
      return m.copyWith(
        presence: presence,
        currentActivity: currentActivity.trim(),
        currentTaskId: currentTaskId,
        clearCurrentTaskId: clearCurrentTaskId,
        updatedAt: now,
      );
    }).toList();

    _update(
      WorkspaceSnapshot(
        members: nextMembers,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<TeamMember> addMember({
    required String fullName,
    required String email,
    required String title,
    required MemberRole role,
  }) async {
    const palette = [
      0xFF4F46E5,
      0xFF0D9488,
      0xFFD97706,
      0xFF7C3AED,
      0xFF2563EB,
      0xFF059669,
      0xFFDB2777,
    ];
    final member = TeamMember(
      id: _uuid.v4(),
      fullName: fullName.trim(),
      email: email.trim(),
      title: title.trim().isEmpty ? role.label : title.trim(),
      role: role,
      presence: PresenceStatus.online,
      currentActivity: 'Ready for new tasks',
      avatarColorHex: palette[_snapshot.members.length % palette.length],
      updatedAt: DateTime.now(),
    );

    _update(
      WorkspaceSnapshot(
        members: [..._snapshot.members, member],
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return member;
  }

  @override
  Future<void> updateMemberRole(String memberId, MemberRole role) async {
    final nextMembers = _snapshot.members.map((m) {
      if (m.id != memberId) return m;
      return m.copyWith(role: role, updatedAt: DateTime.now());
    }).toList();

    _update(
      WorkspaceSnapshot(
        members: nextMembers,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<void> switchDemoUser(String memberId) async {
    if (!_snapshot.members.any((m) => m.id == memberId)) return;
    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: memberId,
      ),
    );
    await _persist();
  }

  @override
  Future<TaskStatus> createStatus({
    required String name,
    required int colorHex,
    required String iconKey,
    required bool isCompleted,
  }) async {
    final maxOrder = _snapshot.statuses.isEmpty
        ? -1
        : _snapshot.statuses
            .map((s) => s.sortOrder)
            .reduce((a, b) => a > b ? a : b);
    final status = TaskStatus(
      id: _uuid.v4(),
      name: name.trim(),
      colorHex: colorHex,
      iconKey: iconKey,
      isCompleted: isCompleted,
      sortOrder: maxOrder + 1,
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: [..._snapshot.statuses, status],
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return status;
  }

  @override
  Future<void> updateStatus(TaskStatus status) async {
    final nextStatuses = _snapshot.statuses
        .map((s) => s.id == status.id ? status : s)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: nextStatuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<void> deleteStatus(
    String statusId, {
    required String fallbackStatusId,
  }) async {
    if (_snapshot.statuses.length <= 2) return;
    final now = DateTime.now();
    final nextTasks = _snapshot.tasks.map((t) {
      if (t.statusId != statusId) return t;
      return t.copyWith(statusId: fallbackStatusId, updatedAt: now);
    }).toList();
    final nextStatuses =
        _snapshot.statuses.where((s) => s.id != statusId).toList();

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: nextStatuses,
        tasks: nextTasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<TaskItem> createTask({
    required String title,
    required String description,
    required String assigneeId,
    required String statusId,
    required TaskPriority priority,
    DateTime? dueDate,
  }) async {
    final now = DateTime.now();
    final task = TaskItem(
      id: _uuid.v4(),
      title: title.trim(),
      description: description.trim(),
      statusId: statusId,
      assigneeId: assigneeId,
      createdById: _snapshot.currentUserId,
      priority: priority,
      dueDate: dueDate,
      createdAt: now,
      updatedAt: now,
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: [task, ..._snapshot.tasks],
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return task;
  }

  @override
  Future<void> updateTask(TaskItem task) async {
    final updated = task.copyWith(updatedAt: DateTime.now());
    final nextTasks =
        _snapshot.tasks.map((t) => t.id == task.id ? updated : t).toList();

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: nextTasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<void> updateTaskStatus(String taskId, String newStatusId) async {
    final now = DateTime.now();
    TaskItem? targetTask;
    final nextTasks = _snapshot.tasks.map((t) {
      if (t.id != taskId) return t;
      targetTask = t.copyWith(statusId: newStatusId, updatedAt: now);
      return targetTask!;
    }).toList();

    final newStatus = _snapshot.statuses
        .where((s) => s.id == newStatusId)
        .cast<TaskStatus?>()
        .firstWhere((_) => true, orElse: () => null);

    // Keep the member's live status in sync when they update their own task.
    final nextMembers = _snapshot.members.map((m) {
      if (targetTask == null || m.id != targetTask!.assigneeId) return m;
      if (newStatus != null && newStatus.isCompleted) {
        if (m.currentTaskId == taskId) {
          return m.copyWith(
            currentActivity: 'Completed "${targetTask!.title}"',
            clearCurrentTaskId: true,
            updatedAt: now,
          );
        }
      } else if (newStatus != null &&
          newStatus.name.toLowerCase().contains('current')) {
        return m.copyWith(
          presence: PresenceStatus.working,
          currentActivity: 'Working on "${targetTask!.title}"',
          currentTaskId: taskId,
          updatedAt: now,
        );
      }
      return m;
    }).toList();

    _update(
      WorkspaceSnapshot(
        members: nextMembers,
        statuses: _snapshot.statuses,
        tasks: nextTasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<void> deleteTask(String taskId) async {
    final nextTasks = _snapshot.tasks.where((t) => t.id != taskId).toList();
    final nextComments =
        _snapshot.comments.where((c) => c.taskId != taskId).toList();
    final nextMembers = _snapshot.members.map((m) {
      if (m.currentTaskId != taskId) return m;
      return m.copyWith(clearCurrentTaskId: true);
    }).toList();

    _update(
      WorkspaceSnapshot(
        members: nextMembers,
        statuses: _snapshot.statuses,
        tasks: nextTasks,
        comments: nextComments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<TaskComment> addTaskComment({
    required String taskId,
    required String content,
  }) async {
    final comment = TaskComment(
      id: _uuid.v4(),
      taskId: taskId,
      authorId: _snapshot.currentUserId,
      content: content.trim(),
      createdAt: DateTime.now(),
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: [..._snapshot.comments, comment],
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return comment;
  }

  @override
  Future<ChatChannel> openOrCreateDirectChannel(String otherMemberId) async {
    final me = _snapshot.currentUserId;
    for (final c in _snapshot.channels) {
      if (c.isDirect &&
          c.memberIds.contains(me) &&
          c.memberIds.contains(otherMemberId) &&
          c.memberIds.length == 2) {
        return c;
      }
    }

    final other = _snapshot.members.firstWhere(
      (m) => m.id == otherMemberId,
      orElse: () => _snapshot.members.first,
    );

    final channel = ChatChannel(
      id: _uuid.v4(),
      name: other.fullName,
      description: 'Direct conversation',
      type: ChannelType.direct,
      memberIds: [me, otherMemberId],
      createdAt: DateTime.now(),
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: [..._snapshot.channels, channel],
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return channel;
  }

  @override
  Future<ChatChannel> createTeamChannel({
    required String name,
    required String description,
  }) async {
    final channel = ChatChannel(
      id: _uuid.v4(),
      name: name.trim(),
      description: description.trim(),
      type: ChannelType.team,
      memberIds: const [],
      createdAt: DateTime.now(),
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: [..._snapshot.channels, channel],
        messages: _snapshot.messages,
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return channel;
  }

  @override
  Future<ChatMessage> sendMessage({
    required String channelId,
    required String content,
    SharedFile? attachment,
  }) async {
    final message = ChatMessage(
      id: _uuid.v4(),
      channelId: channelId,
      senderId: _snapshot.currentUserId,
      content: content.trim(),
      messageType: attachment != null ? 'file' : 'text',
      attachmentFileId: attachment?.id,
      createdAt: DateTime.now(),
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: [..._snapshot.messages, message],
        files: _snapshot.files,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return message;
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
    final now = DateTime.now();
    // Keep base64 payload bounded for SharedPreferences safety (~1.5 MB).
    final base64Audio =
        bytes.isNotEmpty && bytes.length <= 1500000 ? base64Encode(bytes) : null;

    final audioFile = SharedFile(
      id: _uuid.v4(),
      name: fileName,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      localPath: localPath,
      base64Audio: base64Audio,
      uploadedById: _snapshot.currentUserId,
      channelId: channelId,
      createdAt: now,
    );

    final message = ChatMessage(
      id: _uuid.v4(),
      channelId: channelId,
      senderId: _snapshot.currentUserId,
      content: '',
      messageType: 'voice',
      voiceDurationSeconds: durationSeconds,
      attachmentFileId: audioFile.id,
      createdAt: now,
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: [..._snapshot.messages, message],
        files: [audioFile, ..._snapshot.files],
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return message;
  }

  @override
  Future<void> sendTypingSignal({
    required String channelId,
    required bool isTyping,
    bool isRecording = false,
  }) async {
    // Local single-device mode has no remote peers to notify.
  }

  @override
  Future<SharedFile> uploadFile({
    required String name,
    required Uint8List bytes,
    required String mimeType,
    String? localPath,
    String? channelId,
    String? taskId,
  }) async {
    String? textPreview;
    if (mimeType.startsWith('text/') ||
        mimeType == 'application/json' ||
        name.endsWith('.md') ||
        name.endsWith('.txt') ||
        name.endsWith('.csv')) {
      try {
        final decoded = utf8.decode(bytes, allowMalformed: true);
        textPreview =
            decoded.length > 4000 ? decoded.substring(0, 4000) : decoded;
      } catch (_) {}
    }

    final file = SharedFile(
      id: _uuid.v4(),
      name: name,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      localPath: localPath,
      textPreview: textPreview,
      uploadedById: _snapshot.currentUserId,
      channelId: channelId,
      taskId: taskId,
      createdAt: DateTime.now(),
    );

    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: [file, ..._snapshot.files],
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
    return file;
  }

  @override
  Future<void> deleteFile(String fileId) async {
    final nextFiles = _snapshot.files.where((f) => f.id != fileId).toList();
    _update(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: nextFiles,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _persist();
  }

  @override
  Future<void> resetDemoData() async {
    _snapshot = _buildSeedSnapshot();
    await _persist();
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
    await _connectionController.close();
    await _typingController.close();
  }

  WorkspaceSnapshot _buildSeedSnapshot() {
    final now = DateTime.now();

    const statusTodoId = 'status-todo';
    const statusCurrentId = 'status-current';
    const statusReviewId = 'status-review';
    const statusBlockedId = 'status-blocked';
    const statusDoneId = 'status-done';

    final statuses = [
      const TaskStatus(
        id: statusTodoId,
        name: 'To Do',
        colorHex: 0xFF64748B,
        iconKey: 'circle',
        isCompleted: false,
        sortOrder: 0,
      ),
      const TaskStatus(
        id: statusCurrentId,
        name: 'Current',
        colorHex: 0xFF2563EB,
        iconKey: 'play',
        isCompleted: false,
        sortOrder: 1,
      ),
      const TaskStatus(
        id: statusReviewId,
        name: 'In Review',
        colorHex: 0xFFD97706,
        iconKey: 'eye',
        isCompleted: false,
        sortOrder: 2,
      ),
      const TaskStatus(
        id: statusBlockedId,
        name: 'Blocked',
        colorHex: 0xFFDC2626,
        iconKey: 'block',
        isCompleted: false,
        sortOrder: 3,
      ),
      const TaskStatus(
        id: statusDoneId,
        name: 'Done (Successful)',
        colorHex: 0xFF059669,
        iconKey: 'check',
        isCompleted: true,
        sortOrder: 4,
      ),
    ];

    const leaderId = 'member-aisha';
    const memberOmarId = 'member-omar';
    const memberMayaId = 'member-maya';
    const memberDanielId = 'member-daniel';

    const task1Id = 'task-1';
    const task2Id = 'task-2';
    const task3Id = 'task-3';
    const task4Id = 'task-4';
    const task5Id = 'task-5';

    final members = [
      TeamMember(
        id: leaderId,
        fullName: 'Aisha Khan',
        email: 'aisha@teampulse.app',
        title: 'Team Lead',
        role: MemberRole.leader,
        presence: PresenceStatus.working,
        currentActivity: 'Coordinating sprint release & reviewing tasks',
        currentTaskId: task4Id,
        avatarColorHex: 0xFF4F46E5,
        updatedAt: now.subtract(const Duration(minutes: 4)),
      ),
      TeamMember(
        id: memberOmarId,
        fullName: 'Omar Farooq',
        email: 'omar@teampulse.app',
        title: 'Mobile Engineer',
        role: MemberRole.member,
        presence: PresenceStatus.working,
        currentActivity: 'Implementing chat file uploads & previews',
        currentTaskId: task1Id,
        avatarColorHex: 0xFF0D9488,
        updatedAt: now.subtract(const Duration(minutes: 8)),
      ),
      TeamMember(
        id: memberMayaId,
        fullName: 'Maya Lin',
        email: 'maya@teampulse.app',
        title: 'Product Designer',
        role: MemberRole.member,
        presence: PresenceStatus.inMeeting,
        currentActivity: 'Reviewing onboarding flow with client',
        currentTaskId: task2Id,
        avatarColorHex: 0xFF7C3AED,
        updatedAt: now.subtract(const Duration(minutes: 15)),
      ),
      TeamMember(
        id: memberDanielId,
        fullName: 'Daniel Brooks',
        email: 'daniel@teampulse.app',
        title: 'QA & Backend',
        role: MemberRole.member,
        presence: PresenceStatus.online,
        currentActivity: 'Testing Supabase realtime sync & permissions',
        currentTaskId: task3Id,
        avatarColorHex: 0xFFD97706,
        updatedAt: now.subtract(const Duration(minutes: 2)),
      ),
    ];

    final tasks = [
      TaskItem(
        id: task1Id,
        title: 'Finalize team chat file attachment flow',
        description:
            'Allow members to pick PDFs, images, and docs directly from chat and see inline previews.',
        statusId: statusCurrentId,
        assigneeId: memberOmarId,
        createdById: leaderId,
        priority: TaskPriority.high,
        dueDate: now.add(const Duration(days: 1)),
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(minutes: 25)),
      ),
      TaskItem(
        id: task2Id,
        title: 'Prepare clean mobile dashboard icons & spacing',
        description:
            'Standardize card padding, typography hierarchy, and status badge colors across all screens.',
        statusId: statusReviewId,
        assigneeId: memberMayaId,
        createdById: leaderId,
        priority: TaskPriority.medium,
        dueDate: now.add(const Duration(days: 2)),
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(hours: 2)),
      ),
      TaskItem(
        id: task3Id,
        title: 'Verify Supabase row-level security policies',
        description:
            'Test leader task assignment permissions and member status updates on staging database.',
        statusId: statusCurrentId,
        assigneeId: memberDanielId,
        createdById: leaderId,
        priority: TaskPriority.urgent,
        dueDate: now,
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(minutes: 40)),
      ),
      TaskItem(
        id: task4Id,
        title: 'Weekly sprint planning & workload balance',
        description:
            'Check team status board, clear blockers, and assign next week priorities.',
        statusId: statusTodoId,
        assigneeId: leaderId,
        createdById: leaderId,
        priority: TaskPriority.medium,
        dueDate: now.add(const Duration(days: 3)),
        createdAt: now.subtract(const Duration(hours: 10)),
        updatedAt: now.subtract(const Duration(hours: 6)),
      ),
      TaskItem(
        id: task5Id,
        title: 'Set up shared team folder structure',
        description:
            'Create default categories for design specs, sprint notes, and QA checklists.',
        statusId: statusDoneId,
        assigneeId: memberOmarId,
        createdById: leaderId,
        priority: TaskPriority.low,
        dueDate: now.subtract(const Duration(days: 1)),
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(hours: 18)),
      ),
    ];

    final comments = [
      TaskComment(
        id: 'comment-1',
        taskId: task1Id,
        authorId: memberOmarId,
        content:
            'File picker and preview sheet are working cleanly. Switching to Done (Successful) once QA signs off.',
        createdAt: now.subtract(const Duration(minutes: 30)),
      ),
      TaskComment(
        id: 'comment-2',
        taskId: task1Id,
        authorId: leaderId,
        content: 'Looks great Omar! Please share the test build in #General.',
        createdAt: now.subtract(const Duration(minutes: 12)),
      ),
    ];

    const generalChannelId = 'channel-general';
    const dmAishaOmarId = 'channel-dm-aisha-omar';

    final channels = [
      ChatChannel(
        id: generalChannelId,
        name: 'General',
        description: 'Team updates, file sharing, and daily check-ins',
        type: ChannelType.team,
        memberIds: const [],
        createdAt: now.subtract(const Duration(days: 14)),
      ),
      ChatChannel(
        id: dmAishaOmarId,
        name: 'Omar Farooq',
        description: 'Direct conversation',
        type: ChannelType.direct,
        memberIds: const [leaderId, memberOmarId],
        createdAt: now.subtract(const Duration(days: 4)),
      ),
    ];

    const file1Id = 'file-sprint-plan';
    const file2Id = 'file-qa-checklist';

    final files = [
      SharedFile(
        id: file1Id,
        name: 'Sprint_12_Release_Notes.md',
        mimeType: 'text/markdown',
        sizeBytes: 1840,
        textPreview:
            '# Sprint 12 Release Notes\n\n- Live team status board with active task visibility\n- Custom task statuses (To Do, Current, In Review, Blocked, Done (Successful), + any custom status)\n- Real-time team chat & 1-on-1 direct messages\n- Shared files hub with instant upload & attachment support\n',
        uploadedById: leaderId,
        channelId: generalChannelId,
        taskId: task4Id,
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      SharedFile(
        id: file2Id,
        name: 'QA_Verification_Checklist.txt',
        mimeType: 'text/plain',
        sizeBytes: 960,
        textPreview:
            'QA Verification Checklist\n-------------------------\n[x] Leader assigns task to member\n[x] Member updates status from Current -> Done (Successful)\n[x] Custom status creation works\n[x] Chat message + file sharing sync\n[ ] Final mobile device smoke test\n',
        uploadedById: memberDanielId,
        channelId: generalChannelId,
        taskId: task3Id,
        createdAt: now.subtract(const Duration(hours: 1, minutes: 30)),
      ),
    ];

    final messages = [
      ChatMessage(
        id: 'msg-1',
        channelId: generalChannelId,
        senderId: leaderId,
        content:
            'Morning team! I uploaded the Sprint 12 notes here. Please keep your live status updated so everyone knows what we are working on.',
        attachmentFileId: file1Id,
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      ChatMessage(
        id: 'msg-2',
        channelId: generalChannelId,
        senderId: memberMayaId,
        content:
            'Design review finishes in 15 mins — the updated spacing task is already in "In Review".',
        createdAt: now.subtract(const Duration(hours: 2, minutes: 10)),
      ),
      ChatMessage(
        id: 'msg-3',
        channelId: generalChannelId,
        senderId: memberDanielId,
        content:
            'Uploaded the QA verification checklist for everyone to check.',
        attachmentFileId: file2Id,
        createdAt: now.subtract(const Duration(hours: 1, minutes: 28)),
      ),
      ChatMessage(
        id: 'msg-4',
        channelId: dmAishaOmarId,
        senderId: memberOmarId,
        content:
            'Hey Aisha, almost done with the chat file attachment task. I will switch it from Current to Done (Successful) right after Daniel checks it.',
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
    ];

    return WorkspaceSnapshot(
      members: members,
      statuses: statuses,
      tasks: tasks,
      comments: comments,
      channels: channels,
      messages: messages,
      files: files,
      currentUserId: leaderId,
    );
  }
}
