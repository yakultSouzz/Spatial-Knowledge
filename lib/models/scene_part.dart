class ScenePart {
  final int? id;
  final int sceneId;
  final String partType;      // 'wall' | 'floor' | 'ceiling' | 'column' | 'divider' | 'box' | 'cylinder'
  final double x;
  final double y;
  final double z;
  final double width;
  final double height;
  final double depth;
  final double rotation;
  final int? color;           // ARGB packed
  final String? imagePath;    // nullable: molde vazio até receber recorte
  final int? memoryId;        // 1:1 com memories (nullable)
  final int zOrder;

  ScenePart({
    this.id,
    required this.sceneId,
    required this.partType,
    this.x = 0,
    this.y = 0,
    this.z = 0,
    required this.width,
    required this.height,
    this.depth = 0,
    this.rotation = 0,
    this.color,
    this.imagePath,
    this.memoryId,
    this.zOrder = 0,
  });

  factory ScenePart.fromMap(Map<String, dynamic> map) {
    return ScenePart(
      id: map['id'] as int?,
      sceneId: map['scene_id'] as int,
      partType: map['part_type'] as String,
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      z: (map['z'] as num).toDouble(),
      width: (map['width'] as num).toDouble(),
      height: (map['height'] as num).toDouble(),
      depth: (map['depth'] as num).toDouble(),
      rotation: (map['rotation'] as num).toDouble(),
      color: map['color'] as int?,
      imagePath: map['image_path'] as String?,
      memoryId: map['memory_id'] as int?,
      zOrder: map['z_order'] as int,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'scene_id': sceneId,
      'part_type': partType,
      'x': x,
      'y': y,
      'z': z,
      'width': width,
      'height': height,
      'depth': depth,
      'rotation': rotation,
      'color': color,
      'image_path': imagePath,
      'memory_id': memoryId,
      'z_order': zOrder,
    };
  }
}
