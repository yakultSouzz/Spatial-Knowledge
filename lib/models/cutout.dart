class Cutout {
  final int? id;
  final String name;
  final String imagePath;
  final String category;
  final double aspect;
  final DateTime createdAt;

  Cutout({
    this.id,
    required this.name,
    required this.imagePath,
    this.category = 'prop',
    required this.aspect,
    required this.createdAt,
  });

  factory Cutout.fromMap(Map<String, dynamic> map) {
    return Cutout(
      id: map['id'] as int?,
      name: map['name'] as String,
      imagePath: map['image_path'] as String,
      category: (map['category'] as String?) ?? 'prop',
      aspect: (map['aspect'] as num?)?.toDouble() ?? 1.0,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'image_path': imagePath,
      'category': category,
      'aspect': aspect,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Cutout copyWith({
    int? id,
    String? name,
    String? imagePath,
    String? category,
    double? aspect,
    DateTime? createdAt,
  }) {
    return Cutout(
      id: id ?? this.id,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      category: category ?? this.category,
      aspect: aspect ?? this.aspect,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
