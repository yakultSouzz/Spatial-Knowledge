class Scene {
  final int? id;
  final String name;
  final String imagePath;
  final DateTime createdAt;
  final String type; // 'image' | 'environment'
  final double? width; // ambiente apenas
  final double? depth; // ambiente apenas
  final double? height; // ambiente apenas

  /// Guias de perspectiva, normalizadas 0..1 sobre a imagem original.
  final int vpMode; // 0 desligado, 1/2/3 pontos
  final double? vp1X;
  final double? vp1Y;
  final double? vp2X;
  final double? vp2Y;
  final double? vp3X;
  final double? vp3Y;
  final double? horizonY;
  final double? floorY;

  final int? worldId;
  final int? folderId;
  final bool favorite;
  final DateTime? lastOpenedAt;

  Scene({
    this.id,
    required this.name,
    required this.imagePath,
    required this.createdAt,
    this.type = 'image',
    this.width,
    this.depth,
    this.height,
    this.vpMode = 0,
    this.vp1X,
    this.vp1Y,
    this.vp2X,
    this.vp2Y,
    this.vp3X,
    this.vp3Y,
    this.horizonY,
    this.floorY,
    this.worldId,
    this.folderId,
    this.favorite = false,
    this.lastOpenedAt,
  });

  factory Scene.fromMap(Map<String, dynamic> map) {
    return Scene(
      id: map['id'] as int?,
      name: map['name'] as String,
      imagePath: map['image_path'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      type: (map['type'] as String?) ?? 'image',
      width: (map['width'] as num?)?.toDouble(),
      depth: (map['depth'] as num?)?.toDouble(),
      height: (map['height'] as num?)?.toDouble(),
      vpMode: (map['vp_mode'] as int?) ?? 0,
      vp1X: (map['vp1_x'] as num?)?.toDouble(),
      vp1Y: (map['vp1_y'] as num?)?.toDouble(),
      vp2X: (map['vp2_x'] as num?)?.toDouble(),
      vp2Y: (map['vp2_y'] as num?)?.toDouble(),
      vp3X: (map['vp3_x'] as num?)?.toDouble(),
      vp3Y: (map['vp3_y'] as num?)?.toDouble(),
      horizonY: (map['horizon_y'] as num?)?.toDouble(),
      floorY: (map['floor_y'] as num?)?.toDouble(),
      worldId: map['world_id'] as int?,
      folderId: map['folder_id'] as int?,
      favorite: ((map['favorite'] as int?) ?? 0) != 0,
      lastOpenedAt: map['last_opened_at'] == null
          ? null
          : DateTime.parse(map['last_opened_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'image_path': imagePath,
      'created_at': createdAt.toIso8601String(),
      'type': type,
      'width': width,
      'depth': depth,
      'height': height,
      'vp_mode': vpMode,
      'vp1_x': vp1X,
      'vp1_y': vp1Y,
      'vp2_x': vp2X,
      'vp2_y': vp2Y,
      'vp3_x': vp3X,
      'vp3_y': vp3Y,
      'horizon_y': horizonY,
      'floor_y': floorY,
      'world_id': worldId,
      'folder_id': folderId,
      'favorite': favorite ? 1 : 0,
      'last_opened_at': lastOpenedAt?.toIso8601String(),
    };
  }

  Scene copyWith({
    int? id,
    String? name,
    String? imagePath,
    DateTime? createdAt,
    String? type,
    double? width,
    double? depth,
    double? height,
    int? vpMode,
    double? vp1X,
    double? vp1Y,
    double? vp2X,
    double? vp2Y,
    double? vp3X,
    double? vp3Y,
    double? horizonY,
    double? floorY,
    int? worldId,
    int? folderId,
    bool clearFolder = false,
    bool? favorite,
    DateTime? lastOpenedAt,
  }) {
    return Scene(
      id: id ?? this.id,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      createdAt: createdAt ?? this.createdAt,
      type: type ?? this.type,
      width: width ?? this.width,
      depth: depth ?? this.depth,
      height: height ?? this.height,
      vpMode: vpMode ?? this.vpMode,
      vp1X: vp1X ?? this.vp1X,
      vp1Y: vp1Y ?? this.vp1Y,
      vp2X: vp2X ?? this.vp2X,
      vp2Y: vp2Y ?? this.vp2Y,
      vp3X: vp3X ?? this.vp3X,
      vp3Y: vp3Y ?? this.vp3Y,
      horizonY: horizonY ?? this.horizonY,
      floorY: floorY ?? this.floorY,
      worldId: worldId ?? this.worldId,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      favorite: favorite ?? this.favorite,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
    );
  }
}
