import 'package:flutter/material.dart';
import '../../auth/models/user_profile.dart';
import '../../../shared/widgets/universal_share_sheet.dart';
import '../../../core/constants/app_constants.dart';

class ProfileShareDialog {
  static Future<void> show(BuildContext context, UserProfile profile) {
    final displayName = profile.fullName ?? 'Campus Student';
    final campusTag = (profile.campusId ?? 'campus').toUpperCase();
    final roleText = profile.role == 'landlord'
        ? 'Verified Host / Agent • $campusTag'
        : 'Student Creator • $campusTag Campus';

    return UniversalShareSheet.show(
      context,
      title: displayName,
      subtitle: roleText,
      categoryLabel: 'Verified Profile',
      categoryColor: Colors.blue,
      imageUrl: profile.avatarUrl,
      deepLink: '${AppConstants.webAppUrl}/profile/${profile.id}',
      shareText: 'Connect with $displayName on Plaza Campus Hub: ${AppConstants.webAppUrl}/profile/${profile.id}',
    );
  }
}
