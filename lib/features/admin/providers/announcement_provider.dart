import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/campus_announcement.dart';

final _seedAnnouncements = <CampusAnnouncement>[
  CampusAnnouncement(
    id: 'ann-1',
    title: 'Semester Revision Handouts Live',
    message: 'Faculty of Science & Art past questions and revision packs are now uploaded on the Academics tab.',
    priority: AnnouncementPriority.info,
    category: 'Academics',
    actionUrl: '/academics',
    actionLabel: 'View Materials',
    createdAt: DateTime.now().subtract(const Duration(hours: 3)),
    displayOrder: 1,
  ),
  CampusAnnouncement(
    id: 'ann-2',
    title: 'Hostel Safety & Verification Advisory',
    message: 'Always transact with Verified Students. Report unverified lodge caretaker demands immediately.',
    priority: AnnouncementPriority.alert,
    category: 'Safety',
    actionUrl: '/verification',
    actionLabel: 'Get Verified',
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    displayOrder: 2,
    isPinned: true,
  ),
  CampusAnnouncement(
    id: 'ann-3',
    title: 'Campus Market Day This Saturday',
    message: 'The weekly campus flea market is back. Sell your items, grab deals, and connect with fellow students.',
    priority: AnnouncementPriority.info,
    category: 'Events',
    actionUrl: '/events',
    actionLabel: 'See Events',
    createdAt: DateTime.now().subtract(const Duration(hours: 6)),
    displayOrder: 3,
  ),
];

class AnnouncementNotifier extends StateNotifier<List<CampusAnnouncement>> {
  AnnouncementNotifier() : super(_seedAnnouncements);

  void addAnnouncement({
    required String title,
    required String message,
    required AnnouncementPriority priority,
    required String category,
    String? actionUrl,
    String? actionLabel,
    DateTime? scheduledStart,
    DateTime? scheduledEnd,
    String? targetAudience,
  }) {
    final maxOrder = state.isEmpty ? 0 : state.map((a) => a.displayOrder).reduce((a, b) => a > b ? a : b);
    final newAnn = CampusAnnouncement(
      id: 'ann-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      message: message,
      priority: priority,
      category: category,
      actionUrl: actionUrl,
      actionLabel: actionLabel,
      createdAt: DateTime.now(),
      displayOrder: maxOrder + 1,
      scheduledStart: scheduledStart,
      scheduledEnd: scheduledEnd,
      targetAudience: targetAudience,
    );
    state = [newAnn, ...state];
  }

  void toggleActive(String id) {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(isActive: !a.isActive) else a
    ];
  }

  void togglePinned(String id) {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(isPinned: !a.isPinned) else a.copyWith(isPinned: false)
    ];
  }

  void reorder(String id, int newOrder) {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(displayOrder: newOrder) else a
    ];
  }

  void incrementImpressions(String id) {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(impressionCount: a.impressionCount + 1) else a
    ];
  }

  void updateSchedule(String id, DateTime? start, DateTime? end) {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(scheduledStart: start, scheduledEnd: end) else a
    ];
  }

  void updateTargetAudience(String id, String? audience) {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(targetAudience: audience) else a
    ];
  }

  void deleteAnnouncement(String id) {
    state = state.where((a) => a.id != id).toList();
  }
}

final announcementsProvider =
    StateNotifierProvider<AnnouncementNotifier, List<CampusAnnouncement>>((ref) {
  return AnnouncementNotifier();
});

final activeAnnouncementsProvider = Provider<List<CampusAnnouncement>>((ref) {
  final all = ref.watch(announcementsProvider);
  final now = DateTime.now();
  final filtered = all.where((a) {
    if (!a.isActive) return false;
    if (a.scheduledStart != null && now.isBefore(a.scheduledStart!)) return false;
    if (a.scheduledEnd != null && now.isAfter(a.scheduledEnd!)) return false;
    return true;
  }).toList();

  // Sort: pinned first, then by displayOrder ascending
  filtered.sort((a, b) {
    if (a.isPinned && !b.isPinned) return -1;
    if (!a.isPinned && b.isPinned) return 1;
    return a.displayOrder.compareTo(b.displayOrder);
  });

  return filtered;
});
