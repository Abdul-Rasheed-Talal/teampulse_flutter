import 'package:flutter/material.dart';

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
    final dotSize = (radius * 0.56).clamp(10.0, 14.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: member.avatarColor.withValues(alpha: 0.14),
          child: Text(
            member.initials,
            style: TextStyle(
              color: member.avatarColor,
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
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
