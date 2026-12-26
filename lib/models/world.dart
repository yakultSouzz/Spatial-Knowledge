class World {
  final int? id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;

  World({
    this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  factory World.fromMap(Map<String, dynamic> map) {
    return World(
      id: map['id'] as int?,
      name: map['name'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  World copyWith({int? id, String? name, DateTime? updatedAt}) {
    return World(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
