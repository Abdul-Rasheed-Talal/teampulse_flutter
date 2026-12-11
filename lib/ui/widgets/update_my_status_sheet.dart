import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/team_member.dart';
import '../../state/workspace_controller.dart';

Future<void> showUpdateMyStatusSheet(
  BuildContext context,
  WorkspaceController controller,
) async {
  final me = controller.currentUser;
  if (me == null) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _UpdateMyStatusContent(
      controller: controller,
      me: me,
    ),
  );
}

class _UpdateMyStatusContent extends StatefulWidget {
  const _UpdateMyStatusContent({
    required this.controller,
    required this.me,
  });

  final WorkspaceController controller;
  final TeamMember me;

  @override
  State<_UpdateMyStatusContent> createState() => _UpdateMyStatusContentState();
}

class _UpdateMyStatusContentState extends State<_UpdateMyStatusContent> {
  late PresenceStatus _presence;
  late TextEditingController _activityCtrl;
  String? _linkedTaskId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _presence = widget.me.presence;
    _activityCtrl = TextEditingController(text: widget.me.currentActivity);
    _linkedTaskId = widget.me.currentTaskId;
  }

  @override
  void dispose() {
    _activityCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.controller.updateMyStatus(
        presence: _presence,
        currentActivity: _activityCtrl.text.trim(),
        currentTaskId: _linkedTaskId,
        clearCurrentTaskId: _linkedTaskId == null,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myTasks = widget.controller.activeTasksForMember(widget.me.id);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Update Your Live Status',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Everyone on your team can see what you are working on.',
              style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 16),
            const Text(
              'Availability',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PresenceStatus.values.map((status) {
                final selected = _presence == status;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  avatar: Icon(
                    status.icon,
                    size: 16,
                    color: selected ? status.color : AppColors.inkMuted,
                  ),
                  label: Text(status.label),
                  selectedColor: status.color.withValues(alpha: 0.14),
                  side: BorderSide(
                    color: selected ? status.color : AppColors.border,
                  ),
                  onSelected: (_) => setState(() => _presence = status),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              'What are you doing right now?',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _activityCtrl,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'e.g., Working on login flow, Reviewing PRs...',
              ),
            ),
            if (myTasks.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Link an active task (optional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('None'),
                    selected: _linkedTaskId == null,
                    onSelected: (_) => setState(() => _linkedTaskId = null),
                  ),
                  ...myTasks.map((task) {
                    final selected = _linkedTaskId == task.id;
                    return ChoiceChip(
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(
                          task.title,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      selected: selected,
                      onSelected: (_) {
                        setState(() {
                          _linkedTaskId = task.id;
                          _presence = PresenceStatus.working;
                          _activityCtrl.text = 'Working on "${task.title}"';
                        });
                      },
                    );
                  }),
                ],
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Status'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
