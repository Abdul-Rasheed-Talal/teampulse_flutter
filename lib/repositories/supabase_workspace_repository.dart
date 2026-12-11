import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/chat_channel.dart';
import '../models/chat_message.dart';
import '../models/shared_file.dart';
import '../models/task_item.dart';
import '../models/task_status.dart';
import '../models/team_member.dart';
import 'workspace_repository.dart';

/// Production Supabase workspace repository using persistent WebSockets
/// (Supabase Realtime Broadcast + Postgres Changes) for zero-delay chat,
/// voice notes, typing indicators, live member status, and task sync.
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

  RealtimeChannel? _realtimeChannel;
  WorkspaceSnapshot _snapshot = WorkspaceSnapshot.empty;
  Timer? _debounceRefresh;
  Timer? _typingCleanupTimer;
  final Map<String, TypingIndicator> _activeTypers = {};

  @override
  bool get isLiveCloud => true;

  String get _uid => _client.auth.currentUser?.id ?? '';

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
    _emitConnection(RealtimeConnectionState.connecting);
    await _ensureCurrentProfileExists();
    await _refresh();
    _subscribeRealtimeWebSocket();
    return _snapshot;
  }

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

    await _client.from('profiles').upsert({
      'id': user.id,
      'full_name': fullName,
      'email': user.email ?? '',
      'title': title,
      'role': role,
      'presence': 'online',
      'current_activity': 'Active in workspace',
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  /// Opens a persistent WebSocket connection combining:
  /// 1) Low-latency WebSocket Broadcast for instant chat messages, voice notes,
  ///    and typing/recording indicators (no DB round-trip delay).
  /// 2) Incremental Postgres Change streaming for authoritative state sync.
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
            // Clear typing indicator for sender as soon as message arrives.
            _activeTypers.remove('${msg.channelId}:${msg.senderId}');
            _emitTyping();
          }
        } catch (_) {}
      },
    );

    // 2. Instant WebSocket Broadcast: live typing & voice recording indicators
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

    // 3. Direct incremental Postgres WebSocket patch for messages & files (zero reload delay)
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

    // 4. Live sync for tasks, statuses, comments, channels, and member presence
    const syncedTables = [
      'profiles',
      'task_statuses',
      'tasks',
      'task_comments',
      'channels',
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
        _emitConnection(RealtimeConnectionState.connecting);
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
    ]);

    final members = (results[0] as List)
        .map((e) => TeamMember.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final statuses = (results[1] as List)
        .map((e) => TaskStatus.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final tasks = (results[2] as List)
        .map((e) => TaskItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final comments = (results[3] as List)
        .map((e) => TaskComment.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final channels = (results[4] as List)
        .map((e) => ChatChannel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final messages = (results[5] as List)
        .map((e) => ChatMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final files = (results[6] as List)
        .map((e) => SharedFile.fromMap(Map<String, dynamic>.from(e as Map)))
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
        currentUserId: _uid,
      ),
    );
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
  Future<TeamMember> addMember({
    required String fullName,
    required String email,
    required String title,
    required MemberRole role,
  }) async {
    throw UnsupportedError(
      'In Supabase Live Mode, teammates join by signing up in the app with your workspace URL & anon key. You can then update their role from the Team tab.',
    );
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
  Future<void> switchDemoUser(String memberId) async {}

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
          'due_date': dueDate?.toIso8601String(),
          'created_at': now,
          'updated_at': now,
        })
        .select()
        .single();

    await _refresh();
    return TaskItem.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> updateTask(TaskItem task) async {
    await _client.from('tasks').update({
      'title': task.title.trim(),
      'description': task.description.trim(),
      'status_id': task.statusId,
      'assignee_id': task.assigneeId,
      'priority': task.priority.name,
      'due_date': task.dueDate?.toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', task.id);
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
    if (task != null && task.assigneeId == _uid && status != null) {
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
    await _refresh();
    return TaskComment.fromMap(Map<String, dynamic>.from(row));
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

    final other = _snapshot.members
        .where((m) => m.id == otherMemberId)
        .firstOrNull;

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

    // 1. Optimistic instant UI update (0ms delay)
    _upsertMessageInMemory(message);

    // 2. Instant WebSocket broadcast to online teammates (<50ms)
    unawaited(
      _realtimeChannel?.sendBroadcastMessage(
        event: 'new_message',
        payload: {
          'message': message.toMap(),
          if (attachment != null) 'file': attachment.toMap(),
        },
      ),
    );

    // 3. Persist to PostgreSQL
    await _client.from('messages').insert({
      'id': id,
      'channel_id': channelId,
      'sender_id': _uid,
      'content': content.trim(),
      'message_type': message.messageType,
      'attachment_file_id': attachment?.id,
      'created_at': now.toIso8601String(),
    });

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

    // 1. Optimistic instant UI update
    _upsertMessageInMemory(message);

    // 2. Instant WebSocket broadcast with audio URL + metadata
    unawaited(
      _realtimeChannel?.sendBroadcastMessage(
        event: 'new_message',
        payload: {
          'message': message.toMap(),
          'file': audioFile.toMap(),
        },
      ),
    );

    // 3. Persist to PostgreSQL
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
  Future<void> resetDemoData() async {}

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
  }
}
