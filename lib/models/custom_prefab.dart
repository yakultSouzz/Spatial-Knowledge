import 'dart:convert';

import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/structure_block.dart';

const String defaultCustomPrefabCategory = 'medium';

const Set<String> customPrefabCategories = {'small', 'medium', 'large'};

String normalizeCustomPrefabCategory(String? value) {
  if (value == null) return defaultCustomPrefabCategory;
  final normalized = value.trim().toLowerCase();
  return customPrefabCategories.contains(normalized)
      ? normalized
      : defaultCustomPrefabCategory;
}

String customPrefabCategoryLabel(String category) => switch (category) {
  'small' => 'Pequeno',
  'large' => 'Grande',
  _ => 'Médio',
};

Map<String, dynamic> customPrefabBlockToJson(StructureBlock block) => {
  'shape': block.shape,
  'label': block.label,
  'pos_x': block.posX,
  'pos_y': block.posY,
  'pos_z': block.posZ,
  'rot_y': block.rotY,
  'size_w': block.sizeW,
  'size_d': block.sizeD,
  'size_h': block.sizeH,
  'image_path': block.imagePath,
  'color': block.color,
  ...block.imageAdjustment.toColumns(),
};

double _number(Map<String, dynamic> map, String key, double fallback) {
  final value = map[key];
  return value is num && value.toDouble().isFinite
      ? value.toDouble()
      : fallback;
}

double _positive(Map<String, dynamic> map, String key, double fallback) {
  final value = _number(map, key, fallback);
  return value > 0 ? value : fallback;
}

List<StructureBlock> decodeCustomPrefabBlocks(String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const <StructureBlock>[];
  }
  if (decoded is! List) return const <StructureBlock>[];
  final blocks = <StructureBlock>[];
  for (var i = 0; i < decoded.length; i++) {
    final entry = decoded[i];
    if (entry is! Map) continue;
    final map = Map<String, dynamic>.from(entry);
    final shape = map['shape'] is String ? map['shape'] as String : 'box';
    final label = map['label'] is String ? map['label'] as String : null;
    final imagePath = map['image_path'] is String
        ? map['image_path'] as String
        : null;
    final color = map['color'] is int ? map['color'] as int : null;
    final sizeW = _positive(map, 'size_w', 1);
    final sizeD = _positive(map, 'size_d', sizeW);
    final sizeH = _positive(map, 'size_h', 1);
    final rawScale = map['scale'];
    final adjustmentMap = <String, dynamic>{
      'offset_x': _number(map, 'offset_x', 0),
      'offset_y': _number(map, 'offset_y', 0),
      'scale': rawScale is num && rawScale.toDouble() > 0
          ? rawScale.toDouble()
          : 1.0,
      'rotation_deg': _number(map, 'rotation_deg', 0),
      'fit_mode': normalizeImageFitMode(
        map['fit_mode'] is String ? map['fit_mode'] as String : null,
      ),
    };
    blocks.add(
      StructureBlock(
        structureId: 0,
        shape: structureBlockShapes.contains(shape) ? shape : 'box',
        label: label,
        posX: _number(map, 'pos_x', 0),
        posY: _number(map, 'pos_y', 0),
        posZ: _number(map, 'pos_z', 0),
        rotY: _number(map, 'rot_y', 0),
        sizeW: sizeW,
        sizeD: sizeD,
        sizeH: sizeH,
        sortOrder: i,
        imagePath: imagePath,
        color: color,
        imageAdjustment: ImageUvAdjustment.fromColumns(adjustmentMap),
      ),
    );
  }
  return blocks;
}

String encodeCustomPrefabBlocks(Iterable<StructureBlock> blocks) {
  return jsonEncode([
    for (final block in blocks) customPrefabBlockToJson(block),
  ]);
}

class CustomPrefab {
  final int? id;
  final String name;
  final String category;
  final List<StructureBlock> blocks;
  final DateTime createdAt;
  final DateTime updatedAt;

  CustomPrefab({
    this.id,
    required this.name,
    String category = defaultCustomPrefabCategory,
    required List<StructureBlock> blocks,
    required this.createdAt,
    required this.updatedAt,
  }) : category = normalizeCustomPrefabCategory(category),
       blocks = List.unmodifiable(blocks);

  factory CustomPrefab.fromMap(Map<String, dynamic> map) {
    final rawBlocks = map['blocks_json'];
    return CustomPrefab(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? 'Prefab',
      category: normalizeCustomPrefabCategory(map['category'] as String?),
      blocks: rawBlocks is String
          ? decodeCustomPrefabBlocks(rawBlocks)
          : const <StructureBlock>[],
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'category': normalizeCustomPrefabCategory(category),
    'blocks_json': encodeCustomPrefabBlocks(blocks),
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  CustomPrefab copyWith({
    int? id,
    String? name,
    String? category,
    List<StructureBlock>? blocks,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CustomPrefab(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      blocks: blocks ?? this.blocks,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
