class Memory {
  final int? id;
  final String title;
  final String contentMarkdown;
  final DateTime createdAt;
  final DateTime updatedAt;

  Memory({
    this.id,
    required this.title,
    required this.contentMarkdown,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Memory.fromMap(Map<String, dynamic> map) {
    return Memory(
      id: map['id'] as int?,
      title: map['title'] as String,
      contentMarkdown: map['content_markdown'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content_markdown': contentMarkdown,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
