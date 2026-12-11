import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/team_member.dart';

class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.member,
    this.radius = 20,
    this.showPresence = true,
  });

  final TeamMember member;
  final double radius;
  final bool showPresence;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkMode;
    final dotSize = (radius * 0.56).clamp(10.0, 14.0);
    final fgColor = isDark
        ? Color.lerp(member.avatarColor, Colors.white, 0.28)!
        : member.avatarColor;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor:
              member.avatarColor.withValues(alpha: isDark ? 0.26 : 0.14),
          child: Text(
            member.initials,
            style: TextStyle(
              color: fgColor,
              fontWeight: FontWeight.w700,
              fontSize: radius * 0.72,
            ),
          ),
        ),
        if (showPresence)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: member.presence.color,
                shape: BoxShape.circle,
                border: Border.all(color: c.avatarDotBorder, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
