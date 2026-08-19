class SavedCollection {
  final String id;
  final String userId;
  final String name;
  final int colorIndex;
  final String iconName;
  final DateTime createdAt;

  SavedCollection({
    required this.id,
    required this.userId,
    required this.name,
    this.colorIndex = 0,
    this.iconName = 'folder',
    required this.createdAt,
  });

  factory SavedCollection.fromJson(Map<String, dynamic> json) {
    return SavedCollection(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      colorIndex: json['color_index'] as int? ?? 0,
      iconName: json['icon_name'] as String? ?? 'folder',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
