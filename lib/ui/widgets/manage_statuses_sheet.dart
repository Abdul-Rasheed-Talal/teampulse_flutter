import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/task_status.dart';
import '../../state/workspace_controller.dart';

Future<void> showManageStatusesSheet(
  BuildContext context,
  WorkspaceController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _ManageStatusesSheetContent(controller: controller),
  );
}

class _ManageStatusesSheetContent extends StatefulWidget {
  const _ManageStatusesSheetContent({required this.controller});

  final WorkspaceController controller;

  @override
  State<_ManageStatusesSheetContent> createState() =>
      _ManageStatusesSheetContentState();
}

class _ManageStatusesSheetContentState
    extends State<_ManageStatusesSheetContent> {
  final _nameCtrl = TextEditingController();
  int _selectedColor = TaskStatus.presetColors[3];
  String _selectedIcon = 'flag';
  bool _isCompleted = false;
  bool _adding = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _addCustomStatus() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;

    setState(() => _adding = true);
    try {
      await widget.controller.createStatus(
        name: name,
        colorHex: _selectedColor,
        iconKey: _selectedIcon,
        isCompleted: _isCompleted,
      );
      _nameCtrl.clear();
      setState(() => _isCompleted = false);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final statuses = widget.controller.statuses;

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Manage Task Statuses',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.colors.ink,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Your team can use any custom workflow status — e.g. Waiting for Client, QA Testing, On Hold, or Done (Successful).',
                  style: TextStyle(fontSize: 12.5, color: context.colors.inkMuted),
                ),
                const SizedBox(height: 14),
                ...statuses.map((status) {
                  final canDelete = statuses.length > 2;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.colors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(status.icon, color: status.color, size: 19),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              status.name,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.colors.ink,
                              ),
                            ),
                          ),
                          if (status.isCompleted)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: context.colors.successSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Done state',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.colors.success,
                                ),
                              ),
                            ),
                          if (canDelete)
                            IconButton(
                              onPressed: () async {
                                final fallback = statuses.firstWhere(
                                  (s) => s.id != status.id,
                                );
                                await widget.controller.deleteStatus(
                                  status.id,
                                  fallbackStatusId: fallback.id,
                                );
                              },
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: context.colors.inkMuted,
                              ),
                              tooltip: 'Remove status',
                            ),
                        ],
                      ),
                    ),
                  );
                }),
                SizedBox(height: 12),
                Divider(),
                SizedBox(height: 14),
                Text(
                  'Add Custom Status',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.colors.ink,
                  ),
                ),
                SizedBox(height: 10),
                TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Status name',
                    hintText: 'e.g., QA Testing, On Hold, Waiting Approval',
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Color',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.colors.inkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: TaskStatus.presetColors.map((hex) {
                    final selected = hex == _selectedColor;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedColor = hex),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          shape: BoxShape.circle,
                          border: selected
                              ? Border.all(color: context.colors.ink, width: 2.5)
                              : null,
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: 12),
                Text(
                  'Icon',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.colors.inkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: TaskStatus.availableIcons.entries.map((entry) {
                    final selected = entry.key == _selectedIcon;
                    return InkWell(
                      onTap: () => setState(() => _selectedIcon = entry.key),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: selected
                              ? Color(_selectedColor).withValues(alpha: 0.14)
                              : context.colors.canvas,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? Color(_selectedColor)
                                : context.colors.border,
                          ),
                        ),
                        child: Icon(
                          entry.value,
                          size: 18,
                          color: selected
                              ? Color(_selectedColor)
                              : context.colors.inkMuted,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Counts as completed / successful',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Tasks in this status are marked complete',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: _isCompleted,
                  onChanged: (v) => setState(() => _isCompleted = v),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _adding ? null : _addCustomStatus,
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text('Add Custom Status'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
