import 'package:flutter/material.dart';

import '../../core/services/app_updater.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../repositories/workspace_repository.dart';
import '../../state/workspace_controller.dart';
import '../widgets/add_member_sheet.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/manage_statuses_sheet.dart';
import '../widgets/member_avatar.dart';
import '../widgets/status_badge.dart';
import '../widgets/update_my_status_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _osPermissionGranted = true;

  @override
  void initState() {
    super.initState();
    _checkOsPermission();
  }

  Future<void> _checkOsPermission() async {
    final granted =
        await NotificationService.instance.areSystemPermissionsGranted();
    if (mounted) {
      setState(() => _osPermissionGranted = granted);
    }
  }
  Future<void> _showEditProfileDialog() async {
    final me = widget.controller.currentUser;
    if (me == null) return;

    final nameCtrl = TextEditingController(text: me.fullName);
    final titleCtrl = TextEditingController(text: me.title);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Job Title'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      await widget.controller.updateMyProfile(
        fullName: nameCtrl.text.trim(),
        title: titleCtrl.text.trim().isEmpty
            ? me.role.label
            : titleCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated')),
        );
      }
    }

    nameCtrl.dispose();
    titleCtrl.dispose();
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Sign Out?'),
        content: Text(
          'You will need to sign in again to access your team workspace.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: context.colors.danger),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.controller.signOut();
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final me = widget.controller.currentUser;
        final conn = widget.controller.connectionState;
        final connLabel = switch (conn) {
          RealtimeConnectionState.connected => 'Connected • Live WebSocket',
          RealtimeConnectionState.connecting => 'Connecting to WebSocket...',
          RealtimeConnectionState.disconnected => 'Reconnecting...',
        };
        final connColor = switch (conn) {
          RealtimeConnectionState.connected => context.colors.success,
          RealtimeConnectionState.connecting => context.colors.warning,
          RealtimeConnectionState.disconnected => context.colors.danger,
        };

        return Scaffold(
          appBar: AppBar(title: Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (me != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            MemberAvatar(member: me, radius: 26),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          me.fullName,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: context.colors.ink,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      RoleBadge(role: me.role),
                                    ],
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    me.title,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: context.colors.inkMuted,
                                    ),
                                  ),
                                  Text(
                                    me.email,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.colors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _showEditProfileDialog,
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: const Text('Edit Profile'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => showUpdateMyStatusSheet(
                                  context,
                                  widget.controller,
                                ),
                                icon: const Icon(
                                  Icons.bolt_rounded,
                                  size: 17,
                                ),
                                label: const Text('My Status'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              const Text(
                'Appearance',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Theme Mode',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_rounded, size: 17),
                              label: Text('System'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined, size: 17),
                              label: Text('Light'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined, size: 17),
                              label: Text('Dark'),
                            ),
                          ],
                          selected: {ThemeController.instance.mode},
                          onSelectionChanged: (s) async {
                            await ThemeController.instance.setMode(s.first);
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 18),
              Text(
                'Workspace',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.colors.inkMuted,
                ),
              ),
              SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.tune_rounded,
                        color: context.colors.primary,
                      ),
                      title: Text(
                        'Manage Task Statuses',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${widget.controller.statuses.length} statuses active',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          showManageStatusesSheet(context, widget.controller),
                    ),
                    Divider(),
                    ListTile(
                      leading: Icon(
                        Icons.person_add_alt_1_outlined,
                        color: context.colors.primary,
                      ),
                      title: const Text(
                        'Invite Teammates',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${widget.controller.members.length} member${widget.controller.members.length == 1 ? '' : 's'} in team',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          showAddMemberSheet(context, widget.controller),
                    ),
                    const Divider(),
                    ListTile(
                      leading: Icon(Icons.cloud_done_outlined, color: connColor),
                      title: const Text(
                        'Real-Time Sync',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        connLabel,
                        style: TextStyle(fontSize: 12.5, color: connColor),
                      ),
                      trailing: IconButton(
                        onPressed: () async {
                          await widget.controller.refreshWorkspace();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Workspace refreshed'),
                              ),
                            );
                          }
                        },
                        icon: Icon(Icons.refresh_rounded, size: 20),
                        tooltip: 'Refresh now',
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 18),
              Text(
                'Notifications',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.colors.inkMuted,
                ),
              ),
              SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    if (!_osPermissionGranted) ...[
                      ListTile(
                        leading: Icon(
                          Icons.warning_amber_rounded,
                          color: context.colors.warning,
                        ),
                        title: const Text(
                          'OS Notification Permission Blocked',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Tap here to allow notifications on this device',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () async {
                          await NotificationService.instance
                              .requestPermissions();
                          await _checkOsPermission();
                        },
                      ),
                      const Divider(),
                    ],
                    SwitchListTile(
                      secondary: Icon(
                        Icons.notifications_active_outlined,
                        color: context.colors.primary,
                      ),
                      title: const Text(
                        'Push / System Notifications',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Heads-up alerts for messages, voice notes, announcements & tasks',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: NotificationService
                          .instance.systemNotificationsEnabled,
                      onChanged: (v) async {
                        await NotificationService.instance
                            .setSystemNotificationsEnabled(v);
                        if (mounted) setState(() {});
                      },
                    ),
                    Divider(),
                    if (!_osPermissionGranted) ...[
                      ListTile(
                        leading: Icon(
                          Icons.warning_amber_rounded,
                          color: context.colors.warning,
                        ),
                        title: const Text(
                          'OS Notification Permission Blocked',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Tap here to allow notifications on this device',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () async {
                          await NotificationService.instance
                              .requestPermissions();
                          await _checkOsPermission();
                        },
                      ),
                      const Divider(),
                    ],
                    SwitchListTile(
                      secondary: Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: context.colors.primary,
                      ),
                      title: const Text(
                        'In-App Popup Banners',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Floating top banners when new activity arrives while using the app',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: NotificationService.instance.inAppPopupsEnabled,
                      onChanged: (v) async {
                        await NotificationService.instance
                            .setInAppPopupsEnabled(v);
                        if (mounted) setState(() {});
                      },
                    ),
                    Divider(),
                    ListTile(
                      leading: Icon(
                        Icons.notification_add_outlined,
                        color: context.colors.primary,
                      ),
                      title: const Text(
                        'Send Test Notification',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Verify popup banner and system notification right now',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.controller.sendTestNotification,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'App Updates',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.colors.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.system_update_rounded,
                        color: widget.controller.hasUpdateAvailable
                            ? context.colors.success
                            : context.colors.primary,
                      ),
                      title: Text(
                        widget.controller.hasUpdateAvailable
                            ? 'Update Available: v${widget.controller.latestRelease!.versionName}'
                            : 'Check for App Updates',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Installed: v${AppVersionInfo.currentVersionName} (Build ${AppVersionInfo.currentBuildNumber})',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: widget.controller.hasUpdateAvailable
                          ? FilledButton(
                              onPressed: () => showAppUpdateSheet(
                                context,
                                release: widget.controller.latestRelease!,
                              ),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Update',
                                style: TextStyle(fontSize: 12),
                              ),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await widget.controller.refreshWorkspace();
                        if (!context.mounted) return;
                        if (widget.controller.hasUpdateAvailable) {
                          await showAppUpdateSheet(
                            context,
                            release: widget.controller.latestRelease!,
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'You are on the latest version of TeamPulse!',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    if (widget.controller.isLeader) ...[
                      const Divider(),
                      ListTile(
                        leading: Icon(
                          Icons.publish_rounded,
                          color: context.colors.primary,
                        ),
                        title: const Text(
                          'Publish New Update (APK)',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Upload a new APK to Supabase to notify & update your team',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => showPublishUpdateSheet(
                          context,
                          widget.controller,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _confirmSignOut,
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.colors.danger,
                  side: BorderSide(
                    color: context.colors.danger.withValues(alpha: 0.35),
                  ),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign Out'),
              ),
            ],
          ),
        );
      },
    );
  }
}
