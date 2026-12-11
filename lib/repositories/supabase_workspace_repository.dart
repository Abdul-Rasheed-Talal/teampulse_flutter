import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/formatters.dart';
import '../models/announcement.dart';
import '../models/app_notification.dart';
import '../models/chat_channel.dart';
import '../models/chat_message.dart';
import '../models/project_space.dart';
import '../models/shared_file.dart';
import '../models/task_item.dart';
import '../models/task_status.dart';
import '../models/team_member.dart';
import 'workspace_repository.dart';

/// Production Supabase workspace repository using persistent WebSockets
/// (Supabase Realtime Broadcast + Postgres Changes) for zero-delay chat,
/// voice notes, typing indicators, live member status, announcements,
/// task sync, and instant push/popup notifications.
class SupabaseWorkspaceRepository implements WorkspaceRepository {
  SupabaseWorkspaceRepository(this._client);

  final SupabaseClient _client;
  static const _uuid = Uuid();
  static const _bucket = 'team-files';

  final _controller = StreamController<WorkspaceSnapshot>.broadcast(sync: true);
  final _connectionController =
      StreamController<RealtimeConnectionState>.broadcast(sync: true);
  final _typingController =
      StreamController<List<TypingIndicator>>.broadcast(sync: true);
  final _incomingNotificationController =
      StreamController<AppNotification>.broadcast(sync: true);

  RealtimeChannel? _realtimeChannel;
  WorkspaceSnapshot _snapshot = WorkspaceSnapshot.empty;
  Timer? _debounceRefresh;
  Timer? _typingCleanupTimer;
  final Map<String, TypingIndicator> _activeTypers = {};
  final Set<String> _deliveredNotificationIds = {};

  String get _uid => _client.auth.currentUser?.id ?? '';

  String get _myDisplayName {
    final me = _snapshot.members.where((m) => m.id == _uid).firstOrNull;
    return me?.fullName ?? 'Teammate';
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
    _emitConnection(RealtimeConnectionState.connecting);
    await _ensureCurrentProfileExists();
    await _ensureWorkspaceDefaults();
    await _refresh();
    // Mark already-existing notifications as delivered so historical alerts
    // do not fire popups on app startup.
    for (final n in _snapshot.notifications) {
      _deliveredNotificationIds.add(n.id);
    }
    _subscribeRealtimeWebSocket();
    return _snapshot;
  }

  @override
  Future<void> refresh() => _refresh();

  void _emitConnection(RealtimeConnectionState state) {
    if (!_connectionController.isClosed) {
      _connectionController.add(state);
    }
  }

  void _emitSnapshot(WorkspaceSnapshot next) {
    _snapshot = next;
    if (!_controller.isClosed) {
      _controller.add(_snapshot);
    }
  }

  void _emitTyping() {
    final now = DateTime.now();
    _activeTypers.removeWhere(
      (_, v) => now.difference(v.updatedAt).inSeconds > 5,
    );
    if (!_typingController.isClosed) {
      _typingController.add(_activeTypers.values.toList());
    }
  }

  void _receiveNotification(AppNotification notification) {
    if (notification.recipientId != _uid) return;
    if (_deliveredNotificationIds.contains(notification.id)) return;
    _deliveredNotificationIds.add(notification.id);

    final exists = _snapshot.notifications.any((n) => n.id == notification.id);
    if (!exists) {
      _emitSnapshot(
        WorkspaceSnapshot(
          members: _snapshot.members,
          statuses: _snapshot.statuses,
          tasks: _snapshot.tasks,
          comments: _snapshot.comments,
          channels: _snapshot.channels,
          messages: _snapshot.messages,
          files: _snapshot.files,
          announcements: _snapshot.announcements,
          notifications: [notification, ..._snapshot.notifications],
          projects: _snapshot.projects,
          projectFolders: _snapshot.projectFolders,
          projectItems: _snapshot.projectItems,
          projectItemComments: _snapshot.projectItemComments,
          currentUserId: _snapshot.currentUserId,
        ),
      );
    }

    if (!_incomingNotificationController.isClosed) {
      _incomingNotificationController.add(notification);
    }
  }

