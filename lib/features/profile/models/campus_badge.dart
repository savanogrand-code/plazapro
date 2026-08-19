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

  static List<CampusBadge> get allBadges => [
    const CampusBadge(
      id: 'verified_student',
      title: 'Verified Student',
      iconData: Icons.verified_user_rounded,
      description: 'Completed Student ID and matriculation verification with Plaza Safety.',
      color: Colors.blue,
      isUnlocked: false,
    ),
    const CampusBadge(
      id: 'star_seller',
      title: 'Star Seller',
      iconData: Icons.stars_rounded,
      description: 'Completed successful marketplace transactions with high student ratings.',
      color: Colors.amber,
      isUnlocked: false,
    ),
    const CampusBadge(
      id: 'early_adopter',
      title: 'Campus Pioneer',
      iconData: Icons.rocket_launch_rounded,
      description: 'Joined Plaza in the founding cohort and shaped campus trade.',
      color: Colors.purple,
      isUnlocked: false,
    ),
    const CampusBadge(
      id: 'event_host',
      title: 'Campus Host',
      iconData: Icons.celebration_rounded,
      description: 'Published and organized verified events or workshops on campus.',
      color: Colors.pinkAccent,
      isUnlocked: false,
    ),
    const CampusBadge(
      id: 'study_rep',
      title: 'Academic Contributor',
      iconData: Icons.school_rounded,
      description: 'Contributed verified past questions, exam handouts, or revision summaries.',
      color: Colors.indigo,
      isUnlocked: false,
    ),
    const CampusBadge(
      id: 'fast_responder',
      title: 'Fast Responder',
      iconData: Icons.bolt_rounded,
      description: 'Typically replies to campus inquiries and offers in under 15 minutes.',
      color: Colors.green,
      isUnlocked: false,
    ),
    const CampusBadge(
      id: 'roomie_star',
      title: 'Roommate Match',
      iconData: Icons.handshake_outlined,
      description: 'Active member of the Roommate Finder community with high compatibility.',
      color: Colors.teal,
      isUnlocked: false,
    ),
    const CampusBadge(
      id: 'top_rated',
      title: 'Top Rated Creator',
      iconData: Icons.workspace_premium_rounded,
      description: 'Consistently maintains a 4.9+ star community reputation across services.',
      color: Colors.orange,
      isUnlocked: false,
    ),
  ];

  static List<CampusBadge> getBadgesWithUnlockedList(
    List<String> unlockedBadgeIds, {
    bool isVerified = false,
  }) {
    return allBadges.map((badge) {
      final isUnlocked = unlockedBadgeIds.contains(badge.id) ||
          (badge.id == 'verified_student' && isVerified);
      return CampusBadge(
        id: badge.id,
        title: badge.title,
        iconData: badge.iconData,
        description: badge.description,
        color: badge.color,
        isUnlocked: isUnlocked,
      );
    }).toList();
  }

  static List<CampusBadge> getBadgesForUser({
    required bool isVerified,
    required bool hasHostedEvents,
    required bool isTopSeller,
    required bool hasContributedAcademics,
    required bool isFastResponder,
    required bool hasRoomiePost,
  }) {
    final unlocked = <String>[];
    if (isVerified) unlocked.add('verified_student');
    if (hasHostedEvents) unlocked.add('event_host');
    if (isTopSeller) unlocked.add('star_seller');
    if (hasContributedAcademics) unlocked.add('study_rep');
    if (isFastResponder) unlocked.add('fast_responder');
    if (hasRoomiePost) unlocked.add('roomie_star');
    return getBadgesWithUnlockedList(unlocked, isVerified: isVerified);
  }
}
