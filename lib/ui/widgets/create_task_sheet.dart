import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/task_item.dart';
import '../../state/workspace_controller.dart';
import 'member_avatar.dart';

Future<void> showCreateTaskSheet(
  BuildContext context, {
  required WorkspaceController controller,
  TaskItem? existingTask,
  String? preselectedAssigneeId,
  String? preselectedProjectId,
  String? initialTitle,
  String? initialDescription,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _CreateTaskSheetContent(
      controller: controller,
      existingTask: existingTask,
      preselectedAssigneeId: preselectedAssigneeId,
      preselectedProjectId: preselectedProjectId,
      initialTitle: initialTitle,
      initialDescription: initialDescription,
    ),
  );
}

class _CreateTaskSheetContent extends StatefulWidget {
  const _CreateTaskSheetContent({
    required this.controller,
    this.existingTask,
    this.preselectedAssigneeId,
    this.preselectedProjectId,
    this.initialTitle,
    this.initialDescription,
  });

  final WorkspaceController controller;
  final TaskItem? existingTask;
  final String? preselectedAssigneeId;
  final String? preselectedProjectId;
  final String? initialTitle;
  final String? initialDescription;

  @override
  State<_CreateTaskSheetContent> createState() =>
      _CreateTaskSheetContentState();
}

class _CreateTaskSheetContentState extends State<_CreateTaskSheetContent> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleCtrl;
  late TextEditingController _descCtrl;
  late String _assigneeId;
  late String _statusId;
  late TaskPriority _priority;
  String? _projectId;
  DateTime? _dueDate;
  bool _saving = false;

  bool get _isEditing => widget.existingTask != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTask;
    _titleCtrl =
        TextEditingController(text: existing?.title ?? widget.initialTitle ?? '');
    _descCtrl = TextEditingController(
      text: existing?.description ?? widget.initialDescription ?? '',
    );

    final members = widget.controller.members;
    final meId = widget.controller.currentUser?.id ??
        (members.isNotEmpty ? members.first.id : '');

    _assigneeId = existing?.assigneeId ??
        widget.preselectedAssigneeId ??
        (widget.controller.isLeader && members.length > 1
            ? members[1].id
            : meId);

    _statusId = existing?.statusId ??
        widget.controller.currentWorkStatus?.id ??
        (widget.controller.statuses.isNotEmpty
            ? widget.controller.statuses.first.id
            : '');

    _priority = existing?.priority ?? TaskPriority.medium;
    _projectId = existing?.projectId ?? widget.preselectedProjectId;
    _dueDate = existing?.dueDate;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 1)),
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_assigneeId.isEmpty || _statusId.isEmpty) return;

    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await widget.controller.updateTask(
          widget.existingTask!.copyWith(
            title: _titleCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            assigneeId: _assigneeId,
            statusId: _statusId,
            priority: _priority,
            projectId: _projectId,
            clearProjectId: _projectId == null,
            dueDate: _dueDate,
            clearDueDate: _dueDate == null,
          ),
        );
      } else {
        await widget.controller.createTask(
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          assigneeId: _assigneeId,
          statusId: _statusId,
          priority: _priority,
          projectId: _projectId,
          dueDate: _dueDate,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final members = widget.controller.members;
    final statuses = widget.controller.statuses;
    final isLeader = widget.controller.isLeader;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEditing
                    ? 'Edit Task'
                    : (isLeader ? 'Assign New Task' : 'Create Task'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.colors.ink,
                ),
              ),
              SizedBox(height: 14),
              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Task title',
                  hintText: 'What needs to get done?',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
              ),
              SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'Add context, acceptance criteria, or notes...',
                ),
              ),
              SizedBox(height: 14),
              Text(
                'Assign to',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue:
                    members.any((m) => m.id == _assigneeId) ? _assigneeId : null,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: members
                    .where((m) => isLeader || m.id == widget.controller.currentUser?.id)
                    .map(
                      (m) => DropdownMenuItem(
                        value: m.id,
                        child: Row(
                          children: [
                            MemberAvatar(
                              member: m,
                              radius: 12,
                              showPresence: false,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${m.fullName} (${m.role.label})',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _assigneeId = v);
                },
              ),
              SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.colors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: statuses.any((s) => s.id == _statusId)
                              ? _statusId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: statuses
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Row(
                                    children: [
                                      Icon(s.icon, size: 16, color: s.color),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          s.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _statusId = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Priority',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.colors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<TaskPriority>(
                          initialValue: _priority,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: TaskPriority.values
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: p.color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        p.label,
                                        style: const TextStyle(fontSize: 13.5),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _priority = v);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (widget.controller.projects.isNotEmpty) ...[
                SizedBox(height: 14),
                Text(
                  'Project Space (optional)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.colors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: widget.controller.projects
                          .any((p) => p.id == _projectId)
                      ? _projectId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text(
                        'No project (General team task)',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                    ...widget.controller.projects.map(
                      (p) => DropdownMenuItem<String?>(
                        value: p.id,
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: p.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _projectId = v),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDueDate,
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(
                      _dueDate == null
                          ? 'Set Due Date'
                          : 'Due: ${AppFormatters.shortDate(_dueDate!)}',
                    ),
                  ),
                  if (_dueDate != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => setState(() => _dueDate = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      tooltip: 'Clear due date',
                    ),
                  ],
                ],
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
                      : Text(_isEditing ? 'Save Changes' : 'Create & Assign Task'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
