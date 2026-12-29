import 'package:ske/models/image_uv_adjustment.dart';

class ScenePart {
  final int? id;
  final int sceneId;
  final String partType; // 'wall' | 'floor' | 'ceiling' | 'column' | 'divider' | 'box' | 'cylinder'
  final double x;
  final double y;
  final double z;
  final double width;
  final double height;
  final double depth;
  final double rotation;
  final int? color; // ARGB packed
  final String? imagePath; // nullable: molde vazio até receber recorte
  final int? memoryId; // 1:1 com memories (nullable)
  final int? targetSceneId; // portal da face para outra cena (nullable)
  final int zOrder;
  final ImageUvAdjustment imageAdjustment;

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
    this.targetSceneId,
    this.zOrder = 0,
    this.imageAdjustment = const ImageUvAdjustment(),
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
      targetSceneId: map['target_scene_id'] as int?,
      zOrder: map['z_order'] as int,
      imageAdjustment: ImageUvAdjustment.fromColumns(map),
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
      'target_scene_id': targetSceneId,
      'z_order': zOrder,
      ...imageAdjustment.toColumns(),
    };
  }

  ScenePart copyWith({
    int? id,
    int? sceneId,
    String? partType,
    double? x,
    double? y,
    double? z,
    double? width,
    double? height,
    double? depth,
    double? rotation,
    int? color,
    String? imagePath,
    int? memoryId,
    int? targetSceneId,
    int? zOrder,
    ImageUvAdjustment? imageAdjustment,
    bool clearImage = false,
    bool clearMemory = false,
    bool clearTargetScene = false,
  }) {
    return ScenePart(
      id: id ?? this.id,
      sceneId: sceneId ?? this.sceneId,
      partType: partType ?? this.partType,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      width: width ?? this.width,
      height: height ?? this.height,
      depth: depth ?? this.depth,
      rotation: rotation ?? this.rotation,
      color: color ?? this.color,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      memoryId: clearMemory ? null : (memoryId ?? this.memoryId),
      targetSceneId: clearTargetScene
          ? null
          : (targetSceneId ?? this.targetSceneId),
      zOrder: zOrder ?? this.zOrder,
      imageAdjustment: imageAdjustment ?? this.imageAdjustment,
    );
  }
}
