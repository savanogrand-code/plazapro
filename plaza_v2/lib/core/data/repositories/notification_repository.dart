import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification.dart';

class NotificationRepository {
  NotificationRepository(this._db);
  final SupabaseClient _db;
  String? get _uid => _db.auth.currentUser?.id;

  /// Live inbox (newest 60) via Supabase Realtime.
  Stream<List<PlazaNotification>> watch() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _db
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('created_at')
        .limit(60)
        .map((rows) => rows.map(PlazaNotification.fromJson).toList());
  }

  Future<void> markRead(String id) => _db.from('notifications').update({'is_read': true}).eq('id', id);

  Future<void> markAllRead() async {
    final uid = _uid;
    if (uid == null) return;
    await _db.from('notifications').update({'is_read': true}).eq('user_id', uid).eq('is_read', false);
  }

  Future<void> delete(String id) => _db.from('notifications').delete().eq('id', id);

  Future<void> setEnabled(bool on) async {
    final uid = _uid;
    if (uid == null) return;
    await _db.from('profiles').update({'notifications_enabled': on}).eq('id', uid);
  }
}
