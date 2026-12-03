class Hotspot {
  final int? id;
  final int sceneId;
  final double xCoord;
  final double yCoord;
  final String type;
  final String label;
  final int? targetSceneId;
  final String? customIconPath;
  final double scale;
  final double rotation;
  final int zIndex;

  Hotspot({
    this.id,
    required this.sceneId,
    required this.xCoord,
    required this.yCoord,
    required this.type,
    required this.label,
    this.targetSceneId,
    this.customIconPath,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.zIndex = 0,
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
      scale: (map['scale'] as num?)?.toDouble() ?? 1.0,
      rotation: (map['rotation'] as num?)?.toDouble() ?? 0.0,
      zIndex: (map['zIndex'] as num?)?.toInt() ?? 0,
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
      'scale': scale,
      'rotation': rotation,
      'zIndex': zIndex,
    };
  }
}
