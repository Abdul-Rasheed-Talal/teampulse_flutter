import 'package:flutter/material.dart';

import 'app.dart';
import 'core/services/notification_service.dart';
import 'core/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.instance.load();
  await NotificationService.instance.initialize();
  runApp(const TeamPulseApp());
}
