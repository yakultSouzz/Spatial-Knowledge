class Note {
  final int? id;
  final int? worldId;
  final int? folderId;
  final String title;
  final String body;
  final String tags;
  final bool favorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  Note({
    this.id,
    this.worldId,
    this.folderId,
    required this.title,
    this.body = '',
    this.tags = '',
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  List<String> get tagList => tags
      .split(',')
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList();

  factory Note.fromMap(Map<String, dynamic> map) {
    return Note(
      id: map['id'] as int?,
      worldId: map['world_id'] as int?,
      folderId: map['folder_id'] as int?,
      title: map['title'] as String,
      body: (map['body'] as String?) ?? '',
      tags: (map['tags'] as String?) ?? '',
      favorite: ((map['favorite'] as int?) ?? 0) != 0,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'world_id': worldId,
      'folder_id': folderId,
      'title': title,
      'body': body,
      'tags': tags,
      'favorite': favorite ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Note copyWith({
    int? id,
    int? worldId,
    int? folderId,
    bool clearFolder = false,
    String? title,
    String? body,
    String? tags,
    bool? favorite,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id ?? this.id,
      worldId: worldId ?? this.worldId,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      title: title ?? this.title,
      body: body ?? this.body,
      tags: tags ?? this.tags,
      favorite: favorite ?? this.favorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
