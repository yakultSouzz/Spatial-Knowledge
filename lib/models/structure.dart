class Structure {
  final int? id;
  final String name;
  final String kind;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int? worldId;
  final int? folderId;
  final bool favorite;
  final DateTime? lastOpenedAt;

  Structure({
    this.id,
    required this.name,
    this.kind = 'building',
    required this.createdAt,
    required this.updatedAt,
    this.worldId,
    this.folderId,
    this.favorite = false,
    this.lastOpenedAt,
  });

  factory Structure.fromMap(Map<String, dynamic> map) {
    return Structure(
      id: map['id'] as int?,
      name: map['name'] as String,
      kind: (map['kind'] as String?) ?? 'building',
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      worldId: map['world_id'] as int?,
      folderId: map['folder_id'] as int?,
      favorite: ((map['favorite'] as int?) ?? 0) != 0,
      lastOpenedAt: map['last_opened_at'] == null
          ? null
          : DateTime.parse(map['last_opened_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'kind': kind,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'world_id': worldId,
      'folder_id': folderId,
      'favorite': favorite ? 1 : 0,
      'last_opened_at': lastOpenedAt?.toIso8601String(),
    };
  }

  Structure copyWith({
    int? id,
    String? name,
    String? kind,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? worldId,
    int? folderId,
    bool clearFolder = false,
    bool? favorite,
    DateTime? lastOpenedAt,
  }) {
    return Structure(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      worldId: worldId ?? this.worldId,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      favorite: favorite ?? this.favorite,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
    );
  }
}
