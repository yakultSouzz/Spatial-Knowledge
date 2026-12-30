import 'package:ske/models/image_uv_adjustment.dart';

const Set<String> surfaceLayerTargetTypes = {'scene_part', 'structure_block'};

class SurfaceLayer {
  const SurfaceLayer({
    this.id,
    required this.targetType,
    required this.targetId,
    this.imagePath,
    this.zOrder = 0,
    this.offsetX = 0,
    this.offsetY = 0,
    this.scale = 1,
    this.rotationDeg = 0,
    this.opacity = 1,
    this.visible = true,
    this.cropRectJson,
    this.createdAt,
  });

  final int? id;
  final String targetType;
  final int targetId;
  final String? imagePath;
  final int zOrder;
  final double offsetX;
  final double offsetY;
  final double scale;
  final double rotationDeg;
  final double opacity;
  final bool visible;
  final String? cropRectJson;
  final String? createdAt;

  ImageUvAdjustment get adjustment => ImageUvAdjustment(
    offsetX: offsetX,
    offsetY: offsetY,
    scale: scale,
    rotationDeg: rotationDeg,
    fitMode: defaultImageFitMode,
  );

  factory SurfaceLayer.fromMap(Map<String, dynamic> map) {
    final rawScale = (map['scale'] as num?)?.toDouble() ?? 1.0;
    final rawOpacity = (map['opacity'] as num?)?.toDouble() ?? 1.0;
    return SurfaceLayer(
      id: map['id'] as int?,
      targetType: (map['target_type'] as String?) ?? 'scene_part',
      targetId: (map['target_id'] as num?)?.toInt() ?? 0,
      imagePath: map['image_path'] as String?,
      zOrder: (map['z_order'] as num?)?.toInt() ?? 0,
      offsetX: (map['offset_x'] as num?)?.toDouble() ?? 0.0,
      offsetY: (map['offset_y'] as num?)?.toDouble() ?? 0.0,
      scale: rawScale > 0 ? rawScale : 1.0,
      rotationDeg: (map['rotation_deg'] as num?)?.toDouble() ?? 0.0,
      opacity: rawOpacity.clamp(0.0, 1.0).toDouble(),
      visible: ((map['visible'] as num?)?.toInt() ?? 1) != 0,
      cropRectJson: map['crop_rect_json'] as String?,
      createdAt: map['created_at'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'target_type': targetType,
      'target_id': targetId,
      'image_path': imagePath,
      'z_order': zOrder,
      'offset_x': offsetX,
      'offset_y': offsetY,
      'scale': scale,
      'rotation_deg': rotationDeg,
      'opacity': opacity,
      'visible': visible ? 1 : 0,
      'crop_rect_json': cropRectJson,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
    };
  }

  SurfaceLayer copyWith({
    int? id,
    String? targetType,
    int? targetId,
    String? imagePath,
    bool clearImage = false,
    int? zOrder,
    double? offsetX,
    double? offsetY,
    double? scale,
    double? rotationDeg,
    double? opacity,
    bool? visible,
    String? cropRectJson,
    bool clearCrop = false,
    String? createdAt,
  }) {
    return SurfaceLayer(
      id: id ?? this.id,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      zOrder: zOrder ?? this.zOrder,
      offsetX: offsetX ?? this.offsetX,
      offsetY: offsetY ?? this.offsetY,
      scale: scale ?? this.scale,
      rotationDeg: rotationDeg ?? this.rotationDeg,
      opacity: opacity ?? this.opacity,
      visible: visible ?? this.visible,
      cropRectJson: clearCrop ? null : (cropRectJson ?? this.cropRectJson),
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
