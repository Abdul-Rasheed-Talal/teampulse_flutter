import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../state/workspace_controller.dart';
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
  Future<void> _showSupabaseSetupDialog() async {
    final urlCtrl = TextEditingController(
      text: widget.controller.supabaseConfig?.url ?? '',
    );
    final keyCtrl = TextEditingController(
      text: widget.controller.supabaseConfig?.anonKey ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Connect Supabase Project'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '1. Create a free project at supabase.com\n'
                '2. Run supabase/schema.sql in the SQL Editor\n'
                '3. Paste your Project URL and anon key below.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Supabase Project URL',
                  hintText: 'https://xxxx.supabase.co',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: keyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Supabase Anon Key',
                  hintText: 'eyJhbGciOi...',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save & Connect'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final ok = await widget.controller.configureSupabase(
        url: urlCtrl.text,
        anonKey: keyCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Supabase connected! Sign in or create your team account.'
                  : (widget.controller.errorMessage ?? 'Invalid Supabase config'),
            ),
          ),
        );
        if (ok) Navigator.of(context).pop();
      }
    }

    urlCtrl.dispose();
    keyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final me = widget.controller.currentUser;
        final isLive = widget.controller.isLiveCloud;

        return Scaffold(
          appBar: AppBar(title: const Text('Workspace Settings')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Profile Card
              if (me != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        MemberAvatar(member: me, radius: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      me.fullName,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  RoleBadge(role: me.role),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${me.title} • ${me.email}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              showUpdateMyStatusSheet(context, widget.controller),
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Edit status',
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),

              // Switch active user (only in Local Mode for testing roles)
              if (!isLive) ...[
                const Text(
                  'Switch Active Profile (Local Mode)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Switch between Team Leader and Team Member to test task assignment, status updates, and direct messaging.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                ),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: widget.controller.members.map((member) {
                      final selected = member.id == me?.id;
                      return ListTile(
                        leading: MemberAvatar(
                          member: member,
                          radius: 17,
                          showPresence: true,
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                member.fullName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            RoleBadge(role: member.role),
                          ],
                        ),
                        subtitle: Text(
                          member.title,
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: selected
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.primary,
                              )
                            : const Text(
                                'Switch',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                        onTap: selected
                            ? null
                            : () async {
                                await widget.controller
                                    .switchDemoUser(member.id);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Switched to ${member.fullName} (${member.role.label})',
                                      ),
                                    ),
                                  );
                                }
                              },
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // Workflow Settings
              const Text(
                'Workflow & Backend',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.tune_rounded,
                        color: AppColors.primary,
                      ),
                      title: const Text(
                        'Manage Task Statuses',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${widget.controller.statuses.length} statuses configured',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          showManageStatusesSheet(context, widget.controller),
                    ),
                    const Divider(),
                    ListTile(
                      leading: Icon(
                        isLive
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_upload_outlined,
                        color: isLive ? AppColors.success : AppColors.primary,
                      ),
                      title: Text(
                        isLive
                            ? 'Supabase Live Sync Connected'
                            : 'Connect Supabase Cloud Sync',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        isLive
                            ? (widget.controller.supabaseConfig?.url ?? '')
                            : 'Sync tasks, chat, and files in real time across your team',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _showSupabaseSetupDialog,
                    ),
                    if (!isLive) ...[
                      const Divider(),
                      ListTile(
                        leading: const Icon(
                          Icons.refresh_rounded,
                          color: AppColors.warning,
                        ),
                        title: const Text(
                          'Reset Sample Workspace Data',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Restore initial team, tasks, messages, and files',
                          style: TextStyle(fontSize: 12.5),
                        ),
                        onTap: () async {
                          await widget.controller.resetDemoData();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Workspace data reset.'),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),

              OutlinedButton.icon(
                onPressed: () async {
                  await widget.controller.signOut();
                  if (context.mounted) Navigator.of(context).pop();
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: BorderSide(
                    color: AppColors.danger.withValues(alpha: 0.35),
                  ),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(isLive ? 'Sign Out' : 'Leave Workspace'),
              ),
            ],
          ),
        );
      },
    );
  }
}
