class RoomObject {
  final int? id;
  final int environmentId;
  final int cutoutId;
  final String imagePath;
  final double x;
  final double z;
  final double y;
  final double heightM;
  final double rotationYDeg;
  final int layer;
  final String? label;
  final bool billboard;
  final DateTime createdAt;

  RoomObject({
    this.id,
    required this.environmentId,
    required this.cutoutId,
    required this.imagePath,
    this.x = 0,
    this.z = 0,
    this.y = 0,
    this.heightM = 1.0,
    this.rotationYDeg = 0,
    this.layer = 2,
    this.label,
    this.billboard = false,
    required this.createdAt,
  });

  factory RoomObject.fromMap(Map<String, dynamic> map) {
    return RoomObject(
      id: map['id'] as int?,
      environmentId: map['environment_id'] as int,
      cutoutId: map['cutout_id'] as int,
      imagePath: map['image_path'] as String,
      x: (map['x'] as num?)?.toDouble() ?? 0,
      z: (map['z'] as num?)?.toDouble() ?? 0,
      y: (map['y'] as num?)?.toDouble() ?? 0,
      heightM: (map['height_m'] as num?)?.toDouble() ?? 1.0,
      rotationYDeg: (map['rotation_y_deg'] as num?)?.toDouble() ?? 0,
      layer: (map['layer'] as int?) ?? 2,
      label: map['label'] as String?,
      billboard: ((map['billboard'] as int?) ?? 0) != 0,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'environment_id': environmentId,
      'cutout_id': cutoutId,
      'image_path': imagePath,
      'x': x,
      'z': z,
      'y': y,
      'height_m': heightM,
      'rotation_y_deg': rotationYDeg,
      'layer': layer,
      'label': label,
      'billboard': billboard ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  RoomObject copyWith({
    int? id,
    int? environmentId,
    int? cutoutId,
    String? imagePath,
    double? x,
    double? z,
    double? y,
    double? heightM,
    double? rotationYDeg,
    int? layer,
    String? label,
    bool? billboard,
    DateTime? createdAt,
    bool clearLabel = false,
  }) {
    return RoomObject(
      id: id ?? this.id,
      environmentId: environmentId ?? this.environmentId,
      cutoutId: cutoutId ?? this.cutoutId,
      imagePath: imagePath ?? this.imagePath,
      x: x ?? this.x,
      z: z ?? this.z,
      y: y ?? this.y,
      heightM: heightM ?? this.heightM,
      rotationYDeg: rotationYDeg ?? this.rotationYDeg,
      layer: layer ?? this.layer,
      label: clearLabel ? null : (label ?? this.label),
      billboard: billboard ?? this.billboard,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
