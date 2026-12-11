import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/task_item.dart';
import '../../state/workspace_controller.dart';
import '../widgets/create_task_sheet.dart';
import '../widgets/manage_statuses_sheet.dart';
import '../widgets/status_picker_sheet.dart';
import '../widgets/task_card.dart';
import 'task_detail_screen.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  String _searchQuery = '';
  bool _onlyMine = false;
  String? _selectedStatusId;
  String? _selectedMemberId;

  List<TaskItem> _filteredTasks() {
    final meId = widget.controller.currentUser?.id;
    return widget.controller.tasks.where((task) {
      if (_onlyMine && task.assigneeId != meId) return false;
      if (!_onlyMine &&
          _selectedMemberId != null &&
          task.assigneeId != _selectedMemberId) {
        return false;
      }
      if (_selectedStatusId != null && task.statusId != _selectedStatusId) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final assignee = widget.controller.memberById(task.assigneeId);
        final matchTitle = task.title.toLowerCase().contains(q);
        final matchDesc = task.description.toLowerCase().contains(q);
        final matchAssignee =
            assignee?.fullName.toLowerCase().contains(q) ?? false;
        if (!matchTitle && !matchDesc && !matchAssignee) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final tasks = _filteredTasks();
    final statuses = controller.statuses;
    final members = controller.members;
    final doneStatus = controller.completedStatus;

    return Scaffold(
      appBar: AppBar(
        title: Text('Team Tasks'),
        actions: [
          TextButton.icon(
            onPressed: () => showManageStatusesSheet(context, controller),
            icon: Icon(Icons.tune_rounded, size: 18),
            label: Text('Statuses'),
          ),
          SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCreateTaskSheet(context, controller: controller),
        backgroundColor: context.colors.primaryButton,
        foregroundColor: Colors.white,
        icon: Icon(Icons.add_task_rounded),
        label: Text(controller.isLeader ? 'Assign Task' : 'New Task'),
      ),
      body: Column(
        children: [
          Container(
            color: context.colors.surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: const InputDecoration(
                    hintText: 'Search tasks or team members...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      segments: const [
                        ButtonSegment(value: false, label: Text('All Team')),
                        ButtonSegment(value: true, label: Text('My Tasks')),
                      ],
                      selected: {_onlyMine},
                      onSelectionChanged: (s) {
                        setState(() {
                          _onlyMine = s.first;
                          if (_onlyMine) _selectedMemberId = null;
                        });
                      },
                    ),
                    const SizedBox(width: 10),
                    if (!_onlyMine)
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: _selectedMemberId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                'All Members',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                            ...members.map(
                              (m) => DropdownMenuItem<String?>(
                                value: m.id,
                                child: Text(
                                  m.fullName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedMemberId = v),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: _selectedStatusId == null,
                          showCheckmark: false,
                          label: Text('All (${controller.tasks.length})'),
                          onSelected: (_) =>
                              setState(() => _selectedStatusId = null),
                        ),
                      ),
                      ...statuses.map((st) {
                        final count = controller.tasks
                            .where((t) => t.statusId == st.id)
                            .length;
                        final selected = _selectedStatusId == st.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            selected: selected,
                            showCheckmark: false,
                            avatar: Icon(st.icon, size: 15, color: st.color),
                            label: Text('${st.name} ($count)'),
                            selectedColor: st.color.withValues(alpha: 0.14),
                            side: BorderSide(
                              color: selected ? st.color : context.colors.border,
                            ),
                            onSelected: (_) {
                              setState(() {
                                _selectedStatusId = selected ? null : st.id;
                              });
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refreshWorkspace,
              child: tasks.isEmpty
                  ? ListView(
                      physics: AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      children: [
                        SizedBox(height: 64),
                        Icon(
                          Icons.checklist_rounded,
                          size: 46,
                          color: context.colors.inkMuted.withValues(alpha: 0.5),
                        ),
                        SizedBox(height: 12),
                        Text(
                          controller.tasks.isEmpty
                              ? 'No tasks yet'
                              : 'No tasks match this filter',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: context.colors.ink,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          controller.tasks.isEmpty
                              ? 'Tap "${controller.isLeader ? 'Assign Task' : 'New Task'}" below to create your first team task.'
                              : 'Try another status filter or assign a new task.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.colors.inkMuted,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: tasks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        final status = controller.statusOrFallback(task.statusId);
                        final assignee = controller.memberById(task.assigneeId);
                        final project = task.projectId != null
                            ? controller.projectById(task.projectId!)
                            : null;
                        final canChange = controller.canModifyTaskStatus(task);

                        return TaskCard(
                          task: task,
                          status: status,
                          assignee: assignee,
                          canChangeStatus: canChange,
                          projectName: project?.name,
                          projectColor: project?.color,
                          commentCount:
                              controller.commentsForTask(task.id).length,
                          fileCount: controller.filesForTask(task.id).length,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => TaskDetailScreen(
                                  controller: controller,
                                  taskId: task.id,
                                ),
                              ),
                            );
                          },
                          onChangeStatusTap: () => showStatusPickerSheet(
                            context,
                            controller: controller,
                            task: task,
                          ),
                          onQuickComplete: doneStatus == null
                              ? null
                              : () async {
                                  await controller.updateTaskStatus(
                                    task.id,
                                    doneStatus.id,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Marked "${task.title}" as ${doneStatus.name}',
                                        ),
                                      ),
                                    );
                                  }
                                },
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
