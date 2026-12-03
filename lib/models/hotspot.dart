class Hotspot {
  final int? id;
  final int sceneId;
  final double xCoord;
  final double yCoord;
  final String type;
  final String label;
  final int? targetSceneId;
  final String? customIconPath;

  Hotspot({
    this.id,
    required this.sceneId,
    required this.xCoord,
    required this.yCoord,
    required this.type,
    required this.label,
    this.targetSceneId,
    this.customIconPath,
  });

  factory Hotspot.fromMap(Map<String, dynamic> map) {
    return Hotspot(
      id: map['id'] as int?,
      sceneId: map['scene_id'] as int,
      xCoord: (map['x_coord'] as num).toDouble(),
      yCoord: (map['y_coord'] as num).toDouble(),
      type: map['type'] as String,
      label: map['label'] as String,
      targetSceneId: map['targetSceneId'] as int?,
      customIconPath: map['customIconPath'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'scene_id': sceneId,
      'x_coord': xCoord,
      'y_coord': yCoord,
      'type': type,
      'label': label,
      'targetSceneId': targetSceneId,
      'customIconPath': customIconPath,
    };
  }
}
