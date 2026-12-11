import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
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
    return AnimatedBuilder(
      animation: Listenable.merge([_controller, ThemeController.instance]),
      builder: (context, _) {
        return MaterialApp(
          title: 'TeamPulse',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeController.instance.mode,
          home: switch (_controller.mode) {
            WorkspaceMode.loading => const _LoadingScreen(),
            WorkspaceMode.unauthenticated =>
              AuthScreen(controller: _controller),
            WorkspaceMode.authenticated => HomeShell(controller: _controller),
            WorkspaceMode.error => _ConnectionErrorScreen(
                message: _controller.errorMessage ??
                    'Could not connect to your workspace.',
                onRetry: _controller.initialize,
                onSignOut: _controller.signOut,
              ),
          },
        );
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Connecting to TeamPulse...',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: c.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionErrorScreen extends StatelessWidget {
  const _ConnectionErrorScreen({
    required this.message,
    required this.onRetry,
    required this.onSignOut,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: c.danger.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.cloud_off_rounded,
                      color: c.danger,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Connection Issue',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: c.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 19),
                      label: const Text('Retry Connection'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: onSignOut,
                      child: const Text('Back to Sign In'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
