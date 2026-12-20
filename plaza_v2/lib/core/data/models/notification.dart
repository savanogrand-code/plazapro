class PlazaNotification {
  PlazaNotification({required this.id, required this.type, required this.title, required this.body, required this.data, required this.isRead, required this.createdAt});
  final String id, type, title, body;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime createdAt;

  String? get route => data['route'] as String?;

  factory PlazaNotification.fromJson(Map<String, dynamic> j) => PlazaNotification(
        id: j['id'] as String,
        type: (j['type'] as String?) ?? 'general',
        title: (j['title'] as String?) ?? 'Plaza',
        body: (j['body'] as String?) ?? '',
        data: j['data'] is Map ? Map<String, dynamic>.from(j['data'] as Map) : const {},
        isRead: j['is_read'] == true,
        createdAt: DateTime.tryParse('${j['created_at']}')?.toLocal() ?? DateTime.now(),
      );
}
