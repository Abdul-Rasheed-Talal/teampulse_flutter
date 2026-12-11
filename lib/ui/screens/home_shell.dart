import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/notification_service.dart';
import '../../models/app_notification.dart';
import '../../state/workspace_controller.dart';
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

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  StreamSubscription<Map<String, dynamic>>? _osTapSub;

  @override
  void initState() {
    super.initState();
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
    _osTapSub?.cancel();
    super.dispose();
  }

  void _navigateFromNotification(NotificationType type, String? referenceId) {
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
    }
  }

  @override
  Widget build(BuildContext context) {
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
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups_rounded),
              label: 'Team',
            ),
            NavigationDestination(
              icon: Icon(Icons.task_alt_outlined),
              selectedIcon: Icon(Icons.task_alt_rounded),
              label: 'Tasks',
            ),
            NavigationDestination(
              icon: Icon(Icons.workspaces_outline),
              selectedIcon: Icon(Icons.workspaces_rounded),
              label: 'Projects',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Chat',
            ),
            NavigationDestination(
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
