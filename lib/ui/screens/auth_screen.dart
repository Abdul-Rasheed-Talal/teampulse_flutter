import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/team_member.dart';
import '../../state/workspace_controller.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isSignUp = false;
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  MemberRole _selectedRole = MemberRole.member;
  String? _infoMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _showSupabaseConfigDialog() async {
    final urlCtrl = TextEditingController(
      text: widget.controller.supabaseConfig?.url ?? '',
    );
    final keyCtrl = TextEditingController(
      text: widget.controller.supabaseConfig?.anonKey ?? '',
    );

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supabase Workspace Setup'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Connect your free Supabase project for live team sync:\n'
                '1. Run supabase/schema.sql in Supabase SQL Editor.\n'
                '2. Paste your Project URL and Anon Key below.',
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
                  labelText: 'Project URL',
                  hintText: 'https://xxxx.supabase.co',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: keyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Anon Public Key',
                  hintText: 'eyJhbGciOi...',
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (widget.controller.hasSupabaseConfig)
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop(false);
                await widget.controller.disconnectSupabase();
              },
              child: const Text(
                'Disconnect',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Connect'),
          ),
        ],
      ),
    );

    if (save == true) {
      await widget.controller.configureSupabase(
        url: urlCtrl.text,
        anonKey: keyCtrl.text,
      );
    }

    urlCtrl.dispose();
    keyCtrl.dispose();
  }

  Future<void> _submitAuth() async {
    setState(() => _infoMessage = null);
    if (_isSignUp) {
      final msg = await widget.controller.signUpWithSupabase(
        fullName: _nameCtrl.text,
        title: _titleCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        role: _selectedRole,
      );
      if (msg != null && mounted) {
        setState(() => _infoMessage = msg);
      }
    } else {
      await widget.controller.signInWithSupabase(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSupabase = widget.controller.hasSupabaseConfig;
    final busy = widget.controller.isBusy;
    final error = widget.controller.errorMessage;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Minimal clean header
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.hub_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'TeamPulse',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Simple task management, live member status, team chat, and file sharing for small teams.',
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.45,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (hasSupabase) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.cloud_done_rounded,
                                  size: 18,
                                  color: AppColors.success,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Supabase Team Sync',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _showSupabaseConfigDialog,
                                  child: const Text('Edit'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(
                                  value: false,
                                  label: Text('Sign In'),
                                ),
                                ButtonSegment(
                                  value: true,
                                  label: Text('Create Account'),
                                ),
                              ],
                              selected: {_isSignUp},
                              onSelectionChanged: (s) =>
                                  setState(() => _isSignUp = s.first),
                            ),
                            const SizedBox(height: 14),
                            if (_isSignUp) ...[
                              TextField(
                                controller: _nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _titleCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Job Title (optional)',
                                  hintText: 'e.g., Mobile Developer',
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<MemberRole>(
                                initialValue: _selectedRole,
                                decoration: const InputDecoration(
                                  labelText: 'Role',
                                ),
                                items: MemberRole.values
                                    .map(
                                      (r) => DropdownMenuItem(
                                        value: r,
                                        child: Text(r.label),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _selectedRole = v);
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                            ],
                            TextField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: 'Password',
                              ),
                              onSubmitted: (_) => _submitAuth(),
                            ),
                            if (error != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                error,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                            if (_infoMessage != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                _infoMessage!,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: busy ? null : _submitAuth,
                              child: busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isSignUp
                                          ? 'Join Team Workspace'
                                          : 'Sign In',
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => widget.controller.enterLocalDemoMode(),
                      icon: const Icon(Icons.offline_bolt_outlined, size: 19),
                      label: const Text('Use Instant Local Workspace'),
                    ),
                  ] else ...[
                    // No Supabase configured yet: Instant Workspace + Optional Supabase setup
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ready to start',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Launch immediately with a persistent workspace (pre-loaded with a small team, custom statuses, chat & files), or connect Supabase for multi-device real-time sync.',
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                color: AppColors.inkMuted,
                              ),
                            ),
                            if (error != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                error,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: busy
                                    ? null
                                    : () =>
                                        widget.controller.enterLocalDemoMode(),
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 19,
                                ),
                                label: const Text('Open Team Workspace'),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed:
                                    busy ? null : _showSupabaseConfigDialog,
                                icon: const Icon(
                                  Icons.cloud_outlined,
                                  size: 19,
                                ),
                                label: const Text(
                                  'Connect Supabase Cloud Sync',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
