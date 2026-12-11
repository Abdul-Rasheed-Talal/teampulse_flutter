import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/project_space.dart';
import '../../state/workspace_controller.dart';
import '../widgets/create_task_sheet.dart';
import '../widgets/status_picker_sheet.dart';
import '../widgets/task_card.dart';
import 'project_folder_screen.dart';
import 'task_detail_screen.dart';

class ProjectSpaceScreen extends StatefulWidget {
  const ProjectSpaceScreen({
    super.key,
    required this.controller,
    required this.projectId,
  });

  final WorkspaceController controller;
  final String projectId;

  @override
  State<ProjectSpaceScreen> createState() => _ProjectSpaceScreenState();
}

class _ProjectSpaceScreenState extends State<ProjectSpaceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showCreateFolderSheet() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedIcon = 'lightbulb';
    int selectedColor = ProjectSpace.presetColors[4];
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'New Project Folder',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: context.colors.ink,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Create a category folder such as Future Ideas, Architecture, UI Concepts, or Client Feedback.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.colors.inkMuted,
                        ),
                      ),
                      SizedBox(height: 14),
                      TextFormField(
                        controller: nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Folder Name',
                          hintText: 'e.g., Future Ideas, Design Concepts',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a folder name'
                            : null,
                      ),
                      SizedBox(height: 12),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: 'Description (optional)',
                          hintText: 'What goes inside this folder?',
                        ),
                      ),
                      SizedBox(height: 14),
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
                        children:
                            ProjectFolder.availableIcons.entries.map((entry) {
                          final selected = entry.key == selectedIcon;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                setSheetState(() => selectedIcon = entry.key),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: selected
                                    ? Color(selectedColor)
                                        .withValues(alpha: 0.14)
                                    : context.colors.canvas,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? Color(selectedColor)
                                      : context.colors.border,
                                ),
                              ),
                              child: Icon(
                                entry.value,
                                size: 19,
                                color: selected
                                    ? Color(selectedColor)
                                    : context.colors.inkMuted,
                              ),
                            ),
                          );
                        }).toList(),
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
                        children: ProjectSpace.presetColors.map((hex) {
                          final selected = hex == selectedColor;
                          return GestureDetector(
                            onTap: () =>
                                setSheetState(() => selectedColor = hex),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(hex),
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: context.colors.ink,
                                        width: 2.5,
                                      )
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
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setSheetState(() => saving = true);
                                  try {
                                    await widget.controller.createProjectFolder(
                                      projectId: widget.projectId,
                                      name: nameCtrl.text.trim(),
                                      description: descCtrl.text.trim(),
                                      colorHex: selectedColor,
                                      iconKey: selectedIcon,
                                    );
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Could not create folder: $e',
                                          ),
                                        ),
                                      );
                                    }
                                  } finally {
                                    if (ctx.mounted) {
                                      setSheetState(() => saving = false);
                                    }
                                  }
                                },
                          child: saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Create Folder'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final project = widget.controller.projectById(widget.projectId);
        if (project == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Project')),
            body: const Center(child: Text('This project space was removed.')),
          );
        }

        final folders = widget.controller.foldersForProject(project.id);
        final tasks = widget.controller.tasksForProject(project.id);
        final doneStatus = widget.controller.completedStatus;
        final canDeleteProject = widget.controller.isLeader ||
            project.createdById == widget.controller.currentUser?.id;

        return Scaffold(
          appBar: AppBar(
            title: Text(project.name),
            actions: [
              if (canDeleteProject)
                IconButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('Delete Project Space?'),
                        content: Text(
                          'Delete "${project.name}" and its folders & ideas? Linked team tasks will be kept.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            style: FilledButton.styleFrom(
                              backgroundColor: context.colors.danger,
                            ),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && context.mounted) {
                      await widget.controller.deleteProject(project.id);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  icon: Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete project space',
                ),
            ],
            bottom: TabBar(
              controller: _tabController,
              labelColor: context.colors.primary,
              unselectedLabelColor: context.colors.inkMuted,
              indicatorColor: context.colors.primary,
              tabs: [
                Tab(text: 'Folders (${folders.length})'),
                Tab(text: 'Tasks (${tasks.length})'),
              ],
            ),
          ),
          floatingActionButton: _tabController.index == 0
              ? FloatingActionButton.extended(
                  onPressed: _showCreateFolderSheet,
                  backgroundColor: context.colors.primaryButton,
                  foregroundColor: Colors.white,
                  icon: Icon(Icons.create_new_folder_outlined),
                  label: Text('New Folder'),
                )
              : FloatingActionButton.extended(
                  onPressed: () => showCreateTaskSheet(
                    context,
                    controller: widget.controller,
                    preselectedProjectId: project.id,
                  ),
                  backgroundColor: context.colors.primaryButton,
                  foregroundColor: Colors.white,
                  icon: Icon(Icons.add_task_rounded),
                  label: Text(
                    widget.controller.isLeader
                        ? 'Assign Project Task'
                        : 'New Project Task',
                  ),
                ),
          body: TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Folders (Future Ideas, Discussions, Custom Categories)
              RefreshIndicator(
                onRefresh: widget.controller.refreshWorkspace,
                child: folders.isEmpty
                    ? ListView(
                        physics: AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(32),
                        children: [
                          SizedBox(height: 60),
                          Icon(
                            Icons.folder_open_rounded,
                            size: 46,
                            color: context.colors.inkMuted.withValues(alpha: 0.45),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No folders yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.colors.ink,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tap "New Folder" to create folders like Future Ideas, Architecture, or Client Notes.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.colors.inkMuted,
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                        itemCount: folders.length +
                            (project.description.isNotEmpty ? 1 : 0),
                        separatorBuilder: (_, _) => SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          if (project.description.isNotEmpty && index == 0) {
                            return Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: project.color.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: project.color.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Text(
                                project.description,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.4,
                                  color: context.colors.ink,
                                ),
                              ),
                            );
                          }

                          final folderIdx = project.description.isNotEmpty
                              ? index - 1
                              : index;
                          final folder = folders[folderIdx];
                          final itemCount = widget.controller
                              .itemsForFolder(folder.id)
                              .length;

                          return Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              leading: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: folder.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  folder.icon,
                                  color: folder.color,
                                  size: 22,
                                ),
                              ),
                              title: Text(
                                folder.name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: context.colors.ink,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  folder.description.isNotEmpty
                                      ? '${folder.description} • $itemCount item${itemCount == 1 ? '' : 's'}'
                                      : '$itemCount item${itemCount == 1 ? '' : 's'}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: context.colors.inkMuted,
                                  ),
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: context.colors.inkMuted,
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ProjectFolderScreen(
                                      controller: widget.controller,
                                      projectId: project.id,
                                      folderId: folder.id,
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
              ),

              // Tab 2: Project Tasks
              RefreshIndicator(
                onRefresh: widget.controller.refreshWorkspace,
                child: tasks.isEmpty
                    ? ListView(
                        physics: AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(32),
                        children: [
                          SizedBox(height: 60),
                          Icon(
                            Icons.task_alt_rounded,
                            size: 46,
                            color: context.colors.inkMuted.withValues(alpha: 0.45),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No tasks in this project yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.colors.ink,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Create a task here or convert any Future Idea into an assigned task.',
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
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                        itemCount: tasks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final task = tasks[index];
                          final status =
                              widget.controller.statusOrFallback(task.statusId);
                          final assignee =
                              widget.controller.memberById(task.assigneeId);
                          final canChange =
                              widget.controller.canModifyTaskStatus(task);

                          return TaskCard(
                            task: task,
                            status: status,
                            assignee: assignee,
                            canChangeStatus: canChange,
                            commentCount:
                                widget.controller.commentsForTask(task.id).length,
                            fileCount:
                                widget.controller.filesForTask(task.id).length,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TaskDetailScreen(
                                    controller: widget.controller,
                                    taskId: task.id,
                                  ),
                                ),
                              );
                            },
                            onChangeStatusTap: () => showStatusPickerSheet(
                              context,
                              controller: widget.controller,
                              task: task,
                            ),
                            onQuickComplete: doneStatus == null
                                ? null
                                : () async {
                                    await widget.controller.updateTaskStatus(
                                      task.id,
                                      doneStatus.id,
                                    );
                                  },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
