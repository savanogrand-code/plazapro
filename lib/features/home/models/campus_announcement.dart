import 'package:flutter/material.dart';

enum AnnouncementPriority {
  info,
  alert,
  urgent;

  String get displayName {
    switch (this) {
      case AnnouncementPriority.info:
        return 'Information';
      case AnnouncementPriority.alert:
        return 'Campus Alert';
      case AnnouncementPriority.urgent:
        return 'Urgent Notice';
    }
  }

  Color get color {
    switch (this) {
      case AnnouncementPriority.info:
        return Colors.blue;
      case AnnouncementPriority.alert:
        return Colors.orange;
      case AnnouncementPriority.urgent:
        return Colors.redAccent;
    }
  }

  IconData get icon {
    switch (this) {
      case AnnouncementPriority.info:
        return Icons.info_outline_rounded;
      case AnnouncementPriority.alert:
        return Icons.warning_amber_rounded;
      case AnnouncementPriority.urgent:
        return Icons.campaign_rounded;
    }
  }
}

class CampusAnnouncement {
  final String id;
  final String title;
  final String message;
  final AnnouncementPriority priority;
  final String category;
  final bool isActive;
  final String? actionUrl;
  final String? actionLabel;
  final DateTime createdAt;
  final int displayOrder;
  final bool isPinned;
  final DateTime? scheduledStart;
  final DateTime? scheduledEnd;
  final int impressionCount;
  final String? targetAudience;
  final String? campusId;

  const CampusAnnouncement({
    required this.id,
    required this.title,
    required this.message,
    this.priority = AnnouncementPriority.info,
    this.category = 'General',
    this.isActive = true,
    this.actionUrl,
    this.actionLabel,
    required this.createdAt,
    this.displayOrder = 0,
    this.isPinned = false,
    this.scheduledStart,
    this.scheduledEnd,
    this.impressionCount = 0,
    this.targetAudience,
    this.campusId,
  });

  factory CampusAnnouncement.fromJson(Map<String, dynamic> json) {
    AnnouncementPriority pri = AnnouncementPriority.info;
    final priStr = json['priority'] as String? ?? 'info';
    if (priStr == 'urgent') {
      pri = AnnouncementPriority.urgent;
    } else if (priStr == 'alert') {
      pri = AnnouncementPriority.alert;
    }

    return CampusAnnouncement(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      priority: pri,
      category: json['category'] as String? ?? 'General',
      isActive: json['is_active'] as bool? ?? true,
      actionUrl: json['action_url'] as String?,
      actionLabel: json['action_label'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      displayOrder: json['display_order'] as int? ?? 0,
      isPinned: json['is_pinned'] as bool? ?? false,
      scheduledStart: json['scheduled_start'] != null
          ? DateTime.tryParse(json['scheduled_start'] as String)
          : null,
      scheduledEnd: json['scheduled_end'] != null
          ? DateTime.tryParse(json['scheduled_end'] as String)
          : null,
      impressionCount: json['impression_count'] as int? ?? 0,
      targetAudience: json['target_audience'] as String?,
      campusId: json['campus_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'priority': priority.name,
      'category': category,
      'is_active': isActive,
      'action_url': actionUrl,
      'action_label': actionLabel,
      'created_at': createdAt.toIso8601String(),
      'display_order': displayOrder,
      'is_pinned': isPinned,
      'scheduled_start': scheduledStart?.toIso8601String(),
      'scheduled_end': scheduledEnd?.toIso8601String(),
      'impression_count': impressionCount,
      'target_audience': targetAudience,
      if (campusId != null) 'campus_id': campusId,
    };
  }

  CampusAnnouncement copyWith({
    String? id,
    String? title,
    String? message,
    AnnouncementPriority? priority,
    String? category,
    bool? isActive,
    String? actionUrl,
    String? actionLabel,
    DateTime? createdAt,
    int? displayOrder,
    bool? isPinned,
    DateTime? scheduledStart,
    DateTime? scheduledEnd,
    int? impressionCount,
    String? targetAudience,
    String? campusId,
  }) {
    return CampusAnnouncement(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      priority: priority ?? this.priority,
      category: category ?? this.category,
      isActive: isActive ?? this.isActive,
      actionUrl: actionUrl ?? this.actionUrl,
      actionLabel: actionLabel ?? this.actionLabel,
      createdAt: createdAt ?? this.createdAt,
      displayOrder: displayOrder ?? this.displayOrder,
      isPinned: isPinned ?? this.isPinned,
      scheduledStart: scheduledStart ?? this.scheduledStart,
      scheduledEnd: scheduledEnd ?? this.scheduledEnd,
      impressionCount: impressionCount ?? this.impressionCount,
      targetAudience: targetAudience ?? this.targetAudience,
      campusId: campusId ?? this.campusId,
    );
  }
}
