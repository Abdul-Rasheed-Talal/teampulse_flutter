import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/supabase_config.dart';
import '../core/services/app_updater.dart';
import '../core/services/notification_service.dart';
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
import '../repositories/supabase_workspace_repository.dart';
import '../repositories/workspace_repository.dart';

enum WorkspaceMode {
  loading,
  unauthenticated,
  authenticated,
  error,
}

class WorkspaceController extends ChangeNotifier {
  WorkspaceController({this.injectedRepository});

  final WorkspaceRepository? injectedRepository;

  WorkspaceMode _mode = WorkspaceMode.loading;
  WorkspaceRepository? _repository;
  WorkspaceSnapshot _snapshot = WorkspaceSnapshot.empty;
  RealtimeConnectionState _connectionState = RealtimeConnectionState.connecting;
  List<TypingIndicator> _typingIndicators = const [];

  StreamSubscription<WorkspaceSnapshot>? _snapshotSub;
  StreamSubscription<RealtimeConnectionState>? _connectionSub;
  StreamSubscription<List<TypingIndicator>>? _typingSub;
  StreamSubscription<AppNotification>? _notificationSub;
  StreamSubscription<AuthState>? _authSub;

  String? _activeChatChannelId;

  static bool _supabaseInitialized = false;
  bool _isBusy = false;
  String? _errorMessage;

  WorkspaceMode get mode => _mode;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;
  RealtimeConnectionState get connectionState => _connectionState;

  WorkspaceSnapshot get snapshot => _snapshot;
  List<TeamMember> get members => _snapshot.members;
  List<TaskStatus> get statuses => _snapshot.statuses;
  List<TaskItem> get tasks => _snapshot.tasks;
  List<TaskComment> get comments => _snapshot.comments;
  List<ChatChannel> get channels => _snapshot.channels;
  List<ChatMessage> get messages => _snapshot.messages;
  List<SharedFile> get files => _snapshot.files;
  List<TeamAnnouncement> get announcements => _snapshot.announcements;
  List<AppNotification> get notifications => _snapshot.notifications;
  List<ProjectSpace> get projects => _snapshot.projects;
  List<ProjectFolder> get projectFolders => _snapshot.projectFolders;
  List<ProjectItem> get projectItems => _snapshot.projectItems;
  List<ProjectItemComment> get projectItemComments =>
      _snapshot.projectItemComments;
  AppRelease? get latestRelease => _snapshot.latestRelease;
  bool get hasUpdateAvailable {
    final rel = _snapshot.latestRelease;
    return rel != null && rel.buildNumber > AppVersionInfo.currentBuildNumber;
  }

  int get unreadNotificationCount =>
      _snapshot.notifications.where((n) => !n.isRead).length;

  int unreadMessagesForChannel(String channelId) {
    final meId = currentUser?.id;
    if (meId == null) return 0;
    return _snapshot.messages.where((m) {
      if (m.channelId != channelId) return false;
      if (m.senderId == meId) return false;
      return !m.readBy.contains(meId);
    }).length;
  }

  int get totalUnreadMessages {
    final meId = currentUser?.id;
    if (meId == null) return 0;
    return _snapshot.messages.where((m) {
      if (m.senderId == meId) return false;
      final ch =
          _snapshot.channels.where((c) => c.id == m.channelId).firstOrNull;
      if (ch != null && ch.isDirect && !ch.memberIds.contains(meId)) {
        return false;
      }
      return !m.readBy.contains(meId);
    }).length;
  }

  bool canDeleteMessage(ChatMessage message) {
    final me = currentUser;
    if (me == null) return false;
    return me.isLeader || message.senderId == me.id;
  }

