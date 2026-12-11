import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'state/workspace_controller.dart';
import 'ui/screens/auth_screen.dart';
import 'ui/screens/home_shell.dart';

class TeamPulseApp extends StatefulWidget {
  const TeamPulseApp({super.key, this.controller});

  final WorkspaceController? controller;

  @override
  State<TeamPulseApp> createState() => _TeamPulseAppState();
}

class _TeamPulseAppState extends State<TeamPulseApp> {
  late final WorkspaceController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? WorkspaceController();
    _controller.initialize();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TeamPulse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return switch (_controller.mode) {
            WorkspaceMode.loading => const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            WorkspaceMode.authRequired => AuthScreen(controller: _controller),
            WorkspaceMode.localDemo ||
            WorkspaceMode.supabaseLive =>
              HomeShell(controller: _controller),
          };
        },
      ),
    );
  }
}
