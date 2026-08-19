import 'package:flutter/material.dart';

class CampusBadge {
  final String id;
  final String title;
  final IconData iconData;
  final String description;
  final Color color;
  final bool isUnlocked;

  const CampusBadge({
    required this.id,
    required this.title,
    required this.iconData,
    required this.description,
    required this.color,
    required this.isUnlocked,
  });

  static List<CampusBadge> getBadgesForUser({
    required bool isVerified,
    required bool hasHostedEvents,
    required bool isTopSeller,
    required bool hasContributedAcademics,
    required bool isFastResponder,
    required bool hasRoomiePost,
  }) {
    return [
      CampusBadge(
        id: 'verified_student',
        title: 'Verified Student',
        iconData: Icons.verified_user_rounded,
        description: 'Completed Student ID and matriculation verification with Plaza Safety.',
        color: Colors.blue,
        isUnlocked: isVerified,
      ),
      CampusBadge(
        id: 'event_host',
        title: 'Campus Host',
        iconData: Icons.celebration_rounded,
        description: 'Published and organized verified events or workshops on campus.',
        color: Colors.purple,
        isUnlocked: hasHostedEvents,
      ),
      CampusBadge(
        id: 'star_seller',
        title: 'Star Seller',
        iconData: Icons.stars_rounded,
        description: 'Completed 3+ successful deals with a 4.5+ star student rating.',
        color: Colors.amber.shade700,
        isUnlocked: isTopSeller,
      ),
      CampusBadge(
        id: 'study_rep',
        title: 'Academic Contributor',
        iconData: Icons.school_rounded,
        description: 'Contributed verified past questions, exam handouts, or revision summaries.',
        color: Colors.indigo,
        isUnlocked: hasContributedAcademics,
      ),
      CampusBadge(
        id: 'fast_responder',
        title: 'Fast Responder',
        iconData: Icons.bolt_rounded,
        description: 'Typically replies to campus inquiries and offers in under 15 minutes.',
        color: Colors.green,
        isUnlocked: isFastResponder,
      ),
      CampusBadge(
        id: 'roomie_star',
        title: 'Roommate Match',
        iconData: Icons.handshake_outlined,
        description: 'Active member of the Roommate Finder community with high compatibility.',
        color: Colors.teal,
        isUnlocked: hasRoomiePost,
      ),
    ];
  }
}
