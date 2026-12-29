import 'package:ske/models/image_uv_adjustment.dart';

const Set<String> structureDoorFaces = {
  'north',
  'east',
  'south',
  'west',
};

const Set<String> structureBlockLinkKinds = {
  'structure',
  'planet',
  'portal',
};

const Set<String> structureBlockShapes = {
  'box',
  'cylinder',
  'cone',
  'sphere',
  'plane',
};

class StructureBlock {
  final int? id;
  final int structureId;
  final int? sceneId;
  final String shape;
  final String? label;
  final double posX;
  final double posY;
  final double posZ;
  final double rotY;
  final double sizeW;
  final double sizeD;
  final double sizeH;
  final int sortOrder;
  final String? imagePath;
  final int? color;
  final String? doorFace;
  final String? linkKind;
  final int? linkedStructureId;
  final ImageUvAdjustment imageAdjustment;

  StructureBlock({
    this.id,
    required this.structureId,
    this.sceneId,
    this.shape = 'box',
    this.label,
    this.posX = 0,
    this.posY = 0,
    this.posZ = 0,
    this.rotY = 0,
    this.sizeW = 4,
    this.sizeD = 4,
    this.sizeH = 3,
    this.sortOrder = 0,
    this.imagePath,
    this.color,
    this.doorFace,
    this.linkKind,
    this.linkedStructureId,
    this.imageAdjustment = const ImageUvAdjustment(),
  });

  factory StructureBlock.fromMap(Map<String, dynamic> map) {
    return StructureBlock(
      id: map['id'] as int?,
      structureId: map['structure_id'] as int,
      sceneId: map['scene_id'] as int?,
      shape: (map['shape'] as String?) ?? 'box',
      label: map['label'] as String?,
      posX: (map['pos_x'] as num?)?.toDouble() ?? 0,
      posY: (map['pos_y'] as num?)?.toDouble() ?? 0,
      posZ: (map['pos_z'] as num?)?.toDouble() ?? 0,
      rotY: (map['rot_y'] as num?)?.toDouble() ?? 0,
      sizeW: (map['size_w'] as num?)?.toDouble() ?? 4,
      sizeD: (map['size_d'] as num?)?.toDouble() ?? 4,
      sizeH: (map['size_h'] as num?)?.toDouble() ?? 3,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      imagePath: map['image_path'] as String?,
      color: map['color'] as int?,
      doorFace: map['door_face'] as String?,
      linkKind: map['link_kind'] as String?,
      linkedStructureId: map['linked_structure_id'] as int?,
      imageAdjustment: ImageUvAdjustment.fromColumns(map),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'structure_id': structureId,
      'scene_id': sceneId,
      'shape': shape,
      'label': label,
      'pos_x': posX,
      'pos_y': posY,
      'pos_z': posZ,
      'rot_y': rotY,
      'size_w': sizeW,
      'size_d': sizeD,
      'size_h': sizeH,
      'sort_order': sortOrder,
      'image_path': imagePath,
      'color': color,
      'door_face': doorFace,
      'link_kind': linkKind,
      'linked_structure_id': linkedStructureId,
      ...imageAdjustment.toColumns(),
    };
  }

  StructureBlock copyWith({
    int? id,
    int? structureId,
    int? sceneId,
    String? shape,
    String? label,
    double? posX,
    double? posY,
    double? posZ,
    double? rotY,
    double? sizeW,
    double? sizeD,
    double? sizeH,
    int? sortOrder,
    String? imagePath,
    int? color,
    String? doorFace,
    String? linkKind,
    int? linkedStructureId,
    ImageUvAdjustment? imageAdjustment,
    bool clearScene = false,
    bool clearLabel = false,
    bool clearImage = false,
    bool clearColor = false,
    bool clearDoorFace = false,
    bool clearLink = false,
  }) {
    return StructureBlock(
      id: id ?? this.id,
      structureId: structureId ?? this.structureId,
      sceneId: clearScene ? null : (sceneId ?? this.sceneId),
      shape: shape ?? this.shape,
      label: clearLabel ? null : (label ?? this.label),
      posX: posX ?? this.posX,
      posY: posY ?? this.posY,
      posZ: posZ ?? this.posZ,
      rotY: rotY ?? this.rotY,
      sizeW: sizeW ?? this.sizeW,
      sizeD: sizeD ?? this.sizeD,
      sizeH: sizeH ?? this.sizeH,
      sortOrder: sortOrder ?? this.sortOrder,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      color: clearColor ? null : (color ?? this.color),
      doorFace: clearDoorFace ? null : (doorFace ?? this.doorFace),
      linkKind: clearLink ? null : (linkKind ?? this.linkKind),
      linkedStructureId: clearLink
          ? null
          : (linkedStructureId ?? this.linkedStructureId),
      imageAdjustment: imageAdjustment ?? this.imageAdjustment,
    );
  }
}
