import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/app_notification.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _prefSystemKey = 'teampulse_system_notifications_enabled';
  static const _prefPopupKey = 'teampulse_popup_notifications_enabled';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final _popupController = StreamController<AppNotification>.broadcast();
  final _tapPayloadController =
      StreamController<Map<String, dynamic>>.broadcast();

  bool _initialized = false;
  bool _systemEnabled = true;
  bool _popupEnabled = true;
  int _nextId = 1000;

  bool get systemNotificationsEnabled => _systemEnabled;
  bool get inAppPopupsEnabled => _popupEnabled;

  Stream<AppNotification> get popupStream => _popupController.stream;
  Stream<Map<String, dynamic>> get tapPayloadStream =>
      _tapPayloadController.stream;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      _systemEnabled = prefs.getBool(_prefSystemKey) ?? true;
      _popupEnabled = prefs.getBool(_prefPopupKey) ?? true;
    } catch (_) {}

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          final raw = response.payload;
          if (raw == null || raw.isEmpty) return;
          try {
            final decoded = jsonDecode(raw) as Map<String, dynamic>;
            if (!_tapPayloadController.isClosed) {
              _tapPayloadController.add(decoded);
            }
          } catch (_) {}
        },
      );

      // Explicitly register high-importance Android heads-up channels so
      // Android displays floating banner notifications with sound & vibration.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        if (android != null) {
          const channels = [
            AndroidNotificationChannel(
              'teampulse_chat',
              'Team Chat & Voice Notes',
              description:
                  'Instant alerts for team messages, direct messages, and voice notes',
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
            AndroidNotificationChannel(
              'teampulse_announcements',
              'Team Announcements',
              description: 'High-priority announcements from your team leader',
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
            AndroidNotificationChannel(
              'teampulse_tasks',
              'Task Updates & Assignments',
              description:
                  'Alerts when tasks are assigned, updated, or commented on',
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
            AndroidNotificationChannel(
              'teampulse_files',
              'Shared Files',
              description: 'Alerts when teammates share files',
              importance: Importance.high,
              playSound: true,
            ),
            AndroidNotificationChannel(
              'teampulse_projects',
              'Project Ideas & Discussions',
              description:
                  'Alerts for new project spaces, future ideas, and discussion replies',
              importance: Importance.high,
              playSound: true,
            ),
            AndroidNotificationChannel(
              'teampulse_updates',
              'App Updates',
              description: 'Alerts when a new TeamPulse app update is ready',
              importance: Importance.max,
              playSound: true,
            ),
          ];
          for (final ch in channels) {
            await android.createNotificationChannel(ch);
          }
        }
      }
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  Future<bool> areSystemPermissionsGranted() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return (await android?.areNotificationsEnabled()) ?? true;
      }
    } catch (_) {}
    return true;
  }

  Future<bool> requestPermissions() async {
    try {
      if (kIsWeb) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
                WebFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
        return granted ?? false;
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
        return granted ?? true;
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        return granted ?? false;
      }
    } catch (_) {}
    return false;
  }

  Future<void> setSystemNotificationsEnabled(bool enabled) async {
    _systemEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefSystemKey, enabled);
    } catch (_) {}
    if (enabled) {
      await requestPermissions();
    }
  }

  Future<void> setInAppPopupsEnabled(bool enabled) async {
    _popupEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefPopupKey, enabled);
    } catch (_) {}
  }

  /// Displays both an instant in-app floating popup banner AND a native OS
  /// heads-up push notification (Android / iOS / Web).
  Future<void> dispatch(AppNotification notification) async {
    if (_popupEnabled && !_popupController.isClosed) {
      _popupController.add(notification);
    }

    if (!_systemEnabled) return;

    try {
      final (channelId, channelName, channelDesc) = switch (notification.type) {
        NotificationType.message || NotificationType.voice => (
            'teampulse_chat',
            'Team Chat & Voice Notes',
            'Instant alerts for team messages, direct messages, and voice notes',
          ),
        NotificationType.announcement => (
            'teampulse_announcements',
            'Team Announcements',
            'High-priority announcements from your team leader',
          ),
        NotificationType.taskAssigned ||
        NotificationType.taskStatus ||
        NotificationType.taskComment =>
          (
            'teampulse_tasks',
            'Task Updates & Assignments',
            'Alerts when tasks are assigned, updated, or commented on',
          ),
        NotificationType.fileShared => (
            'teampulse_files',
            'Shared Files',
            'Alerts when teammates share files',
          ),
        NotificationType.projectUpdate => (
            'teampulse_projects',
            'Project Ideas & Discussions',
            'Alerts for new project spaces, future ideas, and discussion replies',
          ),
        NotificationType.appUpdate => (
            'teampulse_updates',
            'App Updates',
            'Alerts when a new TeamPulse app update is ready',
          ),
      };

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDesc,
        importance: Importance.max,
        priority: Priority.high,
        ticker: notification.title,
        enableVibration: true,
        playSound: true,
        visibility: NotificationVisibility.public,
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      final payload = jsonEncode({
        'id': notification.id,
        'type': notification.type.dbValue,
        'reference_id': notification.referenceId,
      });

      _nextId = (_nextId + 1) % 100000;
      await _plugin.show(
        id: _nextId,
        title: notification.title,
        body: notification.body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('System notification display skipped: $e');
    }
  }
}
