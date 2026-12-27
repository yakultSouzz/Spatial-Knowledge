class RoutePlan {
  final int? id;
  final int? worldId;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;

  RoutePlan({
    this.id,
    this.worldId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  factory RoutePlan.fromMap(Map<String, dynamic> map) {
    return RoutePlan(
      id: map['id'] as int?,
      worldId: map['world_id'] as int?,
      name: map['name'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'world_id': worldId,
      'name': name,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  RoutePlan copyWith({
    int? id,
    int? worldId,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RoutePlan(
      id: id ?? this.id,
      worldId: worldId ?? this.worldId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class RouteStop {
  static const String typeScene = 'scene';
  static const String typeStructure = 'structure';
  static const String typeObjectMemory = 'object_memory';
  static const Set<String> targetTypes = {
    typeScene,
    typeStructure,
    typeObjectMemory,
  };

  final int? id;
  final int routeId;
  final int position;
  final String targetType;
  final int targetId;
  final String? label;
  final DateTime createdAt;
  final DateTime updatedAt;

  RouteStop({
    this.id,
    required this.routeId,
    required this.position,
    required this.targetType,
    required this.targetId,
    this.label,
    required this.createdAt,
    required this.updatedAt,
  });

  factory RouteStop.fromMap(Map<String, dynamic> map) {
    return RouteStop(
      id: map['id'] as int?,
      routeId: map['route_id'] as int,
      position: map['position'] as int,
      targetType: map['target_type'] as String,
      targetId: map['target_id'] as int,
      label: map['label'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'route_id': routeId,
      'position': position,
      'target_type': targetType,
      'target_id': targetId,
      'label': label,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  RouteStop copyWith({
    int? id,
    int? routeId,
    int? position,
    String? targetType,
    int? targetId,
    String? label,
    bool clearLabel = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RouteStop(
      id: id ?? this.id,
      routeId: routeId ?? this.routeId,
      position: position ?? this.position,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      label: clearLabel ? null : (label ?? this.label),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
