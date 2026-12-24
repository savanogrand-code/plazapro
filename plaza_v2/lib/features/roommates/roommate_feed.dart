import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/models/social.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';

typedef RoommateQuery = ({bool? hasRoom, String? gender});

final roommateFeedProvider = AsyncNotifierProvider.family<FeedNotifier<RoommatePost>, Feed<RoommatePost>, RoommateQuery>((q) => FeedNotifier((ref) {
      final repo = ref.watch(socialRepoProvider);
      return (
        name: q.hasRoom == null && q.gender == null ? 'roommates.${repo.campusId}.all' : null,
        rows: (from) => repo.roommates(hasRoom: q.hasRoom, gender: q.gender, from: from),
      );
    }, read: RoommatePost.fromJson, id: (p) => p.id, owner: (p) => p.userId));