  void setActiveChatChannel(String? channelId) {
    _activeChatChannelId = channelId;
  }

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
      await _attachRepository(injectedRepository!);
      return;
    }

    try {
      await _ensureSupabaseInitialized();
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        await _attachRepository(
          SupabaseWorkspaceRepository(Supabase.instance.client),
        );
      } else {
        _mode = WorkspaceMode.unauthenticated;
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = _friendlyError(e);
      _mode = WorkspaceMode.error;
      notifyListeners();
    }
  }

  Future<void> _ensureSupabaseInitialized() async {
    if (!_supabaseInitialized) {
      const config = SupabaseConfig.production;
      await Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
      );
      _supabaseInitialized = true;
    }

    _authSub?.cancel();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut &&
          _mode == WorkspaceMode.authenticated) {
        _detachRepository();
        _mode = WorkspaceMode.unauthenticated;
        notifyListeners();
      }
    });
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      await _ensureSupabaseInitialized();
      await Supabase.instance.client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await _attachRepository(
        SupabaseWorkspaceRepository(Supabase.instance.client),
      );
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = _friendlyError(e);
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<String?> signUp({
    required String fullName,
    required String title,
    required String email,
    required String password,
    required MemberRole role,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      await _ensureSupabaseInitialized();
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
        );
        return null;
      }
      return 'Account created! Check your email to confirm your address, then sign in.';
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return _friendlyError(e);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> signOut() async {
    _setBusy(true);
    try {
      if (_supabaseInitialized) {
        await Supabase.instance.client.auth.signOut();
      }
      await _detachRepository();
      _mode = WorkspaceMode.unauthenticated;
      _errorMessage = null;
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> refreshWorkspace() async {
    await _repository?.refresh();
  }

  Future<void> _attachRepository(WorkspaceRepository repo) async {
    await _detachRepository();
    _repository = repo;
    _connectionState = RealtimeConnectionState.connecting;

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
    _notificationSub = repo.watchIncomingNotifications().listen((notification) {
      // Suppress popup for messages in the exact chat room currently open.
      final isSameOpenChat =
          (notification.type == NotificationType.message ||
              notification.type == NotificationType.voice) &&
          notification.referenceId != null &&
          notification.referenceId == _activeChatChannelId;
      if (!isSameOpenChat) {
        NotificationService.instance.dispatch(notification);
      }
    });

    try {
      _snapshot = await repo.loadSnapshot();
      _mode = WorkspaceMode.authenticated;
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      _errorMessage = _friendlyError(e);
      _mode = WorkspaceMode.error;
      notifyListeners();
    }
  }

  Future<void> _detachRepository() async {
    await _snapshotSub?.cancel();
    _snapshotSub = null;
    await _connectionSub?.cancel();
    _connectionSub = null;
    await _typingSub?.cancel();
    _typingSub = null;
    await _notificationSub?.cancel();
    _notificationSub = null;
    _typingIndicators = const [];
    await _repository?.dispose();
    _repository = null;
    _snapshot = WorkspaceSnapshot.empty;
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }

  String _friendlyError(Object e) {
    final text = e.toString();
    if (text.contains('42P01') ||
        text.contains('does not exist') ||
        text.contains('PGRST205')) {
      return 'Database tables are not initialized yet. Please run supabase/schema.sql in your Supabase Dashboard SQL Editor, then tap Retry.';
    }
    return text.replaceFirst('Exception: ', '');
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

  TaskStatus statusOrFallback(String id) {
    return statusById(id) ??
        (_snapshot.statuses.isNotEmpty
            ? _snapshot.statuses.first
            : const TaskStatus(
                id: 'fallback',
                name: 'Current',
                colorHex: 0xFF2563EB,
                iconKey: 'play',
                isCompleted: false,
                sortOrder: 0,
              ));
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

  ProjectSpace? projectById(String id) {
    for (final p in _snapshot.projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  ProjectFolder? folderById(String id) {
    for (final f in _snapshot.projectFolders) {
      if (f.id == id) return f;
    }
    return null;
  }

  ProjectItem? projectItemById(String id) {
    for (final i in _snapshot.projectItems) {
      if (i.id == id) return i;
    }
    return null;
  }

  List<ProjectFolder> foldersForProject(String projectId) {
    return _snapshot.projectFolders
        .where((f) => f.projectId == projectId)
        .toList();
  }

  List<ProjectItem> itemsForFolder(String folderId) {
    return _snapshot.projectItems
        .where((i) => i.folderId == folderId)
        .toList();
  }

  List<ProjectItem> itemsForProject(String projectId) {
    return _snapshot.projectItems
        .where((i) => i.projectId == projectId)
        .toList();
  }

  List<TaskItem> tasksForProject(String projectId) {
    return _snapshot.tasks.where((t) => t.projectId == projectId).toList();
  }

  List<ProjectItemComment> commentsForProjectItem(String itemId) {
    return _snapshot.projectItemComments
        .where((c) => c.itemId == itemId)
        .toList();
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

  Future<void> updateMyProfile({
    required String fullName,
    required String title,
  }) async {
    await _repository?.updateMyProfile(fullName: fullName, title: title);
  }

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

  Future<void> updateMemberRole(String memberId, MemberRole role) async {
    await _repository?.updateMemberRole(memberId, role);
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
    String? projectId,
    DateTime? dueDate,
  }) async {
    return _repository?.createTask(
      title: title,
      description: description,
      assigneeId: assigneeId,
      statusId: statusId,
      priority: priority,
      projectId: projectId,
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

  Future<TeamAnnouncement?> createAnnouncement({
    required String title,
    required String body,
  }) async {
    return _repository?.createAnnouncement(title: title, body: body);
  }

  Future<void> deleteAnnouncement(String announcementId) async {
    await _repository?.deleteAnnouncement(announcementId);
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _repository?.markNotificationRead(notificationId);
  }

  Future<void> markAllNotificationsRead() async {
    await _repository?.markAllNotificationsRead();
  }

  Future<void> clearReadNotifications() async {
    await _repository?.clearReadNotifications();
  }

  Future<ProjectSpace?> createProject({
    required String name,
    required String description,
    required int colorHex,
    bool createStarterFolders = true,
  }) async {
    return _repository?.createProject(
      name: name,
      description: description,
      colorHex: colorHex,
      createStarterFolders: createStarterFolders,
    );
  }

  Future<void> deleteProject(String projectId) async {
    await _repository?.deleteProject(projectId);
  }

  Future<ProjectFolder?> createProjectFolder({
    required String projectId,
    required String name,
    required String description,
    required int colorHex,
    required String iconKey,
  }) async {
    return _repository?.createProjectFolder(
      projectId: projectId,
      name: name,
      description: description,
      colorHex: colorHex,
      iconKey: iconKey,
    );
  }

  Future<void> deleteProjectFolder(String folderId) async {
    await _repository?.deleteProjectFolder(folderId);
  }

  Future<ProjectItem?> createProjectItem({
    required String projectId,
    required String folderId,
    required String title,
    required String content,
    required String categoryTag,
  }) async {
    return _repository?.createProjectItem(
      projectId: projectId,
      folderId: folderId,
      title: title,
      content: content,
      categoryTag: categoryTag,
    );
  }

  Future<void> updateProjectItem(ProjectItem item) async {
    await _repository?.updateProjectItem(item);
  }

  Future<void> toggleProjectItemUpvote(String itemId) async {
    await _repository?.toggleProjectItemUpvote(itemId);
  }

  Future<void> deleteProjectItem(String itemId) async {
    await _repository?.deleteProjectItem(itemId);
  }

  Future<ProjectItemComment?> addProjectItemComment({
    required String itemId,
    required String content,
  }) async {
    return _repository?.addProjectItemComment(itemId: itemId, content: content);
  }

  Future<void> sendTestNotification() async {
    await NotificationService.instance.dispatch(
      AppNotification(
        id: 'test-${DateTime.now().millisecondsSinceEpoch}',
        recipientId: currentUser?.id ?? 'self',
        type: NotificationType.announcement,
        title: 'TeamPulse Alerts Active',
        body:
            'Push & popup notifications are enabled for messages, announcements, and tasks.',
        isRead: true,
        createdAt: DateTime.now(),
      ),
    );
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

  Future<void> deleteMessage(String messageId) async {
    await _repository?.deleteMessage(messageId);
  }

  Future<void> markChannelMessagesRead(String channelId) async {
    await _repository?.markChannelMessagesRead(channelId);
  }

  Future<AppRelease?> publishAppRelease({
    required String versionName,
    required int buildNumber,
    required String releaseNotes,
    required Uint8List apkBytes,
    required String fileName,
    bool isMandatory = false,
  }) async {
    return _repository?.publishAppRelease(
      versionName: versionName,
      buildNumber: buildNumber,
      releaseNotes: releaseNotes,
      apkBytes: apkBytes,
      fileName: fileName,
      isMandatory: isMandatory,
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

  @override
  void dispose() {
    _authSub?.cancel();
    _snapshotSub?.cancel();
    _connectionSub?.cancel();
    _typingSub?.cancel();
    _repository?.dispose();
    super.dispose();
  }
}
