class Association {
  final int hotspotId;
  final int memoryId;
  final String relationType;

  Association({
    required this.hotspotId,
    required this.memoryId,
    required this.relationType,
  });

  factory Association.fromMap(Map<String, dynamic> map) {
    return Association(
      hotspotId: map['hotspot_id'] as int,
      memoryId: map['memory_id'] as int,
      relationType: map['relation_type'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'hotspot_id': hotspotId,
      'memory_id': memoryId,
      'relation_type': relationType,
    };
  }
}