  Future<void> _notifyRecipients({
    required Iterable<String> recipientIds,
    required NotificationType type,
    required String title,
    required String body,
    String? referenceId,
  }) async {
    final uniqueTargets =
        recipientIds.where((id) => id.isNotEmpty && id != _uid).toSet();
    if (uniqueTargets.isEmpty) return;

    final now = DateTime.now();
    final rows = <Map<String, dynamic>>[];

    for (final recipientId in uniqueTargets) {
      final n = AppNotification(
        id: _uuid.v4(),
        recipientId: recipientId,
        actorId: _uid,
        type: type,
        title: title,
        body: body,
        referenceId: referenceId,
        isRead: false,
        createdAt: now,
      );
      final map = n.toMap();
      rows.add(map);

      // Instant WebSocket broadcast so online recipients see the popup & OS
      // push notification in <50ms without waiting for DB replication.
      unawaited(
        _realtimeChannel?.sendBroadcastMessage(
          event: 'new_notification',
          payload: map,
        ),
      );
    }

    try {
      await _client.from('notifications').insert(rows);
    } catch (_) {
      // Do not fail primary user action if notification persistence errors.
    }
  }

  Future<void> _ensureCurrentProfileExists() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final existing = await _client
        .from('profiles')
        .select('id')
        .eq('id', user.id)
        .maybeSingle();

    if (existing != null) return;

    final allProfiles = await _client.from('profiles').select('id').limit(1);
    final isFirst = (allProfiles as List).isEmpty;
    final meta = user.userMetadata ?? {};
    final fullName = (meta['full_name'] as String?)?.trim().isNotEmpty == true
        ? (meta['full_name'] as String).trim()
        : (user.email?.split('@').first ?? 'Team Member');
    final role = isFirst
        ? 'leader'
        : ((meta['role'] as String?) == 'leader' ? 'leader' : 'member');
    final title = (meta['title'] as String?)?.trim().isNotEmpty == true
        ? (meta['title'] as String).trim()
        : (role == 'leader' ? 'Team Leader' : 'Team Member');

    const palette = [
      0xFF4338CA,
      0xFF0D9488,
      0xFF7C3AED,
      0xFFD97706,
      0xFF2563EB,
      0xFF059669,
      0xFFDB2777,
    ];
    final colorHex = palette[user.id.hashCode.abs() % palette.length];

    await _client.from('profiles').upsert({
      'id': user.id,
      'full_name': fullName,
      'email': user.email ?? '',
      'title': title,
      'role': role,
      'presence': 'online',
      'current_activity': '',
      'avatar_color_hex': colorHex,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _ensureWorkspaceDefaults() async {
    final existingStatuses =
        await _client.from('task_statuses').select('id').limit(1);
    if ((existingStatuses as List).isEmpty) {
      await _client.from('task_statuses').insert([
        {
          'name': 'To Do',
          'color_hex': 0xFF64748B,
          'icon_key': 'circle',
          'is_completed': false,
          'sort_order': 0,
        },
        {
          'name': 'Current',
          'color_hex': 0xFF2563EB,
          'icon_key': 'play',
          'is_completed': false,
          'sort_order': 1,
        },
        {
          'name': 'In Review',
          'color_hex': 0xFFD97706,
          'icon_key': 'eye',
          'is_completed': false,
          'sort_order': 2,
        },
        {
          'name': 'Blocked',
          'color_hex': 0xFFDC2626,
          'icon_key': 'block',
          'is_completed': false,
          'sort_order': 3,
        },
        {
          'name': 'Done (Successful)',
          'color_hex': 0xFF059669,
          'icon_key': 'check',
          'is_completed': true,
          'sort_order': 4,
        },
      ]);
    }

    final existingChannels = await _client
        .from('channels')
        .select('id')
        .eq('type', 'team')
        .limit(1);
    if ((existingChannels as List).isEmpty) {
      await _client.from('channels').insert({
        'name': 'General',
        'description': 'Team updates, announcements, and file sharing',
        'type': 'team',
        'member_ids': <String>[],
      });
    }
  }

  void _subscribeRealtimeWebSocket() {
    if (_realtimeChannel != null) return;

    final channel = _client.channel(
      'teampulse-live-ws',
      opts: const RealtimeChannelConfig(self: false),
    );

    // 1. Instant WebSocket Broadcast: incoming chat message (text / file / voice)
    channel.onBroadcast(
      event: 'new_message',
      callback: (payload) {
        try {
          if (payload['file'] is Map) {
            final file = SharedFile.fromMap(
              Map<String, dynamic>.from(payload['file'] as Map),
            );
            _upsertFileInMemory(file);
          }
          if (payload['message'] is Map) {
            final msg = ChatMessage.fromMap(
              Map<String, dynamic>.from(payload['message'] as Map),
            );
            _upsertMessageInMemory(msg);
            _activeTypers.remove('${msg.channelId}:${msg.senderId}');
            _emitTyping();
          }
        } catch (_) {}
      },
    );

    // 2. Instant WebSocket Broadcast: incoming push/popup notifications
    channel.onBroadcast(
      event: 'new_notification',
      callback: (payload) {
        try {
          final n = AppNotification.fromMap(Map<String, dynamic>.from(payload));
          _receiveNotification(n);
        } catch (_) {}
      },
    );

    // 3. Instant WebSocket Broadcast: live typing & voice recording indicators
    channel.onBroadcast(
      event: 'typing',
      callback: (payload) {
        final channelId = payload['channel_id'] as String?;
        final memberId = payload['member_id'] as String?;
        final isTyping = (payload['is_typing'] as bool?) ?? false;
        final isRecording = (payload['is_recording'] as bool?) ?? false;
        if (channelId == null || memberId == null || memberId == _uid) return;

        final key = '$channelId:$memberId';
        if (isTyping || isRecording) {
          _activeTypers[key] = TypingIndicator(
            channelId: channelId,
            memberId: memberId,
            isRecording: isRecording,
            updatedAt: DateTime.now(),
          );
        } else {
          _activeTypers.remove(key);
        }
        _emitTyping();
      },
    );

    // 4. Direct incremental Postgres WebSocket patches
    channel.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'notifications',
      callback: (payload) {
        try {
          final n = AppNotification.fromMap(
            Map<String, dynamic>.from(payload.newRecord),
          );
          _receiveNotification(n);
        } catch (_) {
          _scheduleRefresh();
        }
      },
    );

    channel.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'shared_files',
      callback: (payload) {
        try {
          final file = SharedFile.fromMap(
            Map<String, dynamic>.from(payload.newRecord),
          );
          _upsertFileInMemory(file);
        } catch (_) {
          _scheduleRefresh();
        }
      },
    );

    channel.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'messages',
      callback: (payload) {
        try {
          final msg = ChatMessage.fromMap(
            Map<String, dynamic>.from(payload.newRecord),
          );
          _upsertMessageInMemory(msg);
        } catch (_) {
          _scheduleRefresh();
        }
      },
    );

