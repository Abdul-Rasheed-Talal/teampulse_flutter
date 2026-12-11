import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_notification.dart';

class NotificationPopupOverlay extends StatefulWidget {
  const NotificationPopupOverlay({
    super.key,
    required this.popupStream,
    required this.onNotificationTap,
    required this.child,
  });

  final Stream<AppNotification> popupStream;
  final void Function(AppNotification notification) onNotificationTap;
  final Widget child;

  @override
  State<NotificationPopupOverlay> createState() =>
      _NotificationPopupOverlayState();
}

class _NotificationPopupOverlayState extends State<NotificationPopupOverlay> {
  StreamSubscription<AppNotification>? _sub;
  AppNotification? _active;
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _sub = widget.popupStream.listen(_showPopup);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _dismissTimer?.cancel();
    super.dispose();
  }

  void _showPopup(AppNotification notification) {
    _dismissTimer?.cancel();
    if (!mounted) return;
    setState(() => _active = notification);
    _dismissTimer = Timer(const Duration(seconds: 4, milliseconds: 500), () {
      if (mounted) setState(() => _active = null);
    });
  }

  void _dismiss() {
    _dismissTimer?.cancel();
    if (mounted) setState(() => _active = null);
  }

  @override
  Widget build(BuildContext context) {
    final current = _active;
    final topPadding = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        widget.child,
        AnimatedPositioned(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          top: current != null ? topPadding + 10 : -140,
          left: 14,
          right: 14,
          child: current == null
              ? const SizedBox.shrink()
              : Dismissible(
                  key: ValueKey(current.id),
                  direction: DismissDirection.up,
                  onDismissed: (_) => _dismiss(),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        final tapped = current;
                        _dismiss();
                        widget.onNotificationTap(tapped);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.popupBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: context.colors.popupBorder,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color:
                                    current.type.color.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                current.type.icon,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          current.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          current.type.label,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    current.body,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: _dismiss,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Colors.white60,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
