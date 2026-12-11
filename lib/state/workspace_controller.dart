import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/supabase_config.dart';
import '../models/chat_channel.dart';
import '../models/chat_message.dart';
import '../models/shared_file.dart';
import '../models/task_item.dart';
import '../models/task_status.dart';
import '../models/team_member.dart';
import '../repositories/local_workspace_repository.dart';
import '../repositories/supabase_workspace_repository.dart';
import '../repositories/workspace_repository.dart';

enum WorkspaceMode {
  loading,
  authRequired,
  localDemo,
  supabaseLive,
}

class WorkspaceController extends ChangeNotifier {
  WorkspaceController({this.injectedRepository});

  final WorkspaceRepository? injectedRepository;

  WorkspaceMode _mode = WorkspaceMode.loading;
  WorkspaceRepository? _repository;
  WorkspaceSnapshot _snapshot = WorkspaceSnapshot.empty;
  RealtimeConnectionState _connectionState =
      RealtimeConnectionState.localInstant;
  List<TypingIndicator> _typingIndicators = const [];
  StreamSubscription<WorkspaceSnapshot>? _snapshotSub;
  StreamSubscription<RealtimeConnectionState>? _connectionSub;
  StreamSubscription<List<TypingIndicator>>? _typingSub;
  StreamSubscription<AuthState>? _authSub;

  SupabaseConfig? _supabaseConfig;
  bool _supabaseInitialized = false;
  bool _isBusy = false;
  String? _errorMessage;

  WorkspaceMode get mode => _mode;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;
  bool get isLiveCloud => _mode == WorkspaceMode.supabaseLive;
  RealtimeConnectionState get connectionState => _connectionState;
  bool get hasSupabaseConfig => _supabaseConfig != null;
  SupabaseConfig? get supabaseConfig => _supabaseConfig;

  WorkspaceSnapshot get snapshot => _snapshot;
  List<TeamMember> get members => _snapshot.members;
  List<TaskStatus> get statuses => _snapshot.statuses;
  List<TaskItem> get tasks => _snapshot.tasks;
  List<TaskComment> get comments => _snapshot.comments;
  List<ChatChannel> get channels => _snapshot.channels;
  List<ChatMessage> get messages => _snapshot.messages;
  List<SharedFile> get files => _snapshot.files;

  TeamMember? get currentUser {
    if (_snapshot.members.isEmpty) return null;
    for (final m in _snapshot.members) {
      if (m.id == _snapshot.currentUserId) return m;
    }
    return _snapshot.members.first;
  }

  bool get isLeader => currentUser?.isLeader ?? false;

  Future<void> initialize() async {
    _mode = WorkspaceMode.loading;
    _errorMessage = null;
    notifyListeners();

    if (injectedRepository != null) {
      await _attachRepository(
        injectedRepository!,
        injectedRepository!.isLiveCloud
            ? WorkspaceMode.supabaseLive
            : WorkspaceMode.localDemo,
      );
      return;
    }

    _supabaseConfig = await SupabaseConfig.load();
    if (_supabaseConfig != null) {
      try {
        await _ensureSupabaseInitialized(_supabaseConfig!);
        final session = Supabase.instance.client.auth.currentSession;
        if (session != null) {
          await _attachRepository(
            SupabaseWorkspaceRepository(Supabase.instance.client),
            WorkspaceMode.supabaseLive,
          );
          return;
        }
        _mode = WorkspaceMode.authRequired;
        notifyListeners();
        return;
      } catch (e) {
        _errorMessage = 'Could not connect to Supabase: $e';
      }
    }

    _mode = WorkspaceMode.authRequired;
    notifyListeners();
  }

