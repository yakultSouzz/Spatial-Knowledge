class Structure {
  final int? id;
  final String name;
  final String kind;
  final DateTime createdAt;
  final DateTime updatedAt;

  Structure({
    this.id,
    required this.name,
    this.kind = 'building',
    required this.createdAt,
    required this.updatedAt,
  });

  factory Structure.fromMap(Map<String, dynamic> map) {
    return Structure(
      id: map['id'] as int?,
      name: map['name'] as String,
      kind: (map['kind'] as String?) ?? 'building',
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'kind': kind,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Structure copyWith({
    int? id,
    String? name,
    String? kind,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Structure(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
