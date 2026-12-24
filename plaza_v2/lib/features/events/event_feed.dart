import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/models/social.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';

/// Coming events, by category. Apart from the screens, so Home can show some without loading those.
final eventFeedProvider = AsyncNotifierProvider.family<FeedNotifier<CampusEvent>, Feed<CampusEvent>, String?>((c) => FeedNotifier((ref) {
      final repo = ref.watch(socialRepoProvider);
      return (name: 'events.${repo.campusId}.${c ?? 'all'}', rows: (from) => repo.events(category: c, from: from));
    }, read: CampusEvent.fromJson, id: (e) => e.id, owner: (e) => e.organizerId));