    channel.onPostgresChanges(
      event: PostgresChangeEvent.delete,
      schema: 'public',
      table: 'shared_files',
      callback: (_) => _scheduleRefresh(),
    );

    // 5. Live sync for tasks, statuses, comments, channels, announcements, profiles
    const syncedTables = [
      'profiles',
      'task_statuses',
      'tasks',
      'task_comments',
      'channels',
      'announcements',
      'projects',
      'project_folders',
      'project_items',
      'project_item_comments',
    ];
    for (final table in syncedTables) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => _scheduleRefresh(),
      );
    }

    channel.subscribe((status, _) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        _emitConnection(RealtimeConnectionState.connected);
      } else if (status == RealtimeSubscribeStatus.closed ||
          status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut) {
        _emitConnection(RealtimeConnectionState.disconnected);
      }
    });

    _realtimeChannel = channel;
    _typingCleanupTimer?.cancel();
    _typingCleanupTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) {
        if (_activeTypers.isNotEmpty) _emitTyping();
      },
    );
  }

  void _upsertFileInMemory(SharedFile file) {
    final exists = _snapshot.files.any((f) => f.id == file.id);
    if (exists) return;
    _emitSnapshot(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: [file, ..._snapshot.files],
        announcements: _snapshot.announcements,
        notifications: _snapshot.notifications,
        projects: _snapshot.projects,
        projectFolders: _snapshot.projectFolders,
        projectItems: _snapshot.projectItems,
        projectItemComments: _snapshot.projectItemComments,
        currentUserId: _snapshot.currentUserId,
      ),
    );
  }

  void _upsertMessageInMemory(ChatMessage message) {
    final exists = _snapshot.messages.any((m) => m.id == message.id);
    if (exists) return;
    final nextMessages = [..._snapshot.messages, message]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _emitSnapshot(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: nextMessages,
        files: _snapshot.files,
        announcements: _snapshot.announcements,
        notifications: _snapshot.notifications,
        projects: _snapshot.projects,
        projectFolders: _snapshot.projectFolders,
        projectItems: _snapshot.projectItems,
        projectItemComments: _snapshot.projectItemComments,
        currentUserId: _snapshot.currentUserId,
      ),
    );
  }

  void _scheduleRefresh() {
    _debounceRefresh?.cancel();
    _debounceRefresh = Timer(const Duration(milliseconds: 120), () {
      _refresh();
    });
  }

  Future<List<dynamic>> _safeSelect(Future<dynamic> query) async {
    try {
      final res = await query;
      return res as List<dynamic>;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _refresh() async {
    final results = await Future.wait([
      _client.from('profiles').select().order('full_name'),
      _client.from('task_statuses').select().order('sort_order'),
      _client.from('tasks').select().order('updated_at', ascending: false),
      _client.from('task_comments').select().order('created_at'),
      _client.from('channels').select().order('created_at'),
      _client.from('messages').select().order('created_at'),
      _client
          .from('shared_files')
          .select()
          .order('created_at', ascending: false),
      _safeSelect(
        _client
            .from('announcements')
            .select()
            .order('created_at', ascending: false),
      ),
      _safeSelect(
        _client
            .from('notifications')
            .select()
            .eq('recipient_id', _uid)
            .order('created_at', ascending: false)
            .limit(60),
      ),
      _safeSelect(
        _client
            .from('projects')
            .select()
            .order('updated_at', ascending: false),
      ),
      _safeSelect(
        _client.from('project_folders').select().order('created_at'),
      ),
      _safeSelect(
        _client
            .from('project_items')
            .select()
            .order('updated_at', ascending: false),
      ),
      _safeSelect(
        _client.from('project_item_comments').select().order('created_at'),
      ),
    ]);

    final members = results[0]
        .map((e) => TeamMember.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final statuses = results[1]
        .map((e) => TaskStatus.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final tasks = results[2]
        .map((e) => TaskItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final comments = results[3]
        .map((e) => TaskComment.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final channels = results[4]
        .map((e) => ChatChannel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final messages = results[5]
        .map((e) => ChatMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final files = results[6]
        .map((e) => SharedFile.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final announcements = results[7]
        .map(
          (e) => TeamAnnouncement.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    final notifications = results[8]
        .map(
          (e) => AppNotification.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    final projects = results[9]
        .map((e) => ProjectSpace.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final projectFolders = results[10]
        .map((e) => ProjectFolder.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final projectItems = results[11]
        .map((e) => ProjectItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final projectItemComments = results[12]
        .map(
          (e) =>
              ProjectItemComment.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();

    _emitSnapshot(
      WorkspaceSnapshot(
        members: members,
        statuses: statuses,
        tasks: tasks,
        comments: comments,
        channels: channels,
        messages: messages,
        files: files,
        announcements: announcements,
        notifications: notifications,
        projects: projects,
        projectFolders: projectFolders,
        projectItems: projectItems,
        projectItemComments: projectItemComments,
        currentUserId: _uid,
      ),
    );
  }

  @override
  Future<void> updateMyProfile({
    required String fullName,
    required String title,
  }) async {
    await _client.from('profiles').update({
      'full_name': fullName.trim(),
      'title': title.trim(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', _uid);
    await _refresh();
  }

  @override
  Future<void> updateMyStatus({
    required PresenceStatus presence,
    required String currentActivity,
    String? currentTaskId,
    bool clearCurrentTaskId = false,
  }) async {
    final updateMap = <String, dynamic>{
      'presence': presence.name,
      'current_activity': currentActivity.trim(),
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (clearCurrentTaskId) {
      updateMap['current_task_id'] = null;
    } else if (currentTaskId != null) {
      updateMap['current_task_id'] = currentTaskId;
    }

    await _client.from('profiles').update(updateMap).eq('id', _uid);
    await _refresh();
  }

  @override
  Future<void> updateMemberRole(String memberId, MemberRole role) async {
    await _client.from('profiles').update({
      'role': role.name,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', memberId);
    await _refresh();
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

    final row = await _client
        .from('task_statuses')
        .insert({
          'name': name.trim(),
          'color_hex': colorHex,
          'icon_key': iconKey,
          'is_completed': isCompleted,
          'sort_order': maxOrder + 1,
        })
        .select()
        .single();

    await _refresh();
    return TaskStatus.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> updateStatus(TaskStatus status) async {
    await _client.from('task_statuses').update({
      'name': status.name,
      'color_hex': status.colorHex,
      'icon_key': status.iconKey,
      'is_completed': status.isCompleted,
      'sort_order': status.sortOrder,
    }).eq('id', status.id);
    await _refresh();
  }

  @override
  Future<void> deleteStatus(
    String statusId, {
    required String fallbackStatusId,
  }) async {
    await _client.from('tasks').update({
      'status_id': fallbackStatusId,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('status_id', statusId);
    await _client.from('task_statuses').delete().eq('id', statusId);
    await _refresh();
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
    final now = DateTime.now().toIso8601String();
    final row = await _client
        .from('tasks')
        .insert({
          'title': title.trim(),
          'description': description.trim(),
          'assignee_id': assigneeId,
          'created_by_id': _uid,
          'status_id': statusId,
          'priority': priority.name,
          'project_id': ?projectId,
          'due_date': dueDate?.toIso8601String(),
          'created_at': now,
          'updated_at': now,
        })
        .select()
        .single();

    final created = TaskItem.fromMap(Map<String, dynamic>.from(row));

    unawaited(
      _notifyRecipients(
        recipientIds: [assigneeId],
        type: NotificationType.taskAssigned,
        title: 'New Task Assigned',
        body: '$_myDisplayName assigned you "${created.title}"',
        referenceId: created.id,
      ),
    );

    await _refresh();
    return created;
  }

  @override
  Future<void> updateTask(TaskItem task) async {
    final previous = _snapshot.tasks.where((t) => t.id == task.id).firstOrNull;
    await _client.from('tasks').update({
      'title': task.title.trim(),
      'description': task.description.trim(),
      'status_id': task.statusId,
      'assignee_id': task.assigneeId,
      'priority': task.priority.name,
      'project_id': task.projectId,
      'due_date': task.dueDate?.toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', task.id);

    if (previous != null && previous.assigneeId != task.assigneeId) {
      unawaited(
        _notifyRecipients(
          recipientIds: [task.assigneeId],
          type: NotificationType.taskAssigned,
          title: 'Task Assigned to You',
          body: '$_myDisplayName assigned you "${task.title}"',
          referenceId: task.id,
        ),
      );
    }

    await _refresh();
  }

  @override
  Future<void> updateTaskStatus(String taskId, String newStatusId) async {
    final now = DateTime.now().toIso8601String();
    await _client.from('tasks').update({
      'status_id': newStatusId,
      'updated_at': now,
    }).eq('id', taskId);

    final task = _snapshot.tasks.where((t) => t.id == taskId).firstOrNull;
    final status =
        _snapshot.statuses.where((s) => s.id == newStatusId).firstOrNull;
    if (task != null && status != null) {
      if (task.assigneeId == _uid) {
        if (status.isCompleted) {
          await _client.from('profiles').update({
            'current_activity': 'Completed "${task.title}"',
            'current_task_id': null,
            'updated_at': now,
          }).eq('id', _uid);
        } else if (status.name.toLowerCase().contains('current')) {
          await _client.from('profiles').update({
            'presence': PresenceStatus.working.name,
            'current_activity': 'Working on "${task.title}"',
            'current_task_id': taskId,
            'updated_at': now,
          }).eq('id', _uid);
        }
      }

      // Notify creator, assignee, and team leaders of the status change
      final leaderIds =
          _snapshot.members.where((m) => m.isLeader).map((m) => m.id);
      unawaited(
        _notifyRecipients(
          recipientIds: [task.createdById, task.assigneeId, ...leaderIds],
          type: NotificationType.taskStatus,
          title: 'Task Status: ${status.name}',
          body: '$_myDisplayName updated "${task.title}" to ${status.name}',
          referenceId: task.id,
        ),
      );
    }

    await _refresh();
  }

  @override
  Future<void> deleteTask(String taskId) async {
    await _client.from('tasks').delete().eq('id', taskId);
    await _refresh();
  }

  @override
  Future<TaskComment> addTaskComment({
    required String taskId,
    required String content,
  }) async {
    final row = await _client
        .from('task_comments')
        .insert({
          'task_id': taskId,
          'author_id': _uid,
          'content': content.trim(),
        })
        .select()
        .single();

    final task = _snapshot.tasks.where((t) => t.id == taskId).firstOrNull;
    if (task != null) {
      unawaited(
        _notifyRecipients(
          recipientIds: [task.assigneeId, task.createdById],
          type: NotificationType.taskComment,
          title: 'Comment on "${task.title}"',
          body: '$_myDisplayName: ${content.trim()}',
          referenceId: task.id,
        ),
      );
    }

    await _refresh();
    return TaskComment.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<TeamAnnouncement> createAnnouncement({
    required String title,
    required String body,
  }) async {
    final row = await _client
        .from('announcements')
        .insert({
          'title': title.trim(),
          'body': body.trim(),
          'created_by_id': _uid,
          'is_pinned': true,
        })
        .select()
        .single();

    final announcement =
        TeamAnnouncement.fromMap(Map<String, dynamic>.from(row));

    unawaited(
      _notifyRecipients(
        recipientIds: _snapshot.members.map((m) => m.id),
        type: NotificationType.announcement,
        title: 'Announcement: ${announcement.title}',
        body: '${announcement.body} — $_myDisplayName',
        referenceId: announcement.id,
      ),
    );

    await _refresh();
    return announcement;
  }

  @override
  Future<void> deleteAnnouncement(String announcementId) async {
    await _client.from('announcements').delete().eq('id', announcementId);
    await _refresh();
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    final next = _snapshot.notifications
        .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
        .toList();
    _emitSnapshot(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        announcements: _snapshot.announcements,
        notifications: next,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _client
        .from('notifications')
        .update({'is_read': true}).eq('id', notificationId);
  }

  @override
  Future<void> markAllNotificationsRead() async {
    final next =
        _snapshot.notifications.map((n) => n.copyWith(isRead: true)).toList();
    _emitSnapshot(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        announcements: _snapshot.announcements,
        notifications: next,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('recipient_id', _uid)
        .eq('is_read', false);
  }

  @override
  Future<void> clearReadNotifications() async {
    final next = _snapshot.notifications.where((n) => !n.isRead).toList();
    _emitSnapshot(
      WorkspaceSnapshot(
        members: _snapshot.members,
        statuses: _snapshot.statuses,
        tasks: _snapshot.tasks,
        comments: _snapshot.comments,
        channels: _snapshot.channels,
        messages: _snapshot.messages,
        files: _snapshot.files,
        announcements: _snapshot.announcements,
        notifications: next,
        currentUserId: _snapshot.currentUserId,
      ),
    );
    await _client
        .from('notifications')
        .delete()
        .eq('recipient_id', _uid)
        .eq('is_read', true);
  }

  @override
  Future<ProjectSpace> createProject({
    required String name,
    required String description,
    required int colorHex,
    bool createStarterFolders = true,
  }) async {
    final now = DateTime.now().toIso8601String();
    final row = await _client
        .from('projects')
        .insert({
          'name': name.trim(),
          'description': description.trim(),
          'color_hex': colorHex,
          'created_by_id': _uid,
          'created_at': now,
          'updated_at': now,
        })
        .select()
        .single();

    final project = ProjectSpace.fromMap(Map<String, dynamic>.from(row));

    if (createStarterFolders) {
      await _client.from('project_folders').insert([
        {
          'project_id': project.id,
          'name': 'Future Ideas',
          'description': 'Upcoming features, brainstorms, and concepts',
          'color_hex': 0xFFD97706,
          'icon_key': 'lightbulb',
          'created_by_id': _uid,
        },
        {
          'project_id': project.id,
          'name': 'Discussions',
          'description': 'Architecture, planning, and team discussions',
          'color_hex': 0xFF4338CA,
          'icon_key': 'forum',
          'created_by_id': _uid,
        },
      ]);
    }

    unawaited(
      _notifyRecipients(
        recipientIds: _snapshot.members.map((m) => m.id),
        type: NotificationType.projectUpdate,
        title: 'New Project Space: ${project.name}',
        body: '$_myDisplayName created project "${project.name}"',
        referenceId: project.id,
      ),
    );

    await _refresh();
    return project;
  }

  @override
  Future<void> deleteProject(String projectId) async {
    await _client.from('projects').delete().eq('id', projectId);
    await _refresh();
  }

  @override
  Future<ProjectFolder> createProjectFolder({
    required String projectId,
    required String name,
    required String description,
    required int colorHex,
    required String iconKey,
  }) async {
    final row = await _client
        .from('project_folders')
        .insert({
          'project_id': projectId,
          'name': name.trim(),
          'description': description.trim(),
          'color_hex': colorHex,
          'icon_key': iconKey,
          'created_by_id': _uid,
        })
        .select()
        .single();

    await _client
        .from('projects')
        .update({'updated_at': DateTime.now().toIso8601String()})
        .eq('id', projectId);

    await _refresh();
    return ProjectFolder.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> deleteProjectFolder(String folderId) async {
    await _client.from('project_folders').delete().eq('id', folderId);
    await _refresh();
  }

  @override
  Future<ProjectItem> createProjectItem({
    required String projectId,
    required String folderId,
    required String title,
    required String content,
    required String categoryTag,
  }) async {
    final now = DateTime.now().toIso8601String();
    final row = await _client
        .from('project_items')
        .insert({
          'project_id': projectId,
          'folder_id': folderId,
          'title': title.trim(),
          'content': content.trim(),
          'category_tag': categoryTag,
          'upvoter_ids': <String>[],
          'created_by_id': _uid,
          'created_at': now,
          'updated_at': now,
        })
        .select()
        .single();

    await _client
        .from('projects')
        .update({'updated_at': now})
        .eq('id', projectId);

    final project =
        _snapshot.projects.where((p) => p.id == projectId).firstOrNull;
    final folder =
        _snapshot.projectFolders.where((f) => f.id == folderId).firstOrNull;

    unawaited(
      _notifyRecipients(
        recipientIds: _snapshot.members.map((m) => m.id),
        type: NotificationType.projectUpdate,
        title:
            '${project?.name ?? 'Project'} • ${folder?.name ?? categoryTag}',
        body: '$_myDisplayName posted "${title.trim()}"',
        referenceId: projectId,
      ),
    );

    await _refresh();
    return ProjectItem.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> updateProjectItem(ProjectItem item) async {
    await _client.from('project_items').update({
      'title': item.title.trim(),
      'content': item.content.trim(),
      'category_tag': item.categoryTag,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', item.id);
    await _refresh();
  }

  @override
  Future<void> toggleProjectItemUpvote(String itemId) async {
    final item =
        _snapshot.projectItems.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return;
    final next = List<String>.from(item.upvoterIds);
    if (next.contains(_uid)) {
      next.remove(_uid);
    } else {
      next.add(_uid);
    }
    await _client
        .from('project_items')
        .update({'upvoter_ids': next})
        .eq('id', itemId);
    await _refresh();
  }

  @override
  Future<void> deleteProjectItem(String itemId) async {
    await _client.from('project_items').delete().eq('id', itemId);
    await _refresh();
  }

  @override
  Future<ProjectItemComment> addProjectItemComment({
    required String itemId,
    required String content,
  }) async {
    final row = await _client
        .from('project_item_comments')
        .insert({
          'item_id': itemId,
          'author_id': _uid,
          'content': content.trim(),
        })
        .select()
        .single();

    final item =
        _snapshot.projectItems.where((i) => i.id == itemId).firstOrNull;
    if (item != null) {
      unawaited(
        _notifyRecipients(
          recipientIds: _snapshot.members.map((m) => m.id),
          type: NotificationType.projectUpdate,
          title: 'Discussion on "${item.title}"',
          body: '$_myDisplayName: ${content.trim()}',
          referenceId: item.projectId,
        ),
      );
    }

    await _refresh();
    return ProjectItemComment.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<ChatChannel> openOrCreateDirectChannel(String otherMemberId) async {
    for (final c in _snapshot.channels) {
      if (c.isDirect &&
          c.memberIds.contains(_uid) &&
          c.memberIds.contains(otherMemberId) &&
          c.memberIds.length == 2) {
        return c;
      }
    }

    final other =
        _snapshot.members.where((m) => m.id == otherMemberId).firstOrNull;

    final row = await _client
        .from('channels')
        .insert({
          'name': other?.fullName ?? 'Direct Message',
          'description': 'Direct conversation',
          'type': 'direct',
          'member_ids': [_uid, otherMemberId],
        })
        .select()
        .single();

    await _refresh();
    return ChatChannel.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<ChatChannel> createTeamChannel({
    required String name,
    required String description,
  }) async {
    final row = await _client
        .from('channels')
        .insert({
          'name': name.trim(),
          'description': description.trim(),
          'type': 'team',
          'member_ids': <String>[],
        })
        .select()
        .single();
    await _refresh();
    return ChatChannel.fromMap(Map<String, dynamic>.from(row));
  }

  Iterable<String> _recipientsForChannel(String channelId) {
    final channel =
        _snapshot.channels.where((c) => c.id == channelId).firstOrNull;
    if (channel != null && channel.isDirect) {
      return channel.memberIds;
    }
    return _snapshot.members.map((m) => m.id);
  }

  String _channelNotificationPrefix(String channelId) {
    final channel =
        _snapshot.channels.where((c) => c.id == channelId).firstOrNull;
    if (channel != null && !channel.isDirect) {
      return '$_myDisplayName in #${channel.name}';
    }
    return _myDisplayName;
  }

  @override
  Future<ChatMessage> sendMessage({
    required String channelId,
    required String content,
    SharedFile? attachment,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    final message = ChatMessage(
      id: id,
      channelId: channelId,
      senderId: _uid,
      content: content.trim(),
      messageType: attachment != null ? 'file' : 'text',
      attachmentFileId: attachment?.id,
      createdAt: now,
    );

    _upsertMessageInMemory(message);

    unawaited(
      _realtimeChannel?.sendBroadcastMessage(
        event: 'new_message',
        payload: {
          'message': message.toMap(),
          if (attachment != null) 'file': attachment.toMap(),
        },
      ),
    );

    await _client.from('messages').insert({
      'id': id,
      'channel_id': channelId,
      'sender_id': _uid,
      'content': content.trim(),
      'message_type': message.messageType,
      'attachment_file_id': attachment?.id,
      'created_at': now.toIso8601String(),
    });

    final bodyText = content.trim().isNotEmpty
        ? content.trim()
        : (attachment != null ? 'Shared file: ${attachment.name}' : 'New message');

    unawaited(
      _notifyRecipients(
        recipientIds: _recipientsForChannel(channelId),
        type: NotificationType.message,
        title: _channelNotificationPrefix(channelId),
        body: bodyText,
        referenceId: channelId,
      ),
    );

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
    final audioFile = await uploadFile(
      name: fileName,
      bytes: bytes,
      mimeType: mimeType,
      localPath: localPath,
      channelId: channelId,
    );

    final id = _uuid.v4();
    final now = DateTime.now();
    final message = ChatMessage(
      id: id,
      channelId: channelId,
      senderId: _uid,
      content: '',
      messageType: 'voice',
      voiceDurationSeconds: durationSeconds,
      attachmentFileId: audioFile.id,
      createdAt: now,
    );

    _upsertMessageInMemory(message);

    unawaited(
      _realtimeChannel?.sendBroadcastMessage(
        event: 'new_message',
        payload: {
          'message': message.toMap(),
          'file': audioFile.toMap(),
        },
      ),
    );

    await _client.from('messages').insert({
      'id': id,
      'channel_id': channelId,
      'sender_id': _uid,
      'content': '',
      'message_type': 'voice',
      'voice_duration_seconds': durationSeconds,
      'attachment_file_id': audioFile.id,
      'created_at': now.toIso8601String(),
    });

    unawaited(
      _notifyRecipients(
        recipientIds: _recipientsForChannel(channelId),
        type: NotificationType.voice,
        title: _channelNotificationPrefix(channelId),
        body: 'Sent a voice note (${AppFormatters.duration(durationSeconds)})',
        referenceId: channelId,
      ),
    );

    return message;
  }

  @override
  Future<void> sendTypingSignal({
    required String channelId,
    required bool isTyping,
    bool isRecording = false,
  }) async {
    await _realtimeChannel?.sendBroadcastMessage(
      event: 'typing',
      payload: {
        'channel_id': channelId,
        'member_id': _uid,
        'is_typing': isTyping,
        'is_recording': isRecording,
      },
    );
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
    final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$_uid/${_uuid.v4()}_$safeName';

    await _client.storage.from(_bucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );

    final publicUrl = _client.storage.from(_bucket).getPublicUrl(storagePath);

    final row = await _client
        .from('shared_files')
        .insert({
          'name': name,
          'mime_type': mimeType,
          'size_bytes': bytes.length,
          'storage_path': storagePath,
          'url': publicUrl,
          'uploaded_by_id': _uid,
          'channel_id': channelId,
          'task_id': taskId,
        })
        .select()
        .single();

    final file = SharedFile.fromMap(Map<String, dynamic>.from(row));
    _upsertFileInMemory(file);

    // Notify teammates when uploading directly to Files Hub or attaching to a Task
    if (channelId == null) {
      if (taskId != null) {
        final task = _snapshot.tasks.where((t) => t.id == taskId).firstOrNull;
        unawaited(
          _notifyRecipients(
            recipientIds: [
              if (task != null) task.assigneeId,
              if (task != null) task.createdById,
            ],
            type: NotificationType.fileShared,
            title: 'File Attached to Task',
            body: '$_myDisplayName attached "$name"',
            referenceId: taskId,
          ),
        );
      } else {
        unawaited(
          _notifyRecipients(
            recipientIds: _snapshot.members.map((m) => m.id),
            type: NotificationType.fileShared,
            title: 'New Shared File',
            body: '$_myDisplayName shared "$name"',
            referenceId: file.id,
          ),
        );
      }
    }

    return file;
  }

  @override
  Future<void> deleteFile(String fileId) async {
    final file = _snapshot.files.where((f) => f.id == fileId).firstOrNull;
    if (file?.storagePath != null) {
      try {
        await _client.storage.from(_bucket).remove([file!.storagePath!]);
      } catch (_) {}
    }
    await _client.from('shared_files').delete().eq('id', fileId);
    await _refresh();
  }

  @override
  Future<void> dispose() async {
    _debounceRefresh?.cancel();
    _typingCleanupTimer?.cancel();
    if (_realtimeChannel != null) {
      await _client.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }
    await _controller.close();
    await _connectionController.close();
    await _typingController.close();
    await _incomingNotificationController.close();
  }
}
