class Scene {
  final int? id;
  final String name;
  final String imagePath;
  final DateTime createdAt;
  final bool is360;

  Scene({
    this.id,
    required this.name,
    required this.imagePath,
    required this.createdAt,
    this.is360 = false,
  });

  factory Scene.fromMap(Map<String, dynamic> map) {
    return Scene(
      id: map['id'] as int?,
      name: map['name'] as String,
      imagePath: map['image_path'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      is360: (map['is360'] as int? ?? 0) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'image_path': imagePath,
      'created_at': createdAt.toIso8601String(),
      'is360': is360 ? 1 : 0,
    };
  }
}
