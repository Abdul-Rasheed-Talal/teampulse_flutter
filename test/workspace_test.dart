import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:teampulse/app.dart';
import 'package:teampulse/models/task_item.dart';
import 'package:teampulse/models/team_member.dart';
import 'package:teampulse/repositories/local_workspace_repository.dart';
import 'package:teampulse/state/workspace_controller.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WorkspaceController & LocalWorkspaceRepository', () {
    test('leader assigns task and member marks it Current -> Done (Successful)',
        () async {
      final repo = LocalWorkspaceRepository();
      final controller = WorkspaceController(injectedRepository: repo);
      await controller.initialize();

      // Default demo user is Aisha (Team Leader)
      expect(controller.isLeader, isTrue);
      final omar = controller.members.firstWhere(
        (m) => m.fullName == 'Omar Farooq',
      );
      final currentStatus = controller.currentWorkStatus!;
      final doneStatus = controller.completedStatus!;

      // Leader assigns a new task to Omar
      final created = await controller.createTask(
        title: 'Ship onboarding polish',
        description: 'Refine welcome screen layout and test on mobile.',
        assigneeId: omar.id,
        statusId: currentStatus.id,
        priority: TaskPriority.high,
      );
      expect(created, isNotNull);
      expect(controller.taskById(created!.id)?.assigneeId, omar.id);

      // Switch to Omar (Team Member)
      await controller.switchDemoUser(omar.id);
      expect(controller.isLeader, isFalse);
      expect(controller.canModifyTaskStatus(created), isTrue);

      // Omar changes task status from Current -> Done (Successful)
      await controller.updateTaskStatus(created.id, doneStatus.id);
      final updatedTask = controller.taskById(created.id)!;
      expect(updatedTask.statusId, doneStatus.id);
      expect(controller.statusById(updatedTask.statusId)!.isCompleted, isTrue);

      controller.dispose();
    });

    test('team can create any custom task status and apply it to tasks',
        () async {
      final repo = LocalWorkspaceRepository();
      final controller = WorkspaceController(injectedRepository: repo);
      await controller.initialize();

      final custom = await controller.createStatus(
        name: 'Waiting for Client',
        colorHex: 0xFF7C3AED,
        iconKey: 'clock',
        isCompleted: false,
      );
      expect(custom, isNotNull);
      expect(
        controller.statuses.any((s) => s.name == 'Waiting for Client'),
        isTrue,
      );

      final task = controller.tasks.first;
      await controller.updateTaskStatus(task.id, custom!.id);
      expect(controller.taskById(task.id)!.statusId, custom.id);

      // Deleting custom status safely migrates tasks to fallback
      final fallback = controller.statuses.firstWhere((s) => s.id != custom.id);
      await controller.deleteStatus(custom.id, fallbackStatusId: fallback.id);
      expect(
        controller.statuses.any((s) => s.id == custom.id),
        isFalse,
      );
      expect(controller.taskById(task.id)!.statusId, fallback.id);

      controller.dispose();
    });

    test('member live status, chat messages, and file sharing work end-to-end',
        () async {
      final repo = LocalWorkspaceRepository();
      final controller = WorkspaceController(injectedRepository: repo);
      await controller.initialize();

      // Update live member status
      await controller.updateMyStatus(
        presence: PresenceStatus.inMeeting,
        currentActivity: 'Sprint sync with product team',
      );
      expect(controller.currentUser!.presence, PresenceStatus.inMeeting);
      expect(
        controller.currentUser!.currentActivity,
        'Sprint sync with product team',
      );

      // Upload a file and share it in a direct message
      final partner = controller.members.last;
      final dm = await controller.openOrCreateDirectChannel(partner.id);
      expect(dm, isNotNull);

      final bytes = Uint8List.fromList(utf8.encode('Release checklist v1'));
      final file = await controller.uploadFile(
        name: 'checklist.txt',
        bytes: bytes,
        mimeType: 'text/plain',
        channelId: dm!.id,
      );
      expect(file, isNotNull);
      expect(file!.textPreview, contains('Release checklist v1'));

      final msg = await controller.sendMessage(
        channelId: dm.id,
        content: 'Sharing the latest checklist!',
        attachment: file,
      );
      expect(msg, isNotNull);
      expect(
        controller.messagesForChannel(dm.id).any(
              (m) => m.attachmentFileId == file.id,
            ),
        isTrue,
      );
      expect(controller.files.any((f) => f.id == file.id), isTrue);

      // Send a voice note and verify duration + audio file linkage
      final voiceBytes = Uint8List.fromList([0, 1, 2, 3, 4, 5, 6, 7]);
      final voiceMsg = await controller.sendVoiceMessage(
        channelId: dm.id,
        fileName: 'voice_update.m4a',
        bytes: voiceBytes,
        mimeType: 'audio/mp4',
        durationSeconds: 12,
      );
      expect(voiceMsg, isNotNull);
      expect(voiceMsg!.isVoice, isTrue);
      expect(voiceMsg.voiceDurationSeconds, 12);
      final storedAudio = controller.fileById(voiceMsg.attachmentFileId!);
      expect(storedAudio, isNotNull);
      expect(storedAudio!.isAudio, isTrue);

      controller.dispose();
    });
  });

  group('TeamPulseApp Widget Tests', () {
    testWidgets('renders all 4 tabs and allows marking a task Done',
        (tester) async {
      final repo = LocalWorkspaceRepository();
      final controller = WorkspaceController(injectedRepository: repo);

      await tester.pumpWidget(TeamPulseApp(controller: controller));
      await tester.pumpAndSettle();

      // Team tab shows live team status board
      expect(find.text('Team Pulse'), findsOneWidget);
      expect(find.text('What Everyone Is Doing'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Omar Farooq'), 200);
      expect(find.text('Omar Farooq'), findsOneWidget);

      // Switch to Tasks tab
      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Team Tasks'), findsOneWidget);
      expect(find.text('Mark Done'), findsWidgets);

      // Mark first open task done in one tap
      await tester.tap(find.text('Mark Done').first);
      await tester.pumpAndSettle();

      // Switch to Chat tab
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Team Chat'), findsOneWidget);
      expect(find.text('# General'), findsOneWidget);

      // Switch to Files tab
      await tester.tap(find.text('Files'));
      await tester.pumpAndSettle();
      expect(find.text('Shared Files'), findsOneWidget);
      expect(find.text('Sprint_12_Release_Notes.md'), findsOneWidget);

      // Clean up
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });
  });
}
