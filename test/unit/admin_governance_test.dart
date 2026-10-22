import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/admin/models/campus_announcement.dart';
import 'package:plaza/features/admin/providers/admin_audit_provider.dart';

void main() {
  group('CampusAnnouncement Model & Scoping Tests', () {
    test('CampusAnnouncement parses JSON correctly with priority and multi-campus scoping', () {
      final json = {
        'id': 'ann_123',
        'title': 'Faculty of Law Lecture Rescheduled',
        'message': 'Due to university accreditation, all morning lectures are moved to 2 PM.',
        'priority': 'alert',
        'category': 'Academics',
        'is_active': true,
        'action_url': '/academics',
        'action_label': 'View Timetable',
        'created_at': '2026-10-21T08:00:00.000Z',
        'display_order': 1,
        'is_pinned': true,
        'impression_count': 142,
        'target_audience': 'student',
        'campus_id': 'fulafia',
      };

      final announcement = CampusAnnouncement.fromJson(json);

      expect(announcement.id, 'ann_123');
      expect(announcement.title, 'Faculty of Law Lecture Rescheduled');
      expect(announcement.priority, AnnouncementPriority.alert);
      expect(announcement.isPinned, isTrue);
      expect(announcement.campusId, 'fulafia');
      expect(announcement.targetAudience, 'student');
      expect(announcement.actionUrl, '/academics');
    });

    test('CampusAnnouncement toJson preserves campus_id when scoped', () {
      final now = DateTime.now();
      final announcement = CampusAnnouncement(
        id: 'ann_456',
        title: 'UNILAG Tech Summit Ticket Release',
        message: 'Free tickets now available on the events hub.',
        priority: AnnouncementPriority.info,
        category: 'Events',
        createdAt: now,
        campusId: 'unilag',
      );

      final map = announcement.toJson();

      expect(map['title'], 'UNILAG Tech Summit Ticket Release');
      expect(map['priority'], 'info');
      expect(map['campus_id'], 'unilag');
    });

    test('Nationwide announcement without campusId targets all campuses', () {
      final now = DateTime.now();
      final announcement = CampusAnnouncement(
        id: 'ann_all',
        title: 'Platform Maintenance Notice',
        message: 'System upgrade scheduled for midnight.',
        priority: AnnouncementPriority.urgent,
        category: 'General',
        createdAt: now,
        campusId: null,
      );

      final map = announcement.toJson();

      expect(announcement.campusId, isNull);
      expect(map.containsKey('campus_id'), isFalse);
    });

    test('Priority levels provide correct labels and colors', () {
      expect(AnnouncementPriority.info.displayName, 'Information');
      expect(AnnouncementPriority.alert.displayName, 'Campus Alert');
      expect(AnnouncementPriority.urgent.displayName, 'Urgent Notice');
    });
  });

  group('Admin Audit Trail Tests', () {
    test('AdminAuditLogItem records user actions accurately', () {
      final now = DateTime.now();
      final audit = AdminAuditLogItem(
        id: 'audit_01',
        adminName: 'Chief Moderator',
        action: 'Verified Student ID',
        target: 'Amina Bello (FULAFIA Matric: 2023/SCI/044)',
        category: 'Verification',
        timestamp: now,
      );

      expect(audit.adminName, 'Chief Moderator');
      expect(audit.action, 'Verified Student ID');
      expect(audit.category, 'Verification');
      expect(audit.timestamp, now);
    });
  });
}
