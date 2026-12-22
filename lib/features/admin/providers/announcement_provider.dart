import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import '../models/campus_announcement.dart';
import 'admin_campus_provider.dart';

final announcementsStreamProvider = StreamProvider.autoDispose<List<CampusAnnouncement>>((ref) {
  return Supabase.instance.client
      .from('campus_announcements')
      .stream(primaryKey: ['id'])
      .order('display_order', ascending: true)
      .map((data) => data.map((json) => CampusAnnouncement.fromJson(json)).toList());
});

class AnnouncementNotifier extends StateNotifier<List<CampusAnnouncement>> {
  final SupabaseClient _supabase;
  AnnouncementNotifier(this._supabase) : super([]) {
    fetchAnnouncements();
  }

  Future<void> fetchAnnouncements() async {
    try {
      final res = await _supabase
          .from('campus_announcements')
          .select()
          .order('display_order', ascending: true);
      state = (res as List).map((json) => CampusAnnouncement.fromJson(json)).toList();
    } catch (_) {}
  }

  Future<void> addAnnouncement({
    required String title,
    required String message,
    required AnnouncementPriority priority,
    required String category,
    String? actionUrl,
    String? actionLabel,
    DateTime? scheduledStart,
    DateTime? scheduledEnd,
    String? targetAudience,
    String? campusId,
  }) async {
    final maxOrder = state.isEmpty ? 0 : state.map((a) => a.displayOrder).reduce((a, b) => a > b ? a : b);
    try {
      final insertData = <String, dynamic>{
        'title': title,
        'message': message,
        'priority': priority.name,
        'category': category,
        'action_url': actionUrl,
        'action_label': actionLabel,
        'display_order': maxOrder + 1,
        'is_pinned': false,
        'scheduled_start': scheduledStart?.toIso8601String(),
        'scheduled_end': scheduledEnd?.toIso8601String(),
        'target_audience': targetAudience,
        'campus_id': campusId, // sent even when null (every campus): the column defaults to fulafia
      };

      final res = await _supabase.from('campus_announcements').insert(insertData).select().single();

      final created = CampusAnnouncement.fromJson(res);
      state = [created, ...state];
    } catch (_) {
      // Optimistic fallback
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
        campusId: campusId,
      );
      state = [newAnn, ...state];
    }
  }

  Future<void> toggleActive(String id) async {
    final item = state.firstWhere((a) => a.id == id, orElse: () => state.first);
    final newActive = !item.isActive;
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(isActive: newActive) else a
    ];
    try {
      await _supabase.from('campus_announcements').update({'is_active': newActive}).eq('id', id);
    } catch (_) {}
  }

  Future<void> togglePinned(String id) async {
    final item = state.firstWhere((a) => a.id == id, orElse: () => state.first);
    final newPinned = !item.isPinned;
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(isPinned: newPinned) else a.copyWith(isPinned: false)
    ];
    try {
      await _supabase.from('campus_announcements').update({'is_pinned': newPinned}).eq('id', id);
    } catch (_) {}
  }

  Future<void> reorder(String id, int newOrder) async {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(displayOrder: newOrder) else a
    ];
    try {
      await _supabase.from('campus_announcements').update({'display_order': newOrder}).eq('id', id);
    } catch (_) {}
  }

  Future<void> incrementImpressions(String id) async {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(impressionCount: a.impressionCount + 1) else a
    ];
  }

  Future<void> deleteAnnouncement(String id) async {
    state = state.where((a) => a.id != id).toList();
    try {
      await _supabase.from('campus_announcements').delete().eq('id', id);
    } catch (_) {}
  }
}

final announcementsProvider =
    StateNotifierProvider<AnnouncementNotifier, List<CampusAnnouncement>>((ref) {
  return AnnouncementNotifier(Supabase.instance.client);
});

/// Announcements people on the chosen campus see, including those for every campus.
final adminAnnouncementsProvider = Provider<List<CampusAnnouncement>>((ref) {
  final campus = ref.watch(adminCampusProvider);
  final all = ref.watch(announcementsProvider);
  return campus == null ? all : all.where((a) => a.campusId == null || a.campusId == 'all' || a.campusId == campus).toList();
});

final activeAnnouncementsProvider = Provider<List<CampusAnnouncement>>((ref) {
  final all = ref.watch(announcementsProvider);
  final activeCampus = ref.watch(activeCampusProvider);
  final now = DateTime.now();
  final filtered = all.where((a) {
    if (!a.isActive) return false;
    if (a.campusId != null && a.campusId != 'all' && a.campusId != activeCampus.id) return false;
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
