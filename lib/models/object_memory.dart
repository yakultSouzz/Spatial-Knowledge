class ObjectMemory {
  final int? id;
  final int roomObjectId;
  final String title;
  final String body;
  final String tags;
  final String? imagePath;
  final int locusNumber;
  final int recallOk;
  final int recallMiss;
  final DateTime? lastReviewedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  ObjectMemory({
    this.id,
    required this.roomObjectId,
    required this.title,
    this.body = '',
    this.tags = '',
    this.imagePath,
    required this.locusNumber,
    this.recallOk = 0,
    this.recallMiss = 0,
    this.lastReviewedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  List<String> get tagList => tags
      .split(',')
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList();

  factory ObjectMemory.fromMap(Map<String, dynamic> map) {
    return ObjectMemory(
      id: map['id'] as int?,
      roomObjectId: map['room_object_id'] as int,
      title: map['title'] as String,
      body: (map['body'] as String?) ?? '',
      tags: (map['tags'] as String?) ?? '',
      imagePath: map['image_path'] as String?,
      locusNumber: (map['locus_number'] as int?) ?? 1,
      recallOk: (map['recall_ok'] as int?) ?? 0,
      recallMiss: (map['recall_miss'] as int?) ?? 0,
      lastReviewedAt: map['last_reviewed_at'] == null
          ? null
          : DateTime.parse(map['last_reviewed_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'room_object_id': roomObjectId,
      'title': title,
      'body': body,
      'tags': tags,
      'image_path': imagePath,
      'locus_number': locusNumber,
      'recall_ok': recallOk,
      'recall_miss': recallMiss,
      'last_reviewed_at': lastReviewedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  ObjectMemory copyWith({
    int? id,
    int? roomObjectId,
    String? title,
    String? body,
    String? tags,
    String? imagePath,
    bool clearImage = false,
    int? locusNumber,
    int? recallOk,
    int? recallMiss,
    DateTime? lastReviewedAt,
    bool clearLastReviewed = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ObjectMemory(
      id: id ?? this.id,
      roomObjectId: roomObjectId ?? this.roomObjectId,
      title: title ?? this.title,
      body: body ?? this.body,
      tags: tags ?? this.tags,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      locusNumber: locusNumber ?? this.locusNumber,
      recallOk: recallOk ?? this.recallOk,
      recallMiss: recallMiss ?? this.recallMiss,
      lastReviewedAt: clearLastReviewed
          ? null
          : (lastReviewedAt ?? this.lastReviewedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
