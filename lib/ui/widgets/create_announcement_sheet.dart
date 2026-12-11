import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../state/workspace_controller.dart';

Future<void> showCreateAnnouncementSheet(
  BuildContext context,
  WorkspaceController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _CreateAnnouncementContent(controller: controller),
  );
}

class _CreateAnnouncementContent extends StatefulWidget {
  const _CreateAnnouncementContent({required this.controller});

  final WorkspaceController controller;

  @override
  State<_CreateAnnouncementContent> createState() =>
      _CreateAnnouncementContentState();
}

class _CreateAnnouncementContentState
    extends State<_CreateAnnouncementContent> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await widget.controller.createAnnouncement(
        title: _titleCtrl.text.trim(),
        body: _bodyCtrl.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Announcement sent to the entire team'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not post announcement: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.campaign_rounded,
                    color: context.colors.warning,
                    size: 24,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Broadcast Team Announcement',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: context.colors.ink,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Text(
                'Pinned to the Team tab and sends an instant popup & push notification to everyone.',
                style: TextStyle(fontSize: 12.5, color: context.colors.inkMuted),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Headline',
                  hintText: 'e.g., Release Freeze at 5 PM',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a headline' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bodyCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Announcement Details',
                  hintText: 'Share important details with the whole team...',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter details' : null,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sending ? null : _submit,
                  icon: _sending
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Send Announcement'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
