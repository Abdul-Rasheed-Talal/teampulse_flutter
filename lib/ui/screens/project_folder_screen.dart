import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/project_space.dart';
import '../../state/workspace_controller.dart';
import '../widgets/member_avatar.dart';
import 'project_item_detail_screen.dart';

class ProjectFolderScreen extends StatefulWidget {
  const ProjectFolderScreen({
    super.key,
    required this.controller,
    required this.projectId,
    required this.folderId,
  });

  final WorkspaceController controller;
  final String projectId;
  final String folderId;

  @override
  State<ProjectFolderScreen> createState() => _ProjectFolderScreenState();
}

class _ProjectFolderScreenState extends State<ProjectFolderScreen> {
  String? _selectedTag;

  Future<void> _showAddItemSheet() async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    String selectedTag = ProjectItem.presetTags.first;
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
                        'Add Idea / Discussion',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: context.colors.ink,
                        ),
                      ),
                      SizedBox(height: 14),
                      TextFormField(
                        controller: titleCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: 'Title',
                          hintText: 'e.g., Add dark mode or offline sync',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a title'
                            : null,
                      ),
                      SizedBox(height: 12),
                      TextFormField(
                        controller: contentCtrl,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: 'Details & Notes',
                          hintText:
                              'Describe the idea, goals, questions, or discussion points...',
                        ),
                      ),
                      SizedBox(height: 14),
                      Text(
                        'Category Tag',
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
                        children: ProjectItem.presetTags.map((tag) {
                          return ChoiceChip(
                            label: Text(tag),
                            selected: selectedTag == tag,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setSheetState(() => selectedTag = tag),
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
                                    await widget.controller.createProjectItem(
                                      projectId: widget.projectId,
                                      folderId: widget.folderId,
                                      title: titleCtrl.text.trim(),
                                      content: contentCtrl.text.trim(),
                                      categoryTag: selectedTag,
                                    );
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Could not save item: $e',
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
                              : const Text('Post to Folder'),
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

    titleCtrl.dispose();
    contentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final project = widget.controller.projectById(widget.projectId);
        final folder = widget.controller.folderById(widget.folderId);
        if (folder == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Folder')),
            body: const Center(child: Text('This folder was removed.')),
          );
        }

        final allItems = widget.controller.itemsForFolder(folder.id);
        final items = _selectedTag == null
            ? allItems
            : allItems.where((i) => i.categoryTag == _selectedTag).toList();
        final meId = widget.controller.currentUser?.id;
        final canDeleteFolder = widget.controller.isLeader ||
            folder.createdById == meId;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(folder.name),
                if (project != null)
                  Text(
                    project.name,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: context.colors.inkMuted,
                    ),
                  ),
              ],
            ),
            actions: [
              if (canDeleteFolder)
                IconButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('Delete Folder?'),
                        content: Text(
                          'Delete "${folder.name}" and all ideas inside it?',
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
                      await widget.controller.deleteProjectFolder(folder.id);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  icon: Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete folder',
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _showAddItemSheet,
            backgroundColor: context.colors.primaryButton,
            foregroundColor: Colors.white,
            icon: Icon(Icons.add_rounded),
            label: Text('Add Idea / Note'),
          ),
          body: Column(
            children: [
              Container(
                color: context.colors.surface,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text('All (${allItems.length})'),
                          selected: _selectedTag == null,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setState(() => _selectedTag = null),
                        ),
                      ),
                      ...ProjectItem.presetTags.map((tag) {
                        final count = allItems
                            .where((i) => i.categoryTag == tag)
                            .length;
                        if (count == 0) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text('$tag ($count)'),
                            selected: _selectedTag == tag,
                            showCheckmark: false,
                            onSelected: (_) => setState(
                              () =>
                                  _selectedTag = _selectedTag == tag ? null : tag,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              Divider(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: widget.controller.refreshWorkspace,
                  child: items.isEmpty
                      ? ListView(
                          physics: AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(32),
                          children: [
                            SizedBox(height: 60),
                            Icon(
                              folder.icon,
                              size: 46,
                              color: folder.color.withValues(alpha: 0.5),
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Nothing in "${folder.name}" yet',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: context.colors.ink,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Tap "Add Idea / Note" to start collecting ideas and team discussions here.',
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
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final author = widget.controller
                                .memberById(item.createdById);
                            final commentCount = widget.controller
                                .commentsForProjectItem(item.id)
                                .length;
                            final upvoted =
                                meId != null && item.upvoterIds.contains(meId);

                            return Card(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ProjectItemDetailScreen(
                                        controller: widget.controller,
                                        itemId: item.id,
                                      ),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: folder.color
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              item.categoryTag,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: folder.color,
                                              ),
                                            ),
                                          ),
                                          Spacer(),
                                          Text(
                                            AppFormatters.relativeTime(
                                              item.updatedAt,
                                            ),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: context.colors.inkMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        item.title,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: context.colors.ink,
                                        ),
                                      ),
                                      if (item.content.isNotEmpty) ...[
                                        SizedBox(height: 4),
                                        Text(
                                          item.content,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            height: 1.4,
                                            color: context.colors.inkMuted,
                                          ),
                                        ),
                                      ],
                                      SizedBox(height: 12),
                                      Row(
                                        children: [
                                          if (author != null) ...[
                                            MemberAvatar(
                                              member: author,
                                              radius: 11,
                                              showPresence: false,
                                            ),
                                            SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                author.fullName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: context.colors.inkMuted,
                                                ),
                                              ),
                                            ),
                                          ] else
                                            Spacer(),
                                          InkWell(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            onTap: () => widget.controller
                                                .toggleProjectItemUpvote(
                                              item.id,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: upvoted
                                                    ? context.colors.primarySoft
                                                    : context.colors.canvas,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: Border.all(
                                                  color: upvoted
                                                      ? context.colors.primary
                                                      : context.colors.border,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    upvoted
                                                        ? Icons.thumb_up_rounded
                                                        : Icons
                                                            .thumb_up_outlined,
                                                    size: 13,
                                                    color: upvoted
                                                        ? context.colors.primary
                                                        : context.colors.inkMuted,
                                                  ),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    '${item.upvoterIds.length}',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: upvoted
                                                          ? context.colors.primary
                                                          : context.colors.inkMuted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Icon(
                                            Icons.chat_bubble_outline_rounded,
                                            size: 14,
                                            color: context.colors.inkMuted,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            '$commentCount',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: context.colors.inkMuted,
                                            ),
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
      },
    );
  }
}
