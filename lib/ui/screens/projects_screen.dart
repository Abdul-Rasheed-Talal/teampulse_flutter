import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/project_space.dart';
import '../../state/workspace_controller.dart';
import 'project_space_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  String _search = '';

  Future<void> _showCreateProjectSheet() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    int selectedColor = ProjectSpace.presetColors.first;
    bool starterFolders = true;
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
                        'Create Project Space',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: context.colors.ink,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Organize future ideas, discussions, folders, and tasks per project.',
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
                          labelText: 'Project Name',
                          hintText: 'e.g., Mobile App v2, Client Portal',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a project name'
                            : null,
                      ),
                      SizedBox(height: 12),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: 'Description (optional)',
                          hintText: 'What is this project about?',
                        ),
                      ),
                      SizedBox(height: 14),
                      Text(
                        'Accent Color',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: context.colors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: ProjectSpace.presetColors.map((hex) {
                          final selected = hex == selectedColor;
                          return GestureDetector(
                            onTap: () =>
                                setSheetState(() => selectedColor = hex),
                            child: Container(
                              width: 30,
                              height: 30,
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
                                      size: 16,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Create starter folders',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Adds "Future Ideas" and "Discussions" folders automatically',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: starterFolders,
                        onChanged: (v) =>
                            setSheetState(() => starterFolders = v),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setSheetState(() => saving = true);
                                  try {
                                    final created =
                                        await widget.controller.createProject(
                                      name: nameCtrl.text.trim(),
                                      description: descCtrl.text.trim(),
                                      colorHex: selectedColor,
                                      createStarterFolders: starterFolders,
                                    );
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    if (created != null && mounted) {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => ProjectSpaceScreen(
                                            controller: widget.controller,
                                            projectId: created.id,
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Could not create project: $e',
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
                              : const Text('Create Project Space'),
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
    final allProjects = widget.controller.projects;
    final projects = allProjects.where((p) {
      if (_search.trim().isEmpty) return true;
      final q = _search.trim().toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Projects & Ideas'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateProjectSheet,
        backgroundColor: context.colors.primaryButton,
        foregroundColor: Colors.white,
        icon: Icon(Icons.create_new_folder_outlined),
        label: Text('New Project'),
      ),
      body: Column(
        children: [
          Container(
            color: context.colors.surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search project spaces...',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
                isDense: true,
              ),
            ),
          ),
          Divider(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.controller.refreshWorkspace,
              child: projects.isEmpty
                  ? ListView(
                      physics: AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32),
                      children: [
                        SizedBox(height: 64),
                        Icon(
                          Icons.workspaces_outline,
                          size: 48,
                          color: context.colors.inkMuted.withValues(alpha: 0.45),
                        ),
                        SizedBox(height: 12),
                        Text(
                          allProjects.isEmpty
                              ? 'No project spaces yet'
                              : 'No matching projects',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: context.colors.ink,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          allProjects.isEmpty
                              ? 'Create a project space to organize Future Ideas, custom category folders, discussions, and project tasks.'
                              : 'Try another search term or create a new project space.',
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
                      itemCount: projects.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final project = projects[index];
                        final folders =
                            widget.controller.foldersForProject(project.id);
                        final ideas =
                            widget.controller.itemsForProject(project.id);
                        final tasks =
                            widget.controller.tasksForProject(project.id);

                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ProjectSpaceScreen(
                                    controller: widget.controller,
                                    projectId: project.id,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: project.color
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                        child: Icon(
                                          Icons.workspaces_rounded,
                                          color: project.color,
                                          size: 22,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              project.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: context.colors.ink,
                                              ),
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              'Updated ${AppFormatters.relativeTime(project.updatedAt)}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: context.colors.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: context.colors.inkMuted,
                                      ),
                                    ],
                                  ),
                                  if (project.description.isNotEmpty) ...[
                                    SizedBox(height: 8),
                                    Text(
                                      project.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: context.colors.inkMuted,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _StatChip(
                                        icon: Icons.folder_outlined,
                                        label:
                                            '${folders.length} folder${folders.length == 1 ? '' : 's'}',
                                      ),
                                      _StatChip(
                                        icon: Icons.lightbulb_outline_rounded,
                                        label:
                                            '${ideas.length} idea${ideas.length == 1 ? '' : 's'}',
                                      ),
                                      _StatChip(
                                        icon: Icons.task_alt_rounded,
                                        label:
                                            '${tasks.length} task${tasks.length == 1 ? '' : 's'}',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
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

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: context.colors.canvas,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: context.colors.inkMuted),
          SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.colors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
