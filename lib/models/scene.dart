class Scene {
  final int? id;
  final String name;
  final String imagePath;
  final DateTime createdAt;
  final String type;          // 'image' | 'environment'
  final double? width;        // ambiente apenas
  final double? depth;        // ambiente apenas
  final double? height;       // ambiente apenas

  Scene({
    this.id,
    required this.name,
    required this.imagePath,
    required this.createdAt,
    this.type = 'image',
    this.width,
    this.depth,
    this.height,
  });

  factory Scene.fromMap(Map<String, dynamic> map) {
    return Scene(
      id: map['id'] as int?,
      name: map['name'] as String,
      imagePath: map['image_path'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      type: (map['type'] as String?) ?? 'image',
      width: (map['width'] as num?)?.toDouble(),
      depth: (map['depth'] as num?)?.toDouble(),
      height: (map['height'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'image_path': imagePath,
      'created_at': createdAt.toIso8601String(),
      'type': type,
      'width': width,
      'depth': depth,
      'height': height,
    };
  }

  Scene copyWith({
    int? id,
    String? name,
    String? imagePath,
    DateTime? createdAt,
    String? type,
    double? width,
    double? depth,
    double? height,
  }) {
    return Scene(
      id: id ?? this.id,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      createdAt: createdAt ?? this.createdAt,
      type: type ?? this.type,
      width: width ?? this.width,
      depth: depth ?? this.depth,
      height: height ?? this.height,
    );
  }
}