  Future<void> _ensureSupabaseInitialized(SupabaseConfig config) async {
    if (_supabaseInitialized) return;
    await Supabase.initialize(
      url: config.url,
      publishableKey: config.anonKey,
    );
    _supabaseInitialized = true;
    _authSub?.cancel();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut &&
          _mode == WorkspaceMode.supabaseLive) {
        _detachRepository();
        _mode = WorkspaceMode.authRequired;
        notifyListeners();
      }
    });
  }

  Future<void> enterLocalDemoMode() async {
    _setBusy(true);
    try {
      await _attachRepository(
        LocalWorkspaceRepository(),
        WorkspaceMode.localDemo,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> configureSupabase({
    required String url,
    required String anonKey,
  }) async {
    final config = SupabaseConfig(url: url.trim(), anonKey: anonKey.trim());
    if (!config.isValid) {
      _errorMessage =
          'Please enter a valid Supabase Project URL and Anon Key.';
      notifyListeners();
      return false;
    }

    _setBusy(true);
    try {
      await SupabaseConfig.save(config);
      _supabaseConfig = config;
      await _ensureSupabaseInitialized(config);
      _errorMessage = null;
      _mode = WorkspaceMode.authRequired;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Supabase setup failed: $e';
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> disconnectSupabase() async {
    _setBusy(true);
    try {
      if (_supabaseInitialized) {
        await Supabase.instance.client.auth.signOut();
      }
      await SupabaseConfig.clear();
      _supabaseConfig = null;
      await _detachRepository();
      _mode = WorkspaceMode.authRequired;
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> signInWithSupabase({
    required String email,
    required String password,
  }) async {
    if (_supabaseConfig == null) {
      _errorMessage = 'Configure Supabase URL & Anon Key first.';
      notifyListeners();
      return false;
    }

    _setBusy(true);
    try {
      await _ensureSupabaseInitialized(_supabaseConfig!);
      await Supabase.instance.client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await _attachRepository(
        SupabaseWorkspaceRepository(Supabase.instance.client),
        WorkspaceMode.supabaseLive,
      );
      _errorMessage = null;
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Sign-in failed: $e';
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<String?> signUpWithSupabase({
    required String fullName,
    required String title,
    required String email,
    required String password,
    required MemberRole role,
  }) async {
    if (_supabaseConfig == null) {
      return 'Configure Supabase URL & Anon Key first.';
    }

    _setBusy(true);
    try {
      await _ensureSupabaseInitialized(_supabaseConfig!);
      final response = await Supabase.instance.client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'title': title.trim().isEmpty ? role.label : title.trim(),
          'role': role.name,
        },
      );
      if (response.session != null) {
        await _attachRepository(
          SupabaseWorkspaceRepository(Supabase.instance.client),
          WorkspaceMode.supabaseLive,
        );
        _errorMessage = null;
        return null;
      }
      return 'Account created! Please confirm your email (or disable email confirmation in Supabase Auth settings) and sign in.';
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Sign-up failed: $e';
    } finally {
      _setBusy(false);
    }
  }

  Future<void> signOut() async {
    _setBusy(true);
    try {
      if (_mode == WorkspaceMode.supabaseLive && _supabaseInitialized) {
        await Supabase.instance.client.auth.signOut();
      }
      await _detachRepository();
      _mode = WorkspaceMode.authRequired;
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _attachRepository(
    WorkspaceRepository repo,
    WorkspaceMode targetMode,
  ) async {
    await _detachRepository();
    _repository = repo;
    _connectionState = targetMode == WorkspaceMode.supabaseLive
        ? RealtimeConnectionState.connecting
        : RealtimeConnectionState.localInstant;
    _snapshotSub = repo.watchSnapshot().listen((snap) {
      _snapshot = snap;
      notifyListeners();
    });
    _connectionSub = repo.watchConnectionState().listen((state) {
      _connectionState = state;
      notifyListeners();
    });
    _typingSub = repo.watchTypingIndicators().listen((indicators) {
      _typingIndicators = indicators;
      notifyListeners();
    });
    _snapshot = await repo.loadSnapshot();
    _mode = targetMode;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _detachRepository() async {
    await _snapshotSub?.cancel();
    _snapshotSub = null;
    await _connectionSub?.cancel();
    _connectionSub = null;
    await _typingSub?.cancel();
    _typingSub = null;
    _typingIndicators = const [];
    await _repository?.dispose();
    _repository = null;
    _snapshot = WorkspaceSnapshot.empty;
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Lookups & Derived State
  // ---------------------------------------------------------------------------

  TeamMember? memberById(String id) {
    for (final m in _snapshot.members) {
      if (m.id == id) return m;
    }
    return null;
  }

  TaskStatus? statusById(String id) {
    for (final s in _snapshot.statuses) {
      if (s.id == id) return s;
    }
    return null;
  }

  TaskItem? taskById(String id) {
    for (final t in _snapshot.tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  SharedFile? fileById(String id) {
    for (final f in _snapshot.files) {
      if (f.id == id) return f;
    }
    return null;
  }

  TaskStatus? get completedStatus {
    for (final s in _snapshot.statuses) {
      if (s.isCompleted) return s;
    }
    return _snapshot.statuses.isNotEmpty ? _snapshot.statuses.last : null;
  }

  TaskStatus? get currentWorkStatus {
    for (final s in _snapshot.statuses) {
      if (s.name.toLowerCase().contains('current')) return s;
    }
    for (final s in _snapshot.statuses) {
      if (!s.isCompleted) return s;
    }
    return _snapshot.statuses.isNotEmpty ? _snapshot.statuses.first : null;
  }

  List<TaskItem> tasksForMember(String memberId) {
    return _snapshot.tasks.where((t) => t.assigneeId == memberId).toList();
  }

  List<TaskItem> activeTasksForMember(String memberId) {
    return _snapshot.tasks.where((t) {
      if (t.assigneeId != memberId) return false;
      final status = statusById(t.statusId);
      return !(status?.isCompleted ?? false);
    }).toList();
  }

  List<TaskComment> commentsForTask(String taskId) {
    return _snapshot.comments.where((c) => c.taskId == taskId).toList();
  }

  List<SharedFile> filesForTask(String taskId) {
    return _snapshot.files.where((f) => f.taskId == taskId).toList();
  }

  List<ChatMessage> messagesForChannel(String channelId) {
    return _snapshot.messages.where((m) => m.channelId == channelId).toList();
  }

  List<TypingIndicator> typingIndicatorsForChannel(String channelId) {
    return _typingIndicators.where((t) => t.channelId == channelId).toList();
  }

  ChatMessage? lastMessageForChannel(String channelId) {
    final list = messagesForChannel(channelId);
    return list.isEmpty ? null : list.last;
  }

  String channelDisplayName(ChatChannel channel) {
    if (!channel.isDirect) return '# ${channel.name}';
    final meId = currentUser?.id;
    final otherId = channel.memberIds.firstWhere(
      (id) => id != meId,
      orElse: () => '',
    );
    final other = otherId.isNotEmpty ? memberById(otherId) : null;
    return other?.fullName ?? channel.name;
  }

  TeamMember? directChannelPartner(ChatChannel channel) {
    if (!channel.isDirect) return null;
    final meId = currentUser?.id;
    final otherId = channel.memberIds.firstWhere(
      (id) => id != meId,
      orElse: () => '',
    );
    return otherId.isNotEmpty ? memberById(otherId) : null;
  }

  bool canModifyTaskStatus(TaskItem task) {
    final me = currentUser;
    if (me == null) return false;
    return me.isLeader || task.assigneeId == me.id;
  }

  // ---------------------------------------------------------------------------
  // Mutations
  // ---------------------------------------------------------------------------

  Future<void> updateMyStatus({
    required PresenceStatus presence,
    required String currentActivity,
    String? currentTaskId,
    bool clearCurrentTaskId = false,
  }) async {
    await _repository?.updateMyStatus(
      presence: presence,
      currentActivity: currentActivity,
      currentTaskId: currentTaskId,
      clearCurrentTaskId: clearCurrentTaskId,
    );
  }

  Future<TeamMember?> addMember({
    required String fullName,
    required String email,
    required String title,
    required MemberRole role,
  }) async {
    return _repository?.addMember(
      fullName: fullName,
      email: email,
      title: title,
      role: role,
    );
  }

  Future<void> updateMemberRole(String memberId, MemberRole role) async {
    await _repository?.updateMemberRole(memberId, role);
  }

  Future<void> switchDemoUser(String memberId) async {
    await _repository?.switchDemoUser(memberId);
  }

  Future<TaskStatus?> createStatus({
    required String name,
    required int colorHex,
    required String iconKey,
    required bool isCompleted,
  }) async {
    return _repository?.createStatus(
      name: name,
      colorHex: colorHex,
      iconKey: iconKey,
      isCompleted: isCompleted,
    );
  }

  Future<void> updateStatus(TaskStatus status) async {
    await _repository?.updateStatus(status);
  }

  Future<void> deleteStatus(
    String statusId, {
    required String fallbackStatusId,
  }) async {
    await _repository?.deleteStatus(
      statusId,
      fallbackStatusId: fallbackStatusId,
    );
  }

  Future<TaskItem?> createTask({
    required String title,
    required String description,
    required String assigneeId,
    required String statusId,
    required TaskPriority priority,
    DateTime? dueDate,
  }) async {
    return _repository?.createTask(
      title: title,
      description: description,
      assigneeId: assigneeId,
      statusId: statusId,
      priority: priority,
      dueDate: dueDate,
    );
  }

  Future<void> updateTask(TaskItem task) async {
    await _repository?.updateTask(task);
  }

  Future<void> updateTaskStatus(String taskId, String newStatusId) async {
    await _repository?.updateTaskStatus(taskId, newStatusId);
  }

  Future<void> deleteTask(String taskId) async {
    await _repository?.deleteTask(taskId);
  }

  Future<TaskComment?> addTaskComment({
    required String taskId,
    required String content,
  }) async {
    return _repository?.addTaskComment(taskId: taskId, content: content);
  }

  Future<ChatChannel?> openOrCreateDirectChannel(String otherMemberId) async {
    return _repository?.openOrCreateDirectChannel(otherMemberId);
  }

  Future<ChatChannel?> createTeamChannel({
    required String name,
    required String description,
  }) async {
    return _repository?.createTeamChannel(
      name: name,
      description: description,
    );
  }

  Future<ChatMessage?> sendMessage({
    required String channelId,
    required String content,
    SharedFile? attachment,
  }) async {
    return _repository?.sendMessage(
      channelId: channelId,
      content: content,
      attachment: attachment,
    );
  }

  Future<ChatMessage?> sendVoiceMessage({
    required String channelId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required int durationSeconds,
    String? localPath,
  }) async {
    return _repository?.sendVoiceMessage(
      channelId: channelId,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      durationSeconds: durationSeconds,
      localPath: localPath,
    );
  }

  Future<void> sendTypingSignal({
    required String channelId,
    required bool isTyping,
    bool isRecording = false,
  }) async {
    await _repository?.sendTypingSignal(
      channelId: channelId,
      isTyping: isTyping,
      isRecording: isRecording,
    );
  }

  Future<SharedFile?> uploadFile({
    required String name,
    required Uint8List bytes,
    required String mimeType,
    String? localPath,
    String? channelId,
    String? taskId,
  }) async {
    return _repository?.uploadFile(
      name: name,
      bytes: bytes,
      mimeType: mimeType,
      localPath: localPath,
      channelId: channelId,
      taskId: taskId,
    );
  }

  Future<void> deleteFile(String fileId) async {
    await _repository?.deleteFile(fileId);
  }

  Future<void> resetDemoData() async {
    await _repository?.resetDemoData();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _snapshotSub?.cancel();
    _repository?.dispose();
    super.dispose();
  }
}
