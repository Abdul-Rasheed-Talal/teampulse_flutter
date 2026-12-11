import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/notification_service.dart';
import '../../models/app_notification.dart';
import '../../state/workspace_controller.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/notification_popup_banner.dart';
import 'chat_list_screen.dart';
import 'chat_room_screen.dart';
import 'files_screen.dart';
import 'project_space_screen.dart';
import 'projects_screen.dart';
import 'task_detail_screen.dart';
import 'tasks_screen.dart';
import 'team_status_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  StreamSubscription<Map<String, dynamic>>? _osTapSub;
  String? _promptedReleaseId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_checkUpdatePrompt);

    // Request OS notification permission after the first UI frame so Android
    // 13+ reliably shows the system permission prompt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.requestPermissions();
      _checkUpdatePrompt();
    });

    _osTapSub = NotificationService.instance.tapPayloadStream.listen((payload) {
      if (!mounted) return;
      final type = NotificationType.fromString(payload['type'] as String?);
      final refId = payload['reference_id'] as String?;
      final id = payload['id'] as String?;
      if (id != null && id.isNotEmpty) {
        widget.controller.markNotificationRead(id);
      }
      _navigateFromNotification(type, refId);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_checkUpdatePrompt);
    _osTapSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Automatically catch up messages, receipts, tasks & updates after unlock.
      widget.controller.refreshWorkspace();
    }
  }

  void _checkUpdatePrompt() {
    if (!mounted) return;
    final rel = widget.controller.latestRelease;
    if (rel != null &&
        widget.controller.hasUpdateAvailable &&
        _promptedReleaseId != rel.id) {
      _promptedReleaseId = rel.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showAppUpdateSheet(context, release: rel);
        }
      });
    }
  }

  void _navigateFromNotification(NotificationType type, String? referenceId) {
    if (type == NotificationType.appUpdate) {
      final rel = widget.controller.latestRelease;
      if (rel != null) {
        showAppUpdateSheet(context, release: rel);
      }
      return;
    }

    if (referenceId == null || referenceId.isEmpty) return;

    switch (type) {
      case NotificationType.message:
      case NotificationType.voice:
        if (widget.controller.channels.any((c) => c.id == referenceId)) {
          setState(() => _selectedIndex = 3);
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ChatRoomScreen(
                controller: widget.controller,
                channelId: referenceId,
              ),
            ),
          );
        } else {
          setState(() => _selectedIndex = 3);
        }
      case NotificationType.taskAssigned:
      case NotificationType.taskStatus:
      case NotificationType.taskComment:
        if (widget.controller.taskById(referenceId) != null) {
          setState(() => _selectedIndex = 1);
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TaskDetailScreen(
                controller: widget.controller,
                taskId: referenceId,
              ),
            ),
          );
        }
      case NotificationType.fileShared:
        if (widget.controller.taskById(referenceId) != null) {
          setState(() => _selectedIndex = 1);
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TaskDetailScreen(
                controller: widget.controller,
                taskId: referenceId,
              ),
            ),
          );
        } else {
          setState(() => _selectedIndex = 4);
        }
      case NotificationType.projectUpdate:
        if (widget.controller.projectById(referenceId) != null) {
          setState(() => _selectedIndex = 2);
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ProjectSpaceScreen(
                controller: widget.controller,
                projectId: referenceId,
              ),
            ),
          );
        } else {
          setState(() => _selectedIndex = 2);
        }
      case NotificationType.announcement:
        setState(() => _selectedIndex = 0);
      case NotificationType.appUpdate:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadChat = widget.controller.totalUnreadMessages;

    final screens = [
      TeamStatusScreen(controller: widget.controller),
      TasksScreen(controller: widget.controller),
      ProjectsScreen(controller: widget.controller),
      ChatListScreen(controller: widget.controller),
      FilesScreen(controller: widget.controller),
    ];

    return NotificationPopupOverlay(
      popupStream: NotificationService.instance.popupStream,
      onNotificationTap: (notification) {
        widget.controller.markNotificationRead(notification.id);
        _navigateFromNotification(notification.type, notification.referenceId);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: screens,
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups_rounded),
              label: 'Team',
            ),
            const NavigationDestination(
              icon: Icon(Icons.task_alt_outlined),
              selectedIcon: Icon(Icons.task_alt_rounded),
              label: 'Tasks',
            ),
            const NavigationDestination(
              icon: Icon(Icons.workspaces_outline),
              selectedIcon: Icon(Icons.workspaces_rounded),
              label: 'Projects',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unreadChat > 0,
                label: Text(unreadChat > 99 ? '99+' : '$unreadChat'),
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: unreadChat > 0,
                label: Text(unreadChat > 99 ? '99+' : '$unreadChat'),
                child: const Icon(Icons.chat_bubble_rounded),
              ),
              label: 'Chat',
            ),
            const NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              selectedIcon: Icon(Icons.folder_rounded),
              label: 'Files',
            ),
          ],
        ),
      ),
    );
  }
}
