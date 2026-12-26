class Folder {
  final int? id;
  final int worldId;
  final int? parentId;
  final String name;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  Folder({
    this.id,
    required this.worldId,
    this.parentId,
    required this.name,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Folder.fromMap(Map<String, dynamic> map) {
    return Folder(
      id: map['id'] as int?,
      worldId: map['world_id'] as int,
      parentId: map['parent_id'] as int?,
      name: map['name'] as String,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'world_id': worldId,
      'parent_id': parentId,
      'name': name,
      'sort_order': sortOrder,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Folder copyWith({
    int? id,
    int? worldId,
    int? parentId,
    bool clearParent = false,
    String? name,
    int? sortOrder,
    DateTime? updatedAt,
  }) {
    return Folder(
      id: id ?? this.id,
      worldId: worldId ?? this.worldId,
      parentId: clearParent ? null : (parentId ?? this.parentId),
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
