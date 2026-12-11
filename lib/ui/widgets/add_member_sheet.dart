import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/team_member.dart';
import '../../state/workspace_controller.dart';

Future<void> showAddMemberSheet(
  BuildContext context,
  WorkspaceController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _AddMemberSheetContent(controller: controller),
  );
}

class _AddMemberSheetContent extends StatefulWidget {
  const _AddMemberSheetContent({required this.controller});

  final WorkspaceController controller;

  @override
  State<_AddMemberSheetContent> createState() => _AddMemberSheetContentState();
}

class _AddMemberSheetContentState extends State<_AddMemberSheetContent> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  MemberRole _role = MemberRole.member;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.controller.addMember(
        fullName: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        title: _titleCtrl.text.trim(),
        role: _role,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    if (widget.controller.isLiveCloud) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Invite Teammate to Live Workspace',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Share your Supabase Project URL and Anon Key with your teammates. When they sign up in TeamPulse, they automatically appear in this team list in real time and you can assign tasks to them right away.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Team Member',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  hintText: 'e.g., Sara Ahmed',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter member name'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'sara@company.com',
                ),
                validator: (v) => (v == null || !v.contains('@'))
                    ? 'Enter a valid email'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Job Title (optional)',
                  hintText: 'e.g., Backend Developer',
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Team Role',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<MemberRole>(
                segments: const [
                  ButtonSegment(
                    value: MemberRole.member,
                    label: Text('Team Member'),
                    icon: Icon(Icons.person_outline_rounded, size: 17),
                  ),
                  ButtonSegment(
                    value: MemberRole.leader,
                    label: Text('Team Leader'),
                    icon: Icon(Icons.verified_user_outlined, size: 17),
                  ),
                ],
                selected: {_role},
                onSelectionChanged: (s) => setState(() => _role = s.first),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Add to Team'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
