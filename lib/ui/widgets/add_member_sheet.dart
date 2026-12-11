import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../state/workspace_controller.dart';

Future<void> showAddMemberSheet(
  BuildContext context,
  WorkspaceController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.group_add_rounded,
                    color: context.colors.primary,
                    size: 24,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Add Teammates',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: context.colors.ink,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              Text(
                'Share this app with your teammates and ask them to tap "Create Account" with their email.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: context.colors.ink,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Once they sign up, they will appear automatically in this Team tab in real time, and Team Leaders can assign tasks to them or adjust their role anytime.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: context.colors.inkMuted,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
