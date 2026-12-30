import 'dart:async';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/block_placement.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/door_portal.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/geometry/prefabs.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/models/custom_prefab.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/models/surface_layer.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/services/file_service.dart';
import 'package:ske/services/surface_layer_composer.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/widgets/structure_3d_view.dart';
import 'package:ske/widgets/surface_layers_sheet.dart';

String _formatMeasure(double value) {
  if (value == value.roundToDouble()) return '${value.round()}';
  final oneDecimal = value.toStringAsFixed(1);
  if ((value - double.parse(oneDecimal)).abs() < 1e-6) {
    return oneDecimal.replaceAll('.', ',');
  }
  return value.toStringAsFixed(2).replaceAll('.', ',');
}

String _formatSignedMeasure(double value) {
  if (value.abs() < 0.0005) return '0';
  final formatted = _formatMeasure(value.abs());
  return value > 0 ? '+$formatted' : '-$formatted';
}

String _gridKey(double value) => value == 0.25
    ? '025'
    : value == 0.5
    ? '05'
    : '10';

String _andarLabel(int count) => count == 1 ? '1 andar' : '$count andares';

const Map<String, String> _shapeNames = {
  'box': 'Caixa decorativa',
  'cylinder': 'Cilindro',
  'cone': 'Cone',
  'sphere': 'Esfera',
  'plane': 'Plano',
};

const Map<String, IconData> _shapeIcons = {
  'box': Icons.crop_square,
  'cylinder': Icons.circle_outlined,
  'cone': Icons.change_history,
  'sphere': Icons.bubble_chart,
  'plane': Icons.rectangle_outlined,
};

const List<int> _shapeColors = [
  0xFFD8B65A,
  0xFF6E8CA0,
  0xFF8E6E9E,
  0xFFA85C4A,
  0xFF4F7A5B,
];

String _shapeName(String shape) => _shapeNames[shape] ?? 'Forma';

String _linkKindLabel(String? kind) => switch (kind) {
  'structure' => 'Estrutura',
  'planet' => 'Planeta',
  'portal' => 'Portal',
  _ => 'Vínculo',
};

IconData _prefabIcon(String key) => switch (key) {
  'casa_simples' => Icons.home_outlined,
  'torre' => Icons.account_balance,
  'portal_arco' => Icons.meeting_room_outlined,
  'ponte_passarela' => Icons.swap_horiz,
  'planeta_anel' => Icons.public,
  _ => Icons.category_outlined,
};

enum _StructureCameraMode { orbit, walk }

class StructureScreen extends StatefulWidget {
  const StructureScreen({
    super.key,
    required this.structureId,
    this.pickShapeImage,
  });

  final int structureId;
  final Future<String?> Function()? pickShapeImage;

  @override
  State<StructureScreen> createState() => _StructureScreenState();
}

class _UndoEntry {
  _UndoEntry({required this.label, required this.undo, required this.redo});
  final String label;
  final Future<void> Function() undo;
  final Future<void> Function() redo;
}

class _StructureScreenState extends State<StructureScreen> {
  late Future<_StructureData> _future;
  StructureViewMode? _viewMode;
  _StructureCameraMode _cameraMode = _StructureCameraMode.orbit;
  OrbitCamera? _camera;
  ObserverPose? _walkPose;
  WalkWorld? _walkWorld;
  DateTime? _structureCreatedAt;
  int? _selectedBlockId;
  Size _viewportSize = const Size(800, 600);
  bool _cameraMovedManually = false;
  bool _drawerCollapsed = false;
  bool _buildMode = false;
  double _buildGrid = 0.5;
  bool _directDragEnabled = false;
  bool _walkHighSensitivity = false;
  StructureBlock? _dragOriginBlock;
  StructureBlock? _dragPreviewBlock;
  bool _dragBlocked = false;
  bool _doorPreloading = false;
  int? _highlightedBlockId;
  String? _highlightedFacePartType;
  List<Structure> _knownStructures = const [];
  final List<_UndoEntry> _undoStack = [];
  final List<_UndoEntry> _redoStack = [];

  @override
  void initState() {
    super.initState();
    _future = _prepare();
  }

  @override
  void dispose() {
    _undoStack.clear();
    _redoStack.clear();
    super.dispose();
  }

  Future<_StructureData> _prepare() => _load().then((data) {
    if (!mounted) return data;
    _knownStructures = data.structures.values.toList();
    final bounds = boundsForBlocks(data.blocks);
    final camera =
        OrbitCamera(
          yaw: 30,
          pitch: 20,
          distance: 1,
          target: bounds.center,
          bounds: bounds,
        ).fitTo(
          bounds,
          viewport: _viewportSize,
          focal: structureFocalFor(_viewportSize),
        );
    _structureCreatedAt ??= data.structure?.createdAt;
    _walkWorld = WalkWorld(data.blocks);
    if (_walkPose == null) {
      _walkPose = _savedWalkPose() ?? initialObserverPose(data.blocks);
      _saveWalkPose(_walkPose!);
    }
    setState(() {
      if (_camera == null) {
        _camera = camera;
        _cameraMovedManually = false;
      } else if (!_cameraMovedManually) {
        _camera = _camera!.fitTo(
          bounds,
          viewport: _viewportSize,
          focal: structureFocalFor(_viewportSize),
        );
      }
      _viewMode ??=
          data.blocks.any(
            (block) =>
                block.sceneId != null && data.scenes.containsKey(block.sceneId),
          )
          ? StructureViewMode.outside
          : StructureViewMode.list;
    });
    return data;
  });

  ObserverPose? _savedWalkPose() {
    final createdAt = _structureCreatedAt;
    if (createdAt == null) return null;
    return WalkPoseSession.read(widget.structureId, createdAt);
  }

  void _saveWalkPose(ObserverPose pose) {
    final createdAt = _structureCreatedAt;
    if (createdAt == null) return;
    WalkPoseSession.save(widget.structureId, createdAt, pose);
  }

  Future<_StructureData> _load() async {
    final results = await Future.wait<Object?>([
      DatabaseHelper.instance.getStructureById(widget.structureId),
      DatabaseHelper.instance.getBlocksForStructure(widget.structureId),
      DatabaseHelper.instance.getAllScenes(),
      DatabaseHelper.instance.getAllSceneParts(),
      DatabaseHelper.instance.getAllStructures(),
      DatabaseHelper.instance.getAllSurfaceLayers(),
    ]);
    final scenesAll = results[2] as List<Scene>;
    final partsAll = results[3] as List<ScenePart>;
    final structuresAll = results[4] as List<Structure>;
    final surfaceLayers = results[5] as List<SurfaceLayer>;
    final parts = <int, List<ScenePart>>{};
    for (final part in partsAll) {
      parts.putIfAbsent(part.sceneId, () => <ScenePart>[]).add(part);
    }
    return _StructureData(
      structure: results[0] as Structure?,
      blocks: results[1] as List<StructureBlock>,
      scenes: {
        for (final scene in scenesAll)
          if (scene.id != null) scene.id!: scene,
      },
      parts: parts,
      structures: {
        for (final structure in structuresAll)
          if (structure.id != null) structure.id!: structure,
      },
      surfaceLayers: surfaceLayers,
    );
  }

  void _reload() {
    setState(() {
      _future = _prepare();
    });
  }

  void _pushUndo(_UndoEntry entry) {
    _undoStack.add(entry);
    if (_undoStack.length > 30) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  Future<void> _doUndo() async {
    if (_undoStack.isEmpty) return;
    final entry = _undoStack.removeLast();
    await entry.undo();
    _redoStack.add(entry);
    if (!mounted) return;
    setState(_clearDragState);
    _reload();
  }

  Future<void> _doRedo() async {
    if (_redoStack.isEmpty) return;
    final entry = _redoStack.removeLast();
    await entry.redo();
    _undoStack.add(entry);
    if (!mounted) return;
    setState(_clearDragState);
    _reload();
  }

  void _clearDragState() {
    _dragOriginBlock = null;
    _dragPreviewBlock = null;
    _dragBlocked = false;
  }

  double _snapToBuildGrid(double value) {
    if (_buildGrid <= 0) return value;
    final snapped = (value / _buildGrid).roundToDouble() * _buildGrid;
    return snapped.abs() < 1e-9 ? 0 : snapped;
  }

  void _setBuildGrid(double grid) {
    if (grid == _buildGrid) return;
    setState(() {
      _buildGrid = grid;
    });
  }

  void _toggleDirectDrag() {
    setState(() {
      _directDragEnabled = !_directDragEnabled;
      if (!_directDragEnabled) _clearDragState();
    });
  }

  void _beginSelectedDrag(_StructureData data) {
    final block = _selectedBlock(data);
    if (block == null || block.id == null) return;
    if (!_buildMode || !_directDragEnabled) return;
    setState(() {
      _dragOriginBlock = block;
      _dragPreviewBlock = block;
      _dragBlocked = false;
    });
  }

  void _updateSelectedDrag(Vec3 target, _StructureData data) {
    final origin = _dragOriginBlock;
    if (origin == null || origin.id == null) return;
    final x = _snapToBuildGrid(target.x);
    final z = _snapToBuildGrid(target.z);
    if (!x.isFinite || !z.isFinite) return;
    final candidate = origin.copyWith(posX: x, posZ: z);
    if (overlapsAny(candidate, data.blocks, ignoreId: origin.id)) {
      if (!_dragBlocked) {
        setState(() {
          _dragBlocked = true;
        });
      }
      return;
    }
    final current = _dragPreviewBlock;
    if (current != null &&
        current.posX == candidate.posX &&
        current.posZ == candidate.posZ) {
      if (_dragBlocked) {
        setState(() {
          _dragBlocked = false;
        });
      }
      return;
    }
    setState(() {
      _dragPreviewBlock = candidate;
      _dragBlocked = false;
    });
  }

  Future<void> _finishSelectedDrag(_StructureData data) async {
    final origin = _dragOriginBlock;
    final moved = _dragPreviewBlock;
    if (origin == null || origin.id == null || moved == null) {
      if (mounted) setState(_clearDragState);
      return;
    }
    final before = origin.copyWith();
    final after = moved.copyWith();
    final changed =
        (before.posX - after.posX).abs() > 1e-6 ||
        (before.posY - after.posY).abs() > 1e-6 ||
        (before.posZ - after.posZ).abs() > 1e-6;
    if (!changed || overlapsAny(after, data.blocks, ignoreId: origin.id)) {
      if (mounted) setState(_clearDragState);
      return;
    }
    if (mounted) setState(_clearDragState);
    await DatabaseHelper.instance.updateStructureBlock(after);
    _pushUndo(
      _UndoEntry(
        label: 'arrastar',
        undo: () async => DatabaseHelper.instance.updateStructureBlock(before),
        redo: () async => DatabaseHelper.instance.updateStructureBlock(after),
      ),
    );
    if (!mounted) return;
    _reload();
  }

  Future<int> _insertBlockPreservingId(StructureBlock block) async {
    final db = await DatabaseHelper.instance.database;
    return db.insert('structure_blocks', block.toMap());
  }

  void _toggleView() {
    setState(() {
      _viewMode = _viewMode == StructureViewMode.outside
          ? StructureViewMode.list
          : StructureViewMode.outside;
      _selectedBlockId = null;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
      _directDragEnabled = false;
      _clearDragState();
    });
  }

  void _setBuildMode(bool enabled) {
    setState(() {
      _buildMode = enabled;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
      if (!enabled) {
        _directDragEnabled = false;
        _clearDragState();
      }
      if (enabled) {
        _viewMode = StructureViewMode.outside;
        _cameraMode = _StructureCameraMode.orbit;
      }
    });
  }

  void _setCameraMode(_StructureCameraMode mode, _StructureData data) {
    setState(() {
      _cameraMode = mode;
      _selectedBlockId = null;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
      _directDragEnabled = false;
      _clearDragState();
      if (mode == _StructureCameraMode.walk) {
        _buildMode = false;
        _walkWorld = WalkWorld(data.blocks);
        _walkPose ??= _savedWalkPose() ?? initialObserverPose(data.blocks);
        _saveWalkPose(_walkPose!);
      }
    });
  }

  void _toggleWalkSensitivity() {
    setState(() => _walkHighSensitivity = !_walkHighSensitivity);
  }

  void _stepWalk(_StructureData data, bool forward) {
    final world = _walkWorld ?? WalkWorld(data.blocks);
    final pose = _walkPose ?? initialObserverPose(data.blocks);
    final next = forward ? world.stepForward(pose) : world.stepBack(pose);
    _commitWalkPose(world, next);
  }

  void _strafeWalk(_StructureData data, double distance) {
    final world = _walkWorld ?? WalkWorld(data.blocks);
    final pose = _walkPose ?? initialObserverPose(data.blocks);
    _commitWalkPose(world, world.stepStrafe(pose, distance));
  }

  void _commitWalkPose(WalkWorld world, ObserverPose next) {
    setState(() {
      _walkWorld = world;
      _walkPose = next;
      _selectedBlockId = null;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _saveWalkPose(next);
  }

  void _resetCamera(_StructureData data) {
    final camera = _camera;
    if (camera == null) return;
    final bounds = boundsForBlocks(data.blocks);
    setState(() {
      _camera = camera.fitTo(
        bounds,
        viewport: _viewportSize,
        focal: structureFocalFor(_viewportSize),
      );
      _cameraMovedManually = false;
    });
  }

  void _refitForViewport(Size size, _StructureData data) {
    final camera = _camera;
    if (camera == null ||
        _cameraMovedManually ||
        _cameraMode != _StructureCameraMode.orbit) {
      return;
    }
    _camera = camera.fitTo(
      boundsForBlocks(data.blocks),
      viewport: size,
      focal: structureFocalFor(size),
    );
  }

  void _onFaceTap(StructureFaceHit hit, _StructureData data) {
    final face = blockFaceFromPartType(hit.face.partType);
    if (face == null) return;
    setState(() {
      _selectedBlockId = hit.block.id;
      _highlightedBlockId = hit.block.id;
      _highlightedFacePartType = hit.face.partType;
    });
    _openBuildFaceSheet(hit.block, face, data);
  }

  Future<void> _openBuildFaceSheet(
    StructureBlock origin,
    BlockFace face,
    _StructureData data,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            key: const Key('build_face_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Adicionar na face',
                  style: TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 18,
                    color: IsekaiColors.goldSoft,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  key: const Key('build_add_floor'),
                  leading: const Icon(Icons.meeting_room),
                  title: const Text('Andar (ambiente)'),
                  onTap: () => Navigator.of(sheetContext).pop('floor'),
                ),
                for (final entry in _shapeNames.entries)
                  ListTile(
                    key: Key('build_shape_${entry.key}'),
                    leading: Icon(_shapeIcons[entry.key] ?? Icons.category),
                    title: Text(entry.value),
                    onTap: () =>
                        Navigator.of(sheetContext).pop('shape:${entry.key}'),
                  ),
                ListTile(
                  key: const Key('build_same_size'),
                  leading: const Icon(Icons.copy_outlined),
                  title: const Text('Mesmo tamanho'),
                  onTap: () => Navigator.of(sheetContext).pop('same'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (action == null) {
      setState(() {
        _highlightedBlockId = null;
        _highlightedFacePartType = null;
      });
      return;
    }
    if (action == 'floor') {
      await _addFloorSnapped(origin, face, data);
      return;
    }
    if (action == 'same') {
      await _addSameSizeSnapped(origin, face);
      return;
    }
    if (action.startsWith('shape:')) {
      final shape = action.substring('shape:'.length);
      await _addShapeSnapped(origin, face, shape);
    }
  }

  Future<void> _addFloorSnapped(
    StructureBlock origin,
    BlockFace face,
    _StructureData data,
  ) async {
    final environments =
        data.scenes.values
            .where((scene) => scene.type == 'environment')
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    if (environments.isEmpty) {
      showIsekaiMessage(
        context,
        'Crie um ambiente antes de adicionar um andar.',
      );
      return;
    }
    final sceneId = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('choose_environment_dialog'),
          title: const Text('Adicionar andar'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final scene in environments)
                  ListTile(
                    key: Key('choose_environment_${scene.id}'),
                    leading: const Icon(Icons.meeting_room),
                    title: Text(scene.name),
                    subtitle: Text(
                      '${_formatMeasure(scene.width ?? 4)} × '
                      '${_formatMeasure(scene.depth ?? 4)} × '
                      '${_formatMeasure(scene.height ?? 3)} m',
                    ),
                    onTap: () => Navigator.of(dialogContext).pop(scene.id),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (sceneId == null || !mounted) return;
    final scene = data.scenes[sceneId];
    if (scene == null) return;
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final plan = planBlockPlacement(
      origin: origin,
      face: face,
      sizeW: scene.width ?? 4.0,
      sizeD: scene.depth ?? 4.0,
      sizeH: scene.height ?? 3.0,
      existing: blocks,
      structureId: widget.structureId,
    );
    if (plan.status == BuildPlacementStatus.belowGround) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Abaixo do chão não pode]');
      return;
    }
    if (plan.status == BuildPlacementStatus.overlap) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final snap = plan.snap!;
    final created = StructureBlock(
      structureId: widget.structureId,
      sceneId: sceneId,
      posX: snap.posX,
      posY: snap.posY,
      posZ: snap.posZ,
      rotY: snap.rotY,
      sizeW: scene.width ?? 4.0,
      sizeD: scene.depth ?? 4.0,
      sizeH: scene.height ?? 3.0,
      sortOrder: blocks.length,
    );
    final newId = await DatabaseHelper.instance.insertStructureBlock(created);
    _pushUndo(
      _UndoEntry(
        label: 'criar',
        undo: () async => DatabaseHelper.instance.deleteStructureBlock(newId),
        redo: () async => _insertBlockPreservingId(created.copyWith(id: newId)),
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedBlockId = newId;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _reload();
    showIsekaiMessage(context, 'Andar adicionado');
  }

  Future<void> _addShapeSnapped(
    StructureBlock origin,
    BlockFace face,
    String shape,
  ) async {
    final result = await _showShapeForm(shape: shape);
    if (!mounted || result == null) return;
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final plan = planBlockPlacement(
      origin: origin,
      face: face,
      sizeW: result.sizeW,
      sizeD: result.sizeD,
      sizeH: result.sizeH,
      existing: blocks,
      shape: shape,
      structureId: widget.structureId,
    );
    if (plan.status == BuildPlacementStatus.belowGround) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Abaixo do chão não pode]');
      return;
    }
    if (plan.status == BuildPlacementStatus.overlap) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final snap = plan.snap!;
    final created = StructureBlock(
      structureId: widget.structureId,
      shape: shape,
      label: result.label,
      posX: snap.posX,
      posY: snap.posY,
      posZ: snap.posZ,
      rotY: snap.rotY,
      sizeW: result.sizeW,
      sizeD: result.sizeD,
      sizeH: result.sizeH,
      imagePath: result.imagePath,
      color: result.color,
      linkKind: result.linkKind,
      linkedStructureId: result.linkedStructureId,
      imageAdjustment: result.imageAdjustment,
      sortOrder: blocks.length,
    );
    final newId = await DatabaseHelper.instance.insertStructureBlock(created);
    _pushUndo(
      _UndoEntry(
        label: 'criar',
        undo: () async => DatabaseHelper.instance.deleteStructureBlock(newId),
        redo: () async => _insertBlockPreservingId(created.copyWith(id: newId)),
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedBlockId = newId;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _reload();
    showIsekaiMessage(context, 'Forma adicionada');
  }

  Future<void> _addSameSizeSnapped(
    StructureBlock origin,
    BlockFace face,
  ) async {
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final plan = planBlockPlacement(
      origin: origin,
      face: face,
      sizeW: origin.sizeW,
      sizeD: origin.sizeD,
      sizeH: origin.sizeH,
      existing: blocks,
      shape: origin.shape,
      structureId: widget.structureId,
    );
    if (plan.status == BuildPlacementStatus.belowGround) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Abaixo do chão não pode]');
      return;
    }
    if (plan.status == BuildPlacementStatus.overlap) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final snap = plan.snap!;
    final created = origin.copyWith(
      id: null,
      posX: snap.posX,
      posY: snap.posY,
      posZ: snap.posZ,
      rotY: snap.rotY,
      sortOrder: blocks.length,
    );
    final newId = await DatabaseHelper.instance.insertStructureBlock(created);
    _pushUndo(
      _UndoEntry(
        label: 'criar',
        undo: () async => DatabaseHelper.instance.deleteStructureBlock(newId),
        redo: () async => _insertBlockPreservingId(created.copyWith(id: newId)),
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedBlockId = newId;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _reload();
    showIsekaiMessage(
      context,
      origin.sceneId == null ? 'Forma adicionada' : 'Andar adicionado',
    );
  }

  StructureBlock? _nearestDoorBlock(_StructureData data, ObserverPose pose) {
    StructureBlock? nearest;
    var best = double.infinity;
    for (final block in data.blocks) {
      final sceneId = block.sceneId;
      if (sceneId == null || !data.scenes.containsKey(sceneId)) continue;
      if (!isNearDoor(pose, block)) continue;
      final portal = doorPortalFor(block);
      if (portal == null) continue;
      final dx = pose.x - portal.center.x;
      final dz = pose.z - portal.center.z;
      final distance = dx * dx + dz * dz;
      if (distance < best) {
        best = distance;
        nearest = block;
      }
    }
    return nearest;
  }

  Route<void> _fadeRoute(Widget page) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
          child: child,
        );
      },
    );
  }

  Future<void> _enterDoor(StructureBlock block, _StructureData data) async {
    final sceneId = block.sceneId;
    final face = block.doorFace;
    final portal = doorPortalFor(block);
    if (sceneId == null || face == null || portal == null) return;
    if (_doorPreloading) return;
    setState(() {
      _doorPreloading = true;
      _cameraMode = _StructureCameraMode.walk;
      _walkWorld = WalkWorld(data.blocks);
      _walkPose = portal.outsidePose;
      _selectedBlockId = null;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _saveWalkPose(portal.outsidePose);
    try {
      await Future.wait<void>([
        RoomScreen.preload(sceneId),
        Future<void>.delayed(const Duration(milliseconds: 140)),
      ]).timeout(
        const Duration(milliseconds: 1500),
        onTimeout: () => const <void>[],
      );
    } catch (_) {}
    if (!mounted) return;
    await Navigator.of(context)
        .push<void>(_fadeRoute(RoomScreen(sceneId: sceneId, entryFace: face)));
    if (!mounted) return;
    setState(() {
      _doorPreloading = false;
      _cameraMode = _StructureCameraMode.walk;
      _walkWorld = WalkWorld(data.blocks);
      _walkPose = portal.outsidePose;
    });
    _saveWalkPose(portal.outsidePose);
    _reload();
  }

  Future<void> _openBlockSheet(
    StructureBlock block,
    _StructureData data,
  ) async {
    final scene = block.sceneId == null ? null : data.scenes[block.sceneId];
    final orphan = block.sceneId != null && scene == null;
    final decorative = block.sceneId == null;
    final linkedId = block.linkedStructureId;
    final linked = linkedId == null ? null : data.structures[linkedId];
    final linkedTargetId = linked?.id == widget.structureId ? null : linked?.id;
    final canOpenLink = linkedTargetId != null;
    final title = orphan
        ? '[Ambiente não encontrado]'
        : decorative
        ? block.label ?? _shapeName(block.shape)
        : block.label ?? scene?.name ?? 'Andar';
    final subtitle = decorative
        ? '${_shapeName(block.shape)} • '
        : 'Andar ${block.sortOrder + 1} • ';
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          key: const Key('structure_block_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 18,
                    color: IsekaiColors.goldSoft,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$subtitle'
                  '${_formatMeasure(block.sizeW)} × '
                  '${_formatMeasure(block.sizeD)} × '
                  '${_formatMeasure(block.sizeH)} m',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: IsekaiColors.textMuted,
                  ),
                ),
                if (linked != null && block.linkKind != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Vínculo: ${_linkKindLabel(block.linkKind)} • ${linked.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: IsekaiColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (canOpenLink) ...[
                  SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      key: const Key('structure_open_link_button'),
                      onPressed: () =>
                          Navigator.of(sheetContext).pop('open_link'),
                      icon: const Icon(Icons.link),
                      label: Text(
                        block.linkKind == 'portal' ? 'Entrar' : 'Abrir vínculo',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (!orphan && scene?.id != null)
                  FilledButton.icon(
                    key: const Key('structure_enter_button'),
                    onPressed: () => Navigator.of(sheetContext).pop('enter'),
                    icon: const Icon(Icons.meeting_room),
                    label: const Text('Entrar'),
                  ),
                if (!orphan && scene?.id != null) const SizedBox(height: 8),
                FilledButton.icon(
                  key: const Key('structure_edit_block_button'),
                  onPressed: () => Navigator.of(sheetContext).pop('edit'),
                  icon: const Icon(Icons.tune),
                  label: const Text('Editar'),
                ),
                const SizedBox(height: 8),
                if (decorative) ...[
                  const Text(
                    '[Formas são só exteriores]',
                    style: TextStyle(
                      fontSize: 12,
                      color: IsekaiColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('shape_dress_button'),
                    onPressed: () => Navigator.of(sheetContext).pop('dress'),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Vestir forma'),
                  ),
                  if ((block.imagePath ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('shape_clear_image_button'),
                      onPressed: () =>
                          Navigator.of(sheetContext).pop('clear_image'),
                      icon: const Icon(Icons.image_not_supported_outlined),
                      label: const Text('Remover imagem'),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  key: const Key('structure_duplicate_button'),
                  onPressed: () => Navigator.of(sheetContext).pop('duplicate'),
                  icon: const Icon(Icons.copy),
                  label: const Text('Duplicar'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('structure_remove_block_button'),
                  onPressed: () => Navigator.of(sheetContext).pop('remove'),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(decorative ? 'Remover forma' : 'Remover andar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'open_link' && linkedTargetId != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StructureScreen(structureId: linkedTargetId),
        ),
      );
      if (mounted) _reload();
      return;
    }
    if (action == 'enter' && scene != null && scene.id != null) {
      if (block.doorFace != null) {
        await _enterDoor(block, data);
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => RoomScreen(sceneId: scene.id)),
      );
      if (mounted) _reload();
      return;
    }
    if (action == 'edit') {
      await _editBlock(block);
      return;
    }
    if (action == 'dress' && decorative) {
      await _dressShape(block);
      return;
    }
    if (action == 'clear_image' && decorative) {
      await _clearShapeImage(block);
      return;
    }
    if (action == 'duplicate') {
      await _duplicateBlock(block);
      return;
    }
    if (action == 'remove' && block.id != null) {
      final removed = block.copyWith();
      await DatabaseHelper.instance.deleteStructureBlock(block.id!);
      _pushUndo(
        _UndoEntry(
          label: 'remover',
          undo: () async {
            await _insertBlockPreservingId(removed);
          },
          redo: () async {
            final id = removed.id;
            if (id != null) {
              await DatabaseHelper.instance.deleteStructureBlock(id);
            }
          },
        ),
      );
      if (!mounted) return;
      _selectedBlockId = null;
      _reload();
      showIsekaiMessage(
        context,
        decorative ? 'Forma removida' : 'Andar removido',
      );
    }
  }

  Future<void> _addFloor(_StructureData data) async {
    final environments =
        data.scenes.values
            .where((scene) => scene.type == 'environment')
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    if (environments.isEmpty) {
      showIsekaiMessage(
        context,
        'Crie um ambiente antes de adicionar um andar.',
      );
      return;
    }
    final sceneId = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('choose_environment_dialog'),
          title: const Text('Adicionar andar'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final scene in environments)
                  ListTile(
                    key: Key('choose_environment_${scene.id}'),
                    leading: const Icon(Icons.meeting_room),
                    title: Text(scene.name),
                    subtitle: Text(
                      '${_formatMeasure(scene.width ?? 4)} × '
                      '${_formatMeasure(scene.depth ?? 4)} × '
                      '${_formatMeasure(scene.height ?? 3)} m',
                    ),
                    onTap: () => Navigator.of(dialogContext).pop(scene.id),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (sceneId == null || !mounted) {
      return;
    }
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final scene = data.scenes[sceneId];
    final y = blocks.fold<double>(0, (sum, block) => sum + block.sizeH);
    final created = StructureBlock(
      structureId: widget.structureId,
      sceneId: sceneId,
      posY: y,
      sizeW: scene?.width ?? 4.0,
      sizeD: scene?.depth ?? 4.0,
      sizeH: scene?.height ?? 3.0,
      sortOrder: blocks.length,
    );
    final newId = await DatabaseHelper.instance.insertStructureBlock(created);
    _pushUndo(
      _UndoEntry(
        label: 'criar',
        undo: () async => DatabaseHelper.instance.deleteStructureBlock(newId),
        redo: () async => _insertBlockPreservingId(created.copyWith(id: newId)),
      ),
    );
    if (!mounted) {
      return;
    }
    _reload();
    showIsekaiMessage(context, 'Andar adicionado');
  }

  Future<void> _showAddSheet(_StructureData data) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            key: const Key('structure_add_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  key: const Key('add_floor_button'),
                  leading: const Icon(Icons.meeting_room),
                  title: const Text('Andar (ambiente)'),
                  onTap: () => Navigator.of(sheetContext).pop('floor'),
                ),
                ListTile(
                  key: const Key('add_shape_button'),
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Forma'),
                  onTap: () => Navigator.of(sheetContext).pop('shape'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'floor') {
      await _addFloor(data);
      return;
    }
    final shape = await _showShapeChoice();
    if (!mounted || shape == null) return;
    await _addShape(shape);
  }

  Future<void> _showPrefabSheet() async {
    var customPrefabs = await DatabaseHelper.instance.getCustomPrefabs();
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Future<void> saveFromSheet(bool selectedOnly) async {
            final saved = await _saveCustomPrefab(
              sheetContext,
              selectedOnly: selectedOnly,
            );
            if (saved != null && mounted) {
              setSheetState(() {
                customPrefabs = <CustomPrefab>[...customPrefabs, saved];
              });
            }
          }

          Future<void> renameFromSheet(CustomPrefab prefab) async {
            final updated = await _renameCustomPrefab(sheetContext, prefab);
            if (updated != null && mounted) {
              setSheetState(() {
                customPrefabs = [
                  for (final item in customPrefabs)
                    if (item.id == updated.id) updated else item,
                ];
              });
            }
          }

          Future<void> deleteFromSheet(CustomPrefab prefab) async {
            final deleted = await _deleteCustomPrefab(sheetContext, prefab);
            if (deleted && mounted) {
              setSheetState(() {
                customPrefabs = [
                  for (final item in customPrefabs)
                    if (item.id != prefab.id) item,
                ];
              });
            }
          }

          return SafeArea(
            child: SingleChildScrollView(
              key: const Key('prefab_sheet'),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Prefabs',
                    style: TextStyle(
                      fontFamily: isekaiSerif,
                      fontSize: 18,
                      color: IsekaiColors.goldSoft,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      key: const Key('prefab_save_selected_button'),
                      onPressed: _selectedBlockId == null
                          ? null
                          : () => saveFromSheet(true),
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('Salvar seleção como prefab'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      key: const Key('prefab_save_structure_button'),
                      onPressed: () => saveFromSheet(false),
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Salvar estrutura como prefab'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (customPrefabs.isNotEmpty) ...[
                    const Text(
                      'Meus prefabs',
                      style: TextStyle(
                        fontFamily: isekaiSerif,
                        fontSize: 15,
                        color: IsekaiColors.goldSoft,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final prefab in customPrefabs)
                      ListTile(
                        key: Key('prefab_option_custom_${prefab.id ?? 0}'),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        leading: const Icon(Icons.bookmark_outline),
                        title: Text(prefab.name),
                        subtitle: Text(
                          '${customPrefabCategoryLabel(prefab.category)} • '
                          '${prefab.blocks.length} blocos',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: Key('prefab_rename_${prefab.id ?? 0}'),
                              tooltip: 'Renomear prefab',
                              onPressed: () => renameFromSheet(prefab),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              key: Key('prefab_delete_${prefab.id ?? 0}'),
                              tooltip: 'Excluir prefab',
                              onPressed: () => deleteFromSheet(prefab),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        onTap: () =>
                            Navigator.of(sheetContext)
                                .pop('custom_${prefab.id ?? 0}'),
                      ),
                    Divider(color: IsekaiColors.gold.withValues(alpha: 0.3)),
                  ],
                  const Text(
                    'Nativos',
                    style: TextStyle(
                      fontFamily: isekaiSerif,
                      fontSize: 15,
                      color: IsekaiColors.goldSoft,
                    ),
                  ),
                  for (final prefab in prefabCatalog)
                    ListTile(
                      key: Key('prefab_option_${prefab.key}'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(_prefabIcon(prefab.key)),
                      title: Text(prefab.name),
                      subtitle: Text(
                        '${prefab.blocks.length} blocos • ${prefab.description}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.of(sheetContext).pop(prefab.key),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || choice == null) return;
    if (choice.startsWith('custom_')) {
      final id = int.tryParse(choice.substring('custom_'.length));
      if (id != null) await _addCustomPrefab(id);
      return;
    }
    await _addPrefab(choice);
  }

  Future<({String name, String category})?> _showCustomPrefabDialog(
    BuildContext dialogContext, {
    required String title,
    String initialName = '',
    String initialCategory = defaultCustomPrefabCategory,
  }) {
    return showDialog<({String name, String category})>(
      context: dialogContext,
      builder: (_) => _CustomPrefabDialog(
        title: title,
        initialName: initialName,
        initialCategory: initialCategory,
      ),
    );
  }

  Future<CustomPrefab?> _saveCustomPrefab(
    BuildContext dialogContext, {
    required bool selectedOnly,
  }) async {
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final source = selectedOnly
        ? blocks.where((block) => block.id == _selectedBlockId).toList()
        : blocks.where((block) => block.sceneId == null).toList();
    if (source.isEmpty) {
      if (mounted) {
        showIsekaiMessage(
          context,
          selectedOnly
              ? 'Selecione um bloco para salvar.'
              : 'Adicione formas antes de salvar um prefab.',
        );
      }
      return null;
    }
    if (!mounted || !dialogContext.mounted) return null;
    final details = await _showCustomPrefabDialog(
      dialogContext,
      title: selectedOnly
          ? 'Salvar seleção como prefab'
          : 'Salvar estrutura como prefab',
    );
    if (details == null || !mounted) return null;
    final now = DateTime.now();
    final prefab = CustomPrefab(
      name: details.name,
      category: details.category,
      blocks: normalizePrefabBlocks(source),
      createdAt: now,
      updatedAt: now,
    );
    final id = await DatabaseHelper.instance.insertCustomPrefab(prefab);
    if (mounted) showIsekaiMessage(context, 'Prefab salvo');
    return prefab.copyWith(id: id);
  }

  Future<CustomPrefab?> _renameCustomPrefab(
    BuildContext dialogContext,
    CustomPrefab prefab,
  ) async {
    final details = await _showCustomPrefabDialog(
      dialogContext,
      title: 'Renomear prefab',
      initialName: prefab.name,
      initialCategory: prefab.category,
    );
    if (details == null || !mounted) return null;
    final updated = prefab.copyWith(
      name: details.name,
      category: details.category,
      updatedAt: DateTime.now(),
    );
    await DatabaseHelper.instance.updateCustomPrefab(updated);
    if (mounted) showIsekaiMessage(context, 'Prefab atualizado');
    return updated;
  }

  Future<bool> _deleteCustomPrefab(
    BuildContext dialogContext,
    CustomPrefab prefab,
  ) async {
    final confirmed = await showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        key: const Key('prefab_delete_dialog'),
        title: const Text('Excluir prefab'),
        content: Text('Excluir "${prefab.name}" da biblioteca?'),
        actions: [
          TextButton(
            key: const Key('prefab_delete_cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('prefab_delete_confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || prefab.id == null || !mounted) return false;
    await DatabaseHelper.instance.deleteCustomPrefab(prefab.id!);
    if (mounted) showIsekaiMessage(context, 'Prefab excluído');
    return true;
  }

  Future<void> _addCustomPrefab(int id) async {
    final prefab = await DatabaseHelper.instance.getCustomPrefabById(id);
    if (prefab == null || prefab.blocks.isEmpty) return;
    await _addPrefabTemplate(customPrefabTemplate(prefab));
  }

  Future<void> _addPrefab(String key) async {
    final prefab = prefabByKey(key);
    if (prefab == null) return;
    await _addPrefabTemplate(prefab);
  }

  Future<void> _addPrefabTemplate(PrefabTemplate prefab) async {
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final created = placePrefabAtFreePoint(
      prefab: prefab,
      structureId: widget.structureId,
      existing: blocks,
    );
    if (created == null) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Sem espaço livre]');
      return;
    }
    final ids = await DatabaseHelper.instance.insertStructureBlocks(created);
    final saved = <StructureBlock>[
      for (var i = 0; i < created.length; i++) created[i].copyWith(id: ids[i]),
    ];
    _pushUndo(
      _UndoEntry(
        label: 'prefab',
        undo: () async {
          for (final id in ids) {
            await DatabaseHelper.instance.deleteStructureBlock(id);
          }
        },
        redo: () async {
          await DatabaseHelper.instance.insertStructureBlocks(saved);
        },
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedBlockId = ids.first;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _reload();
    showIsekaiMessage(context, 'Prefab adicionado');
  }

  Future<String?> _showShapeChoice() {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            key: const Key('shape_choice_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Escolha a forma',
                  style: TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 18,
                    color: IsekaiColors.goldSoft,
                  ),
                ),
                const SizedBox(height: 12),
                for (final entry in _shapeNames.entries)
                  ListTile(
                    key: Key('shape_option_${entry.key}'),
                    leading: Icon(_shapeIcons[entry.key] ?? Icons.category),
                    title: Text(entry.value),
                    onTap: () => Navigator.of(sheetContext).pop(entry.key),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<String?> _pickShapeImage() async {
    final override = widget.pickShapeImage;
    if (override != null) return override();
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    return FileService().saveImagePermanently(picked.path);
  }

  Future<void> _openSurfaceLayersForBlock(StructureBlock block) async {
    final blockId = block.id;
    if (blockId == null) return;
    final bake = await showSurfaceLayersSheet(
      context,
      targetType: 'structure_block',
      targetId: blockId,
      pickImage: _pickShapeImage,
      onChanged: () {
        if (mounted) _reload();
      },
    );
    if (!mounted || bake != true) return;
    await _bakeBlock(blockId);
  }

  Future<void> _bakeBlock(int blockId) async {
    final db = DatabaseHelper.instance;
    final blocks = await db.getBlocksForStructure(widget.structureId);
    StructureBlock? block;
    for (final item in blocks) {
      if (item.id == blockId) {
        block = item;
        break;
      }
    }
    if (block == null) return;
    final layers = await db.getSurfaceLayersForTarget(
      'structure_block',
      blockId,
    );
    if (layers.isEmpty) return;
    final path = await SurfaceLayerComposer().bake(
      baseImagePath: block.imagePath,
      baseAdjustment: block.imageAdjustment,
      layers: layers,
    );
    if (!mounted) return;
    if (path == null) {
      showIsekaiMessage(context, 'Não foi possível fundir as camadas.');
      return;
    }
    final before = block;
    final after = block.copyWith(
      imagePath: path,
      imageAdjustment: const ImageUvAdjustment(),
    );
    await db.updateStructureBlock(after);
    await db.deleteSurfaceLayersForTarget('structure_block', blockId);
    _pushUndo(
      _UndoEntry(
        label: 'fundir camadas',
        undo: () async {
          await db.updateStructureBlock(before);
          await db.deleteSurfaceLayersForTarget('structure_block', blockId);
          for (final layer in layers) {
            await db.insertSurfaceLayer(layer);
          }
        },
        redo: () async {
          await db.updateStructureBlock(after);
          await db.deleteSurfaceLayersForTarget('structure_block', blockId);
        },
      ),
    );
    _reload();
    if (!mounted) return;
    showIsekaiMessage(context, 'Camadas fundidas em imagem única.');
  }

  Future<_ShapeFormResult?> _showShapeForm({
    required String shape,
    StructureBlock? block,
    bool includePosition = false,
  }) {
    final targets =
        _knownStructures
            .where(
              (structure) =>
                  structure.id != null && structure.id != widget.structureId,
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return showModalBottomSheet<_ShapeFormResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ShapeFormSheet(
        shape: shape,
        block: block,
        pickImage: _pickShapeImage,
        includePosition: includePosition,
        decorative: block == null || block.sceneId == null,
        structures: targets,
      ),
    );
  }

  StructureBlock? _selectedBlock(_StructureData data) {
    final id = _selectedBlockId;
    if (id == null) return null;
    for (final b in data.blocks) {
      if (b.id == id) return b;
    }
    return null;
  }

  Future<void> _moveSelectedBy(
    _StructureData data, {
    double dx = 0,
    double dy = 0,
    double dz = 0,
  }) async {
    final block = _selectedBlock(data);
    if (block == null || block.id == null) return;
    final moved = block.copyWith(
      posX: block.posX + dx,
      posY: block.posY + dy,
      posZ: block.posZ + dz,
    );
    if (moved.posY < -1e-6) {
      showIsekaiMessage(context, '[Abaixo do chão não pode]');
      return;
    }
    final clamped = moved.posY < 0 ? moved.copyWith(posY: 0) : moved;
    final others = data.blocks.where((b) => b.id != block.id).toList();
    if (overlapsAny(clamped, others, ignoreId: block.id)) {
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final before = block.copyWith();
    final after = clamped.copyWith();
    await DatabaseHelper.instance.updateStructureBlock(after);
    _pushUndo(
      _UndoEntry(
        label: 'mover',
        undo: () async => DatabaseHelper.instance.updateStructureBlock(before),
        redo: () async => DatabaseHelper.instance.updateStructureBlock(after),
      ),
    );
    if (!mounted) return;
    _reload();
  }

  Future<void> _rotateSelectedBy(
    _StructureData data,
    StructureBlock block,
    double delta,
  ) async {
    if (block.id == null) return;
    var next = block.rotY + delta;
    while (next > 180) {
      next -= 360;
    }
    while (next < -180) {
      next += 360;
    }
    final rotated = block.copyWith(rotY: next);
    final others = data.blocks.where((b) => b.id != block.id).toList();
    if (overlapsAny(rotated, others, ignoreId: block.id)) {
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final before = block.copyWith();
    final after = rotated.copyWith();
    await DatabaseHelper.instance.updateStructureBlock(after);
    _pushUndo(
      _UndoEntry(
        label: 'girar',
        undo: () async => DatabaseHelper.instance.updateStructureBlock(before),
        redo: () async => DatabaseHelper.instance.updateStructureBlock(after),
      ),
    );
    if (!mounted) return;
    _reload();
  }

  Future<void> _duplicateBlock(StructureBlock origin) async {
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final size = (w: origin.sizeW, d: origin.sizeD, h: origin.sizeH);
    const tryFaces = [
      BlockFace.east,
      BlockFace.north,
      BlockFace.west,
      BlockFace.south,
      BlockFace.top,
    ];
    SnapResult? chosen;
    for (final face in tryFaces) {
      final snap = snapNewBlock(ofBlock: origin, face: face, newSize: size);
      if (snap == null) continue;
      final cand = candidateBlock(
        structureId: widget.structureId,
        shape: origin.shape,
        snap: snap,
        sizeW: size.w,
        sizeD: size.d,
        sizeH: size.h,
      );
      if (!overlapsAny(cand, blocks)) {
        chosen = snap;
        break;
      }
    }
    if (chosen == null) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Sem espaço livre]');
      return;
    }
    final newId = await DatabaseHelper.instance.insertStructureBlock(
      origin.copyWith(
        id: null,
        posX: chosen.posX,
        posY: chosen.posY,
        posZ: chosen.posZ,
        rotY: chosen.rotY,
        sortOrder: blocks.length,
      ),
    );
    _pushUndo(
      _UndoEntry(
        label: 'duplicar',
        undo: () async => DatabaseHelper.instance.deleteStructureBlock(newId),
        redo: () async {
          await _insertBlockPreservingId(
            origin.copyWith(
              id: newId,
              posX: chosen!.posX,
              posY: chosen.posY,
              posZ: chosen.posZ,
              rotY: chosen.rotY,
              sortOrder: blocks.length,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedBlockId = newId;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _reload();
    showIsekaiMessage(context, 'Bloco duplicado');
  }

  Future<void> _addShape(String shape) async {
    final result = await _showShapeForm(shape: shape);
    if (!mounted || result == null) return;
    final before = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    var top = 0.0;
    for (final b in before) {
      final t = b.posY + b.sizeH;
      if (t > top) top = t;
    }
    final created = StructureBlock(
      structureId: widget.structureId,
      shape: shape,
      label: result.label,
      posY: shape == 'plane' ? 0 : top,
      sizeW: result.sizeW,
      sizeD: result.sizeD,
      sizeH: result.sizeH,
      rotY: result.rotY,
      imagePath: result.imagePath,
      color: result.color,
      linkKind: result.linkKind,
      linkedStructureId: result.linkedStructureId,
      imageAdjustment: result.imageAdjustment,
      sortOrder: before.length,
    );
    final newId = await DatabaseHelper.instance.insertStructureBlock(created);
    _pushUndo(
      _UndoEntry(
        label: 'criar',
        undo: () async => DatabaseHelper.instance.deleteStructureBlock(newId),
        redo: () async => _insertBlockPreservingId(created.copyWith(id: newId)),
      ),
    );
    if (!mounted) return;
    _reload();
    showIsekaiMessage(context, 'Forma adicionada');
  }

  Future<void> _editBlock(StructureBlock block) async {
    final result = await _showShapeForm(
      shape: block.shape,
      block: block,
      includePosition: true,
    );
    if (!mounted || result == null) return;
    final clearLabel = result.label == null || result.label!.trim().isEmpty;
    final decorative = block.sceneId == null;
    final updated = block.copyWith(
      label: clearLabel ? null : result.label!.trim(),
      clearLabel: clearLabel,
      posX: result.posX,
      posY: result.posY,
      posZ: result.posZ,
      sizeW: result.sizeW,
      sizeD: result.sizeD,
      sizeH: result.sizeH,
      rotY: result.rotY,
      imagePath: decorative ? result.imagePath : null,
      clearImage: decorative && result.clearImage,
      color: decorative ? result.color : null,
      clearColor: decorative && result.clearColor,
      doorFace: decorative ? null : result.doorFace,
      clearDoorFace: decorative || result.doorFace == null,
      linkKind: result.linkKind,
      linkedStructureId: result.linkedStructureId,
      clearLink: result.linkKind == null || result.linkedStructureId == null,
      imageAdjustment: decorative
          ? result.imageAdjustment
          : block.imageAdjustment,
    );
    await DatabaseHelper.instance.updateStructureBlock(updated);
    _pushUndo(
      _UndoEntry(
        label: 'editar',
        undo: () async =>
            DatabaseHelper.instance.updateStructureBlock(block.copyWith()),
        redo: () async =>
            DatabaseHelper.instance.updateStructureBlock(updated.copyWith()),
      ),
    );
    if (!mounted) return;
    _reload();
    showIsekaiMessage(
      context,
      decorative ? 'Forma atualizada' : 'Andar atualizado',
    );
  }

  Future<void> _dressShape(StructureBlock block) async {
    final path = await _pickShapeImage();
    if (!mounted || path == null) return;
    await DatabaseHelper.instance.updateStructureBlock(
      block.copyWith(imagePath: path, clearImage: false),
    );
    if (!mounted) return;
    _reload();
    showIsekaiMessage(context, 'Imagem aplicada');
  }

  Future<void> _clearShapeImage(StructureBlock block) async {
    await DatabaseHelper.instance.updateStructureBlock(
      block.copyWith(clearImage: true),
    );
    if (!mounted) return;
    _reload();
    showIsekaiMessage(context, 'Imagem removida');
  }

  Future<void> _moveBlock(StructureBlock block, bool up) async {
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      widget.structureId,
    );
    final index = blocks.indexWhere((item) => item.id == block.id);
    if (index < 0) return;
    final target = up ? index + 1 : index - 1;
    if (target < 0 || target >= blocks.length) return;
    final reordered = List<StructureBlock>.of(blocks);
    final moving = reordered.removeAt(index);
    reordered.insert(target, moving);
    await DatabaseHelper.instance.reorderStructureBlocks(
      widget.structureId,
      reordered.map((item) => item.id!).toList(),
    );
    if (!mounted) {
      return;
    }
    _reload();
  }

  Future<void> _removeBlock(StructureBlock block) async {
    final id = block.id;
    if (id == null) return;
    final removed = block.copyWith();
    await DatabaseHelper.instance.deleteStructureBlock(id);
    _pushUndo(
      _UndoEntry(
        label: 'remover',
        undo: () async {
          await _insertBlockPreservingId(removed);
        },
        redo: () async {
          final rid = removed.id;
          if (rid != null) {
            await DatabaseHelper.instance.deleteStructureBlock(rid);
          }
        },
      ),
    );
    if (!mounted) {
      return;
    }
    _reload();
    showIsekaiMessage(context, 'Andar removido');
  }

  Future<void> _renameBlock(StructureBlock block) async {
    final id = block.id;
    if (id == null) return;
    final controller = TextEditingController(text: block.label ?? '');
    final label = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('rename_block_label_dialog'),
          title: const Text('Nome do andar'),
          content: TextField(
            key: const Key('rename_block_label_field'),
            controller: controller,
            decoration: const InputDecoration(labelText: 'Rótulo opcional'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('save_block_label_button'),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || label == null) return;
    await DatabaseHelper.instance.updateStructureBlock(
      label.isEmpty
          ? block.copyWith(clearLabel: true)
          : block.copyWith(label: label),
    );
    if (!mounted) {
      return;
    }
    _reload();
  }

  Future<void> _openEnvironment(Scene scene) async {
    final sceneId = scene.id;
    if (sceneId == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => RoomScreen(sceneId: sceneId)),
    );
    if (!mounted) {
      return;
    }
    _reload();
  }

  PopupMenuButton<String> _viewMenu(_StructureData data) {
    return PopupMenuButton<String>(
      key: const Key('structure_view_toggle'),
      icon: const Icon(Icons.more_vert),
      tooltip: 'Mais opções',
      onSelected: (value) {
        if (value == 'toggle') _toggleView();
        if (value == 'undo') _doUndo();
        if (value == 'redo') _doRedo();
      },
      itemBuilder: (menuContext) => [
        PopupMenuItem<String>(
          key: const Key('structure_view_toggle_option'),
          value: 'toggle',
          child: Text(
            _viewMode == StructureViewMode.outside
                ? 'Ver lista'
                : 'Ver por fora',
          ),
        ),
        PopupMenuItem<String>(
          key: const Key('structure_undo_button'),
          value: 'undo',
          enabled: _undoStack.isNotEmpty,
          child: const Text('Desfazer'),
        ),
        PopupMenuItem<String>(
          key: const Key('structure_redo_button'),
          value: 'redo',
          enabled: _redoStack.isNotEmpty,
          child: const Text('Refazer'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_StructureData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final data = snapshot.data;
        if (snapshot.hasError || data == null || data.structure == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Estrutura')),
            body: const Center(child: Text('Estrutura não encontrada')),
          );
        }
        final structure = data.structure!;
        final ascending = data.blocks;
        final displayBlocks = ascending.reversed.toList();
        final walkMode =
            _cameraMode == _StructureCameraMode.walk &&
            _viewMode == StructureViewMode.outside &&
            _walkPose != null;
        final walkBlocks = walkMode
            ? cullBlocksByDistance(data.blocks, _walkPose!)
            : data.blocks;
        final nearDoor = walkMode ? _nearestDoorBlock(data, _walkPose!) : null;
        final selectedBlock = _selectedBlock(data);
        final totalHeight = ascending.fold<double>(
          0,
          (sum, block) => sum + block.sizeH,
        );
        return Scaffold(
          appBar: AppBar(
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(structure.name),
            ),
          ),
          body: Column(
            children: [
              _StructureModeSwitch(
                buildMode: _buildMode,
                onChanged: _setBuildMode,
              ),
              _StructureCommandBar(
                outside: _viewMode == StructureViewMode.outside,
                walkMode: walkMode,
                buildMode: _buildMode,
                buildGrid: _buildGrid,
                directDragEnabled: _directDragEnabled,
                canDirectDrag: selectedBlock != null,
                cameraReady: _camera != null,
                cameraMode: _cameraMode,
                onAdd: () => _showAddSheet(data),
                onGridChanged: _setBuildGrid,
                onToggleDirectDrag: _toggleDirectDrag,
                onResetCamera: () => _resetCamera(data),
                onOrbit: () => _setCameraMode(_StructureCameraMode.orbit, data),
                onWalk: () => _setCameraMode(_StructureCameraMode.walk, data),
                viewMenu: _viewMenu(data),
              ),
              Expanded(
                child: _viewMode == StructureViewMode.outside && _camera != null
                    ? Column(
                        children: [
                          Expanded(
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Structure3DView(
                                    blocks: walkBlocks,
                                    scenes: data.scenes,
                                    parts: data.parts,
                                    surfaceLayers: data.surfaceLayers,
                                    camera: _camera!,
                                    selectedBlockId: _selectedBlockId,
                                    buildMode: _buildMode,
                                    directDragEnabled:
                                        _buildMode && _directDragEnabled,
                                    dragPreviewBlock: _dragPreviewBlock,
                                    onDragSelectedStart: () =>
                                        _beginSelectedDrag(data),
                                    onDragSelectedUpdate: (target) =>
                                        _updateSelectedDrag(target, data),
                                    onDragSelectedEnd: () =>
                                        _finishSelectedDrag(data),
                                    onDragSelectedCancel: () {
                                      if (mounted) {
                                        setState(_clearDragState);
                                      }
                                    },
                                    walkMode: walkMode,
                                    walkPose: _walkPose,
                                    walkLookSensitivity: _walkHighSensitivity
                                        ? walkHighSensitivityFactor
                                        : 1.0,
                                    onWalkPoseChanged: (pose) {
                                      setState(() {
                                        _walkPose = pose;
                                        _selectedBlockId = null;
                                        _highlightedBlockId = null;
                                        _highlightedFacePartType = null;
                                        _directDragEnabled = false;
                                        _clearDragState();
                                      });
                                      _saveWalkPose(pose);
                                    },
                                    highlightedBlockId: _highlightedBlockId,
                                    highlightedFacePartType:
                                        _highlightedFacePartType,
                                    onCameraChanged: (camera) {
                                      setState(() {
                                        _camera = camera;
                                        _cameraMovedManually = true;
                                      });
                                    },
                                    onSelectBlock: (block) {
                                      setState(() {
                                        _selectedBlockId = block?.id;
                                        _highlightedBlockId = null;
                                        _highlightedFacePartType = null;
                                        _clearDragState();
                                        if (block == null) {
                                          _directDragEnabled = false;
                                        }
                                      });
                                      if (block != null && !_buildMode) {
                                        _openBlockSheet(block, data);
                                      }
                                    },
                                    onFaceTap: (hit) => _onFaceTap(hit, data),
                                    onViewportChanged: (size) {
                                      if (_viewportSize == size) return;
                                      setState(() {
                                        _viewportSize = size;
                                        _refitForViewport(size, data);
                                      });
                                    },
                                  ),
                                ),
                                if (_buildMode)
                                  Positioned(
                                    top: 8,
                                    left: 12,
                                    right: 12,
                                    child: IgnorePointer(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _StructureBuildHintChip(
                                            selected: selectedBlock != null,
                                          ),
                                          if (selectedBlock != null) ...[
                                            const SizedBox(height: 4),
                                            _StructureMeasureRuler(
                                              block:
                                                  _dragPreviewBlock ??
                                                  selectedBlock,
                                              grid: _buildGrid,
                                              origin: _dragOriginBlock,
                                              blocked: _dragBlocked,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                if (walkMode && nearDoor != null)
                                  Positioned(
                                    right: 12,
                                    bottom: 152,
                                    child: SizedBox(
                                      height: 48,
                                      child: FilledButton.icon(
                                        key: const Key(
                                          'structure_door_enter_button',
                                        ),
                                        onPressed: () =>
                                            _enterDoor(nearDoor, data),
                                        icon: const Icon(
                                          Icons.door_front_door_outlined,
                                        ),
                                        label: const Text('Entrar'),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: IsekaiColors.gold,
                                          foregroundColor:
                                              IsekaiColors.background,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (walkMode)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: _StructureWalkBar(
                                      pose: _walkPose!,
                                      onBack: () => _stepWalk(data, false),
                                      onForward: () => _stepWalk(data, true),
                                      onStrafeLeft: () =>
                                          _strafeWalk(data, -walkDefaultStep),
                                      onStrafeRight: () =>
                                          _strafeWalk(data, walkDefaultStep),
                                      sensitivityHigh: _walkHighSensitivity,
                                      onToggleSensitivity:
                                          _toggleWalkSensitivity,
                                    ),
                                  ),
                                Positioned.fill(
                                  child: AbsorbPointer(
                                    absorbing: _doorPreloading,
                                    child: IgnorePointer(
                                      child: AnimatedOpacity(
                                        key: const Key('structure_door_scrim'),
                                        opacity: _doorPreloading ? 1 : 0,
                                        duration: const Duration(
                                          milliseconds: 140,
                                        ),
                                        child: ColoredBox(
                                          color: IsekaiColors.background
                                              .withValues(alpha: 0.62),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_buildMode)
                            _StructureBuildDrawer(
                              collapsed: _drawerCollapsed,
                              onCollapse: () =>
                                  setState(() => _drawerCollapsed = true),
                              onExpand: () =>
                                  setState(() => _drawerCollapsed = false),
                              selectedBlock: selectedBlock,
                              step: _buildGrid,
                              onAdd: () => _showAddSheet(data),
                              onPrefab: _showPrefabSheet,
                              onDuplicate: () {
                                final block = _selectedBlock(data);
                                if (block != null) _duplicateBlock(block);
                              },
                              onEdit: () {
                                final block = _selectedBlock(data);
                                if (block != null) _editBlock(block);
                              },
                              onRemove: () {
                                final block = _selectedBlock(data);
                                if (block != null) _removeBlock(block);
                              },
                              onRotate: () {
                                final block = _selectedBlock(data);
                                if (block != null) {
                                  _rotateSelectedBy(data, block, 15);
                                }
                              },
                              onMove:
                                  ({
                                    double dx = 0,
                                    double dy = 0,
                                    double dz = 0,
                                  }) => _moveSelectedBy(
                                    data,
                                    dx: dx,
                                    dy: dy,
                                    dz: dz,
                                  ),
                            ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                        children: [
                          Container(
                            key: const Key('structure_summary'),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: IsekaiColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: IsekaiColors.gold.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const IsekaiIconFrame(icon: Icons.domain),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '${_andarLabel(ascending.length)} • '
                                    'soma das alturas ${_formatMeasure(totalHeight)} m',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: isekaiSerif,
                                      color: IsekaiColors.text,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (displayBlocks.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 36),
                              child: Text(
                                'Nenhum andar nesta estrutura.\n'
                                'Use Adicionar para empilhar um ambiente.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: IsekaiColors.textMuted),
                              ),
                            ),
                          for (final block in displayBlocks) ...[
                            _BlockCard(
                              block: block,
                              floorNumber: block.sortOrder + 1,
                              scene: block.sceneId == null
                                  ? null
                                  : data.scenes[block.sceneId],
                              canMoveUp:
                                  ascending.indexWhere(
                                    (item) => item.id == block.id,
                                  ) <
                                  ascending.length - 1,
                              canMoveDown:
                                  ascending.indexWhere(
                                    (item) => item.id == block.id,
                                  ) >
                                  0,
                              onTap:
                                  block.sceneId != null &&
                                      data.scenes.containsKey(block.sceneId)
                                  ? () => _openEnvironment(
                                      data.scenes[block.sceneId]!,
                                    )
                                  : null,
                              onMoveUp: () => _moveBlock(block, true),
                              onMoveDown: () => _moveBlock(block, false),
                              onRename: block.sceneId == null
                                  ? () => _editBlock(block)
                                  : () => _renameBlock(block),
                              onRemove: () => _removeBlock(block),
                              onLayers: block.id == null
                                  ? null
                                  : () => _openSurfaceLayersForBlock(block),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

typedef _MoveStepCallback = Future<void> Function({
  double dx,
  double dy,
  double dz,
});

class _StructureModeSwitch extends StatelessWidget {
  const _StructureModeSwitch({
    required this.buildMode,
    required this.onChanged,
  });

  final bool buildMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('structure_mode_switch'),
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: IsekaiColors.surfaceHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: IsekaiColors.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeSegment(
              keyValue: const Key('structure_build_toggle'),
              label: 'Construir',
              icon: Icons.construction,
              selected: buildMode,
              selectedColor: IsekaiColors.cyan,
              onTap: () => onChanged(!buildMode),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeSegment(
              keyValue: const Key('structure_explore_toggle'),
              label: 'Explorar',
              icon: Icons.explore_outlined,
              selected: !buildMode,
              selectedColor: IsekaiColors.gold,
              onTap: () => onChanged(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.keyValue,
    required this.label,
    required this.icon,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  final Key keyValue;
  final String label;
  final IconData icon;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Material(
        color: selected ? selectedColor : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: keyValue,
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? IsekaiColors.background
                    : IsekaiColors.goldSoft,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: isekaiSerif,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? IsekaiColors.background
                      : IsekaiColors.goldSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StructureCommandBar extends StatelessWidget {
  const _StructureCommandBar({
    required this.outside,
    required this.walkMode,
    required this.buildMode,
    required this.buildGrid,
    required this.directDragEnabled,
    required this.canDirectDrag,
    required this.cameraReady,
    required this.cameraMode,
    required this.onAdd,
    required this.onGridChanged,
    required this.onToggleDirectDrag,
    required this.onResetCamera,
    required this.onOrbit,
    required this.onWalk,
    required this.viewMenu,
  });

  final bool outside;
  final bool walkMode;
  final bool buildMode;
  final double buildGrid;
  final bool directDragEnabled;
  final bool canDirectDrag;
  final bool cameraReady;
  final _StructureCameraMode cameraMode;
  final VoidCallback onAdd;
  final ValueChanged<double> onGridChanged;
  final VoidCallback onToggleDirectDrag;
  final VoidCallback onResetCamera;
  final VoidCallback onOrbit;
  final VoidCallback onWalk;
  final PopupMenuButton<String> viewMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('structure_command_bar'),
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 4),
              children: [
                if (!walkMode) ...[
                  _CommandButton(
                    buttonKey: const Key('structure_add_button'),
                    icon: Icons.add,
                    label: 'Adicionar',
                    onPressed: onAdd,
                  ),
                  const SizedBox(width: 6),
                ],
                if (buildMode && !walkMode) ...[
                  _BuildGridMenu(value: buildGrid, onChanged: onGridChanged),
                  const SizedBox(width: 6),
                  _CommandButton(
                    buttonKey: const Key('build_direct_drag_toggle'),
                    icon: Icons.pan_tool_alt_outlined,
                    label: 'Arrastar',
                    active: directDragEnabled,
                    onPressed: canDirectDrag ? onToggleDirectDrag : null,
                  ),
                  const SizedBox(width: 6),
                ],
                if (outside) ...[
                  _StructureCameraToggle(
                    mode: cameraMode,
                    onOrbit: onOrbit,
                    onWalk: onWalk,
                  ),
                  const SizedBox(width: 6),
                ],
                if (outside && cameraReady && !walkMode) ...[
                  _CommandButton(
                    buttonKey: const Key('structure_reset_camera'),
                    icon: Icons.filter_center_focus,
                    label: 'Enquadrar',
                    onPressed: onResetCamera,
                  ),
                  const SizedBox(width: 6),
                ],
                SizedBox(height: 44, child: viewMenu),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuildGridMenu extends StatelessWidget {
  const _BuildGridMenu({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: PopupMenuButton<double>(
        key: const Key('build_grid_button'),
        tooltip: 'Grade',
        initialValue: value,
        onSelected: onChanged,
        itemBuilder: (menuContext) => [
          for (final preset in const [0.25, 0.5, 1.0])
            PopupMenuItem<double>(
              key: Key('build_grid_${_gridKey(preset)}'),
              value: preset,
              child: Text('Grade ${_formatMeasure(preset)} m'),
            ),
        ],
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: IsekaiColors.surfaceHigh,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: IsekaiColors.cyanDim),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.straighten, size: 16, color: IsekaiColors.cyan),
              const SizedBox(width: 5),
              Text(
                'Grade ${_formatMeasure(value)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: IsekaiColors.cyan,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StructureCameraToggle extends StatelessWidget {
  const _StructureCameraToggle({
    required this.mode,
    required this.onOrbit,
    required this.onWalk,
  });

  final _StructureCameraMode mode;
  final VoidCallback onOrbit;
  final VoidCallback onWalk;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('structure_camera_toggle'),
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: IsekaiColors.surfaceHigh,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: IsekaiColors.cyanDim),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CameraSegment(
            segmentKey: const Key('structure_camera_orbit'),
            label: 'Órbita',
            icon: Icons.threed_rotation,
            selected: mode == _StructureCameraMode.orbit,
            onTap: onOrbit,
          ),
          const SizedBox(width: 2),
          _CameraSegment(
            segmentKey: const Key('structure_camera_walk'),
            label: 'Andar',
            icon: Icons.directions_walk,
            selected: mode == _StructureCameraMode.walk,
            onTap: onWalk,
          ),
        ],
      ),
    );
  }
}

class _CameraSegment extends StatelessWidget {
  const _CameraSegment({
    required this.segmentKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final Key segmentKey;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 34,
      child: Material(
        color: selected ? IsekaiColors.cyan : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          key: segmentKey,
          borderRadius: BorderRadius.circular(7),
          onTap: onTap,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 13,
                  color: selected ? IsekaiColors.background : IsekaiColors.cyan,
                ),
                const SizedBox(width: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? IsekaiColors.background
                        : IsekaiColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CommandButton extends StatelessWidget {
  const _CommandButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: OutlinedButton.icon(
        key: buttonKey,
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(label),
        style: active
            ? OutlinedButton.styleFrom(
                backgroundColor: IsekaiColors.cyan,
                foregroundColor: IsekaiColors.background,
                side: const BorderSide(color: IsekaiColors.cyan),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              )
            : OutlinedButton.styleFrom(
                foregroundColor: IsekaiColors.goldSoft,
                side: BorderSide(
                  color: IsekaiColors.gold.withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}

class _StructureWalkBar extends StatelessWidget {
  const _StructureWalkBar({
    required this.pose,
    required this.onBack,
    required this.onForward,
    required this.onStrafeLeft,
    required this.onStrafeRight,
    required this.sensitivityHigh,
    required this.onToggleSensitivity,
  });

  final ObserverPose pose;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final VoidCallback onStrafeLeft;
  final VoidCallback onStrafeRight;
  final bool sensitivityHigh;
  final VoidCallback onToggleSensitivity;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('structure_walk_bar'),
      height: 140,
      child: Stack(
        children: [
          Positioned(
            left: 12,
            bottom: 8,
            child: _WalkDpad(
              onForward: onForward,
              onBack: onBack,
              onStrafeLeft: onStrafeLeft,
              onStrafeRight: onStrafeRight,
            ),
          ),
          Positioned(
            right: 12,
            bottom: 8,
            child: _WalkPadButton(
              buttonKey: const Key('structure_walk_sensitivity'),
              icon: Icons.speed,
              tooltip: sensitivityHigh
                  ? 'Sensibilidade alta'
                  : 'Sensibilidade normal',
              active: sensitivityHigh,
              onPressed: onToggleSensitivity,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Semantics(
                  key: const Key('structure_walk_pose'),
                  label: pose.debugLabel,
                  child: const SizedBox(width: 1, height: 1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WalkDpad extends StatelessWidget {
  const _WalkDpad({
    required this.onForward,
    required this.onBack,
    required this.onStrafeLeft,
    required this.onStrafeRight,
  });

  final VoidCallback onForward;
  final VoidCallback onBack;
  final VoidCallback onStrafeLeft;
  final VoidCallback onStrafeRight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('structure_walk_dpad'),
      width: 132,
      height: 132,
      child: Stack(
        children: [
          Positioned(
            left: 44,
            top: 0,
            child: _WalkPadButton(
              buttonKey: const Key('structure_walk_step_forward'),
              icon: Icons.keyboard_arrow_up,
              tooltip: 'Avançar',
              onPressed: onForward,
            ),
          ),
          Positioned(
            left: 44,
            top: 88,
            child: _WalkPadButton(
              buttonKey: const Key('structure_walk_step_back'),
              icon: Icons.keyboard_arrow_down,
              tooltip: 'Recuar',
              onPressed: onBack,
            ),
          ),
          Positioned(
            left: 0,
            top: 44,
            child: _WalkPadButton(
              buttonKey: const Key('structure_walk_strafe_left'),
              icon: Icons.keyboard_arrow_left,
              tooltip: 'Deslocar para a esquerda',
              onPressed: onStrafeLeft,
            ),
          ),
          Positioned(
            left: 88,
            top: 44,
            child: _WalkPadButton(
              buttonKey: const Key('structure_walk_strafe_right'),
              icon: Icons.keyboard_arrow_right,
              tooltip: 'Deslocar para a direita',
              onPressed: onStrafeRight,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalkPadButton extends StatefulWidget {
  const _WalkPadButton({
    required this.buttonKey,
    required this.tooltip,
    required this.onPressed,
    this.icon,
    this.label,
    this.active = false,
  }) : assert(icon != null || label != null);

  final Key buttonKey;
  final IconData? icon;
  final String? label;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  State<_WalkPadButton> createState() => _WalkPadButtonState();
}

class _WalkPadButtonState extends State<_WalkPadButton> {
  Timer? _timer;

  void _startRepeat() {
    _timer?.cancel();
    widget.onPressed();
    _timer = Timer.periodic(
      const Duration(milliseconds: 180),
      (_) => widget.onPressed(),
    );
  }

  void _stopRepeat() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopRepeat();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = widget.icon;
    final label = widget.label;
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        key: widget.buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onLongPressStart: (_) => _startRepeat(),
        onLongPressEnd: (_) => _stopRepeat(),
        onLongPressCancel: _stopRepeat,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.active
                ? IsekaiColors.cyan.withValues(alpha: 0.35)
                : IsekaiColors.surface.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: IsekaiColors.cyanDim.withValues(
                alpha: widget.active ? 0.8 : 0.35,
              ),
            ),
          ),
          child: icon != null
              ? Icon(
                  icon,
                  size: widget.active ? 19 : 22,
                  color: widget.active
                      ? IsekaiColors.goldSoft
                      : IsekaiColors.cyan.withValues(alpha: 0.85),
                )
              : Text(
                  label!,
                  style: TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: widget.active
                        ? IsekaiColors.goldSoft
                        : IsekaiColors.goldSoft.withValues(alpha: 0.85),
                  ),
                ),
        ),
      ),
    );
  }
}

class _StructureBuildHintChip extends StatelessWidget {
  const _StructureBuildHintChip({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('build_mode_hint'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: IsekaiColors.surfaceHigh.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: IsekaiColors.cyanDim),
      ),
      child: Text(
        selected
            ? 'Bloco selecionado • use o cruzeiro para mover'
            : 'Toque numa face para construir',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: IsekaiColors.goldSoft),
      ),
    );
  }
}

class _StructureMeasureRuler extends StatelessWidget {
  const _StructureMeasureRuler({
    required this.block,
    required this.grid,
    required this.origin,
    required this.blocked,
  });

  final StructureBlock block;
  final double grid;
  final StructureBlock? origin;
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    final dimensions =
        'L ${_formatMeasure(block.sizeW)} × '
        'P ${_formatMeasure(block.sizeD)} × '
        'A ${_formatMeasure(block.sizeH)} m';
    final origin = this.origin;
    final String detail;
    if (origin != null) {
      final dx = block.posX - origin.posX;
      final dz = block.posZ - origin.posZ;
      final distance = Offset(dx, dz).distance;
      final movement =
          'Desloc. ${_formatMeasure(distance)} m '
          '• ΔX ${_formatSignedMeasure(dx)} '
          '• ΔZ ${_formatSignedMeasure(dz)}';
      detail = blocked ? 'Espaço ocupado • $movement' : movement;
    } else {
      detail =
          'X ${_formatMeasure(block.posX)} '
          '• Y ${_formatMeasure(block.posY)} '
          '• Z ${_formatMeasure(block.posZ)} '
          '• grade ${_formatMeasure(grid)} m';
    }
    return Container(
      key: const Key('structure_measure_ruler'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: IsekaiColors.surfaceHigh.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: blocked ? IsekaiColors.danger : IsekaiColors.cyanDim,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            dimensions,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: IsekaiColors.goldSoft,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: blocked ? IsekaiColors.danger : IsekaiColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerHandle extends StatefulWidget {
  const _DrawerHandle({
    required this.collapsed,
    required this.onCollapse,
    required this.onExpand,
    required this.height,
  });

  final bool collapsed;
  final VoidCallback onCollapse;
  final VoidCallback onExpand;
  final double height;

  @override
  State<_DrawerHandle> createState() => _DrawerHandleState();
}

class _DrawerHandleState extends State<_DrawerHandle> {
  double _dragDelta = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('drawer_handle'),
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => _dragDelta = 0,
      onVerticalDragUpdate: (details) => _dragDelta += details.delta.dy,
      onVerticalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if ((_dragDelta > 24 || velocity > 250) && !widget.collapsed) {
          widget.onCollapse();
        } else if ((_dragDelta < -24 || velocity < -250) && widget.collapsed) {
          widget.onExpand();
        }
        _dragDelta = 0;
      },
      child: SizedBox(
        height: widget.height,
        child: Center(
          child: Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: IsekaiColors.cyanDim,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

class _StructureBuildDrawer extends StatelessWidget {
  const _StructureBuildDrawer({
    required this.collapsed,
    required this.onCollapse,
    required this.onExpand,
    required this.selectedBlock,
    required this.step,
    required this.onAdd,
    required this.onPrefab,
    required this.onDuplicate,
    required this.onEdit,
    required this.onRemove,
    required this.onRotate,
    required this.onMove,
  });

  final bool collapsed;
  final VoidCallback onCollapse;
  final VoidCallback onExpand;
  final StructureBlock? selectedBlock;
  final double step;
  final VoidCallback onAdd;
  final VoidCallback onPrefab;
  final VoidCallback onDuplicate;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onRotate;
  final _MoveStepCallback onMove;

  @override
  Widget build(BuildContext context) {
    final selected = selectedBlock;
    final addButton = _IconActionButton(
      keyValue: const Key('drawer_add_button'),
      icon: Icons.add,
      tooltip: 'Adicionar',
      filled: true,
      onPressed: onAdd,
    );
    final prefabButton = _IconActionButton(
      keyValue: const Key('drawer_prefab_button'),
      icon: Icons.widgets_outlined,
      tooltip: 'Prefab',
      onPressed: onPrefab,
    );
    return SizedBox(
      height: collapsed ? 80 : 176,
      child: Container(
        key: const Key('build_mode_drawer'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
        decoration: BoxDecoration(
          color: IsekaiColors.surface,
          border: Border(
            top: BorderSide(color: IsekaiColors.cyanDim, width: 2),
          ),
        ),
        child: collapsed
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DrawerHandle(
                    collapsed: collapsed,
                    onCollapse: onCollapse,
                    onExpand: onExpand,
                    height: 18,
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        addButton,
                        const SizedBox(width: 8),
                        prefabButton,
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DrawerHandle(
                    collapsed: collapsed,
                    onCollapse: onCollapse,
                    onExpand: onExpand,
                    height: 18,
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 44,
                    child: Row(
                      children: [
                        addButton,
                        const SizedBox(width: 8),
                        prefabButton,
                        if (selected != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: _SelectedBlockCard(
                              block: selected,
                              onEdit: onEdit,
                              onRemove: onRemove,
                              onRotate: onRotate,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  _MovePad(
                    enabled: selected != null,
                    step: step,
                    onDuplicate: onDuplicate,
                    onMove: onMove,
                  ),
                ],
              ),
      ),
    );
  }
}

class _SelectedBlockCard extends StatelessWidget {
  const _SelectedBlockCard({
    required this.block,
    required this.onEdit,
    required this.onRemove,
    required this.onRotate,
  });

  final StructureBlock block;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onRotate;

  @override
  Widget build(BuildContext context) {
    final title = block.label ?? _shapeName(block.shape);
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: IsekaiColors.surfaceHigh,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: IsekaiColors.cyanDim),
            ),
            child: Row(
              children: [
                Icon(
                  _shapeIcons[block.shape] ?? Icons.category,
                  size: 18,
                  color: IsekaiColors.cyan,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: isekaiSerif,
                      fontSize: 13,
                      color: IsekaiColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        _IconActionButton(
          keyValue: const Key('drawer_rotate_selected_button'),
          icon: Icons.rotate_right,
          tooltip: 'Girar',
          onPressed: onRotate,
        ),
        const SizedBox(width: 4),
        _IconActionButton(
          keyValue: const Key('drawer_edit_selected_button'),
          icon: Icons.tune,
          tooltip: 'Tamanho',
          onPressed: onEdit,
        ),
        const SizedBox(width: 4),
        _IconActionButton(
          keyValue: const Key('drawer_remove_selected_button'),
          icon: Icons.delete_outline,
          tooltip: 'Remover',
          danger: true,
          onPressed: onRemove,
        ),
      ],
    );
  }
}

class _IconActionButton extends StatelessWidget {
  const _IconActionButton({
    required this.keyValue,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
    this.danger = false,
  });

  final Key keyValue;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final foreground = !enabled
        ? IsekaiColors.textMuted
        : filled
        ? IsekaiColors.background
        : danger
        ? IsekaiColors.danger
        : IsekaiColors.cyan;
    final background = filled
        ? (enabled ? IsekaiColors.cyan : IsekaiColors.surfaceHigh)
        : IsekaiColors.surfaceHigh;
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Material(
            color: background,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              key: keyValue,
              borderRadius: BorderRadius.circular(10),
              onTap: onPressed,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: filled
                      ? null
                      : Border.all(color: IsekaiColors.cyanDim),
                ),
                child: Icon(icon, size: 20, color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MovePad extends StatelessWidget {
  const _MovePad({
    required this.enabled,
    required this.step,
    required this.onDuplicate,
    required this.onMove,
  });

  final bool enabled;
  final double step;
  final VoidCallback onDuplicate;
  final _MoveStepCallback onMove;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('move_pad'),
      height: 96,
      decoration: BoxDecoration(
        color: IsekaiColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: IsekaiColors.cyanDim),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Tooltip(
            message: 'Mover',
            child: Semantics(
              label: 'Mover',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.open_with,
                    size: 14,
                    color: IsekaiColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '[Mover ${_formatMeasure(step)} m]',
                    style: const TextStyle(
                      fontSize: 11,
                      color: IsekaiColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: _MoveButton(
              keyValue: const Key('move_step_north'),
              icon: Icons.keyboard_arrow_up,
              tooltip: 'Norte',
              onPressed: enabled ? () => onMove(dz: -step) : null,
            ),
          ),
          Positioned(
            bottom: 0,
            child: _MoveButton(
              keyValue: const Key('move_step_south'),
              icon: Icons.keyboard_arrow_down,
              tooltip: 'Sul',
              onPressed: enabled ? () => onMove(dz: step) : null,
            ),
          ),
          Positioned(
            left: 6,
            child: _MoveButton(
              keyValue: const Key('move_step_west'),
              icon: Icons.keyboard_arrow_left,
              tooltip: 'Oeste',
              onPressed: enabled ? () => onMove(dx: -step) : null,
            ),
          ),
          Positioned(
            right: 6,
            child: _MoveButton(
              keyValue: const Key('move_step_east'),
              icon: Icons.keyboard_arrow_right,
              tooltip: 'Leste',
              onPressed: enabled ? () => onMove(dx: step) : null,
            ),
          ),
          Positioned(
            bottom: 0,
            left: 6,
            child: _MoveButton(
              keyValue: const Key('move_step_down'),
              icon: Icons.vertical_align_bottom,
              tooltip: 'Descer',
              onPressed: enabled ? () => onMove(dy: -step) : null,
            ),
          ),
          Positioned(
            bottom: 0,
            right: 6,
            child: _MoveButton(
              keyValue: const Key('move_step_up'),
              icon: Icons.vertical_align_top,
              tooltip: 'Subir',
              onPressed: enabled ? () => onMove(dy: step) : null,
            ),
          ),
          Positioned(
            top: 0,
            right: 6,
            child: _MoveButton(
              keyValue: const Key('structure_duplicate_selected_button'),
              icon: Icons.copy,
              tooltip: 'Duplicar',
              onPressed: enabled ? onDuplicate : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoveButton extends StatelessWidget {
  const _MoveButton({
    required this.keyValue,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final Key keyValue;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        key: keyValue,
        tooltip: tooltip,
        icon: Icon(
          icon,
          size: 20,
          color: onPressed != null ? IsekaiColors.cyan : IsekaiColors.textMuted,
        ),
        onPressed: onPressed,
      ),
    );
  }
}

class _BlockCard extends StatelessWidget {
  const _BlockCard({
    required this.block,
    required this.floorNumber,
    required this.scene,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRename,
    required this.onRemove,
    this.onLayers,
  });

  final StructureBlock block;
  final int floorNumber;
  final Scene? scene;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback? onTap;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onRename;
  final VoidCallback onRemove;
  final VoidCallback? onLayers;

  @override
  Widget build(BuildContext context) {
    final decorative = block.sceneId == null;
    final orphan = !decorative && scene == null;
    final title =
        block.label ??
        (decorative
            ? _shapeName(block.shape)
            : scene?.name ?? '[Ambiente não encontrado]');
    final measures =
        '${_formatMeasure(block.sizeW)} × '
        '${_formatMeasure(block.sizeD)} × '
        '${_formatMeasure(block.sizeH)} m';
    final radius = BorderRadius.circular(10);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          key: Key('structure_block_tile_${block.id}'),
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: BoxDecoration(
            color: IsekaiColors.surface,
            borderRadius: radius,
            border: Border.all(
              color: orphan
                  ? Colors.redAccent.withValues(alpha: 0.7)
                  : IsekaiColors.gold.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              IsekaiIconFrame(
                icon: decorative
                    ? _shapeIcons[block.shape] ?? Icons.category
                    : orphan
                    ? Icons.warning_amber
                    : Icons.layers,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: isekaiSerif,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: orphan ? Colors.redAccent : IsekaiColors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (!decorative && !orphan && block.label != null)
                      Text(
                        scene!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: IsekaiColors.textMuted,
                        ),
                      ),
                    if (decorative)
                      Text(
                        'Forma • ${_shapeName(block.shape)} • $measures',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: IsekaiColors.textMuted,
                        ),
                      ),
                    if (!decorative && !orphan)
                      Text(
                        'Andar $floorNumber • $measures',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: IsekaiColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                key: Key('move_block_up_${block.id}'),
                tooltip: 'Mover para cima',
                icon: const Icon(Icons.keyboard_arrow_up),
                onPressed: canMoveUp ? onMoveUp : null,
              ),
              IconButton(
                key: Key('move_block_down_${block.id}'),
                tooltip: 'Mover para baixo',
                icon: const Icon(Icons.keyboard_arrow_down),
                onPressed: canMoveDown ? onMoveDown : null,
              ),
              PopupMenuButton<String>(
                key: Key('block_menu_${block.id}'),
                tooltip: decorative ? 'Opções da forma' : 'Opções do andar',
                onSelected: (value) {
                  if (value == 'rename') {
                    onRename();
                  } else if (value == 'remove') {
                    onRemove();
                  } else if (value == 'layers') {
                    onLayers?.call();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    key: decorative
                        ? const Key('structure_edit_block_button')
                        : null,
                    value: 'rename',
                    child: Text(decorative ? 'Editar forma' : 'Renomear andar'),
                  ),
                  if (onLayers != null)
                    PopupMenuItem<String>(
                      key: Key('structure_block_layers_${block.id}'),
                      value: 'layers',
                      child: const Text('Camadas'),
                    ),
                  PopupMenuItem<String>(
                    key: Key('remove_block_${block.id}'),
                    value: 'remove',
                    child: Text(decorative ? 'Remover forma' : 'Remover andar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShapeFormResult {
  const _ShapeFormResult({
    required this.label,
    required this.posX,
    required this.posY,
    required this.posZ,
    required this.sizeW,
    required this.sizeD,
    required this.sizeH,
    required this.rotY,
    required this.imagePath,
    required this.color,
    required this.clearImage,
    required this.clearColor,
    required this.doorFace,
    required this.linkKind,
    required this.linkedStructureId,
    required this.imageAdjustment,
  });

  final String? label;
  final double posX;
  final double posY;
  final double posZ;
  final double sizeW;
  final double sizeD;
  final double sizeH;
  final double rotY;
  final String? imagePath;
  final int? color;
  final bool clearImage;
  final bool clearColor;
  final String? doorFace;
  final String? linkKind;
  final int? linkedStructureId;
  final ImageUvAdjustment imageAdjustment;
}

class _ShapeFormSheet extends StatefulWidget {
  const _ShapeFormSheet({
    required this.shape,
    required this.pickImage,
    this.block,
    this.includePosition = false,
    this.decorative = true,
    this.structures = const [],
  });

  final String shape;
  final StructureBlock? block;
  final Future<String?> Function() pickImage;
  final bool includePosition;
  final bool decorative;
  final List<Structure> structures;

  @override
  State<_ShapeFormSheet> createState() => _ShapeFormSheetState();
}

class _ShapeFormSheetState extends State<_ShapeFormSheet> {
  late final TextEditingController _label;
  late final TextEditingController _x;
  late final TextEditingController _y;
  late final TextEditingController _z;
  late final TextEditingController _width;
  late final TextEditingController _depth;
  late final TextEditingController _height;
  late final TextEditingController _rotation;
  late final TextEditingController _uvOffsetX;
  late final TextEditingController _uvOffsetY;
  late final TextEditingController _uvScale;
  late final TextEditingController _uvRotation;
  late String _fitMode;
  String? _imagePath;
  int? _color;
  String? _doorFace;
  String? _linkKind;
  int? _linkedStructureId;
  bool _clearImage = false;
  bool _clearColor = false;

  @override
  void initState() {
    super.initState();
    final block = widget.block;
    _label = TextEditingController(text: block?.label ?? '');
    _x = TextEditingController(text: _formatMeasure(block?.posX ?? 0));
    _y = TextEditingController(text: _formatMeasure(block?.posY ?? 0));
    _z = TextEditingController(text: _formatMeasure(block?.posZ ?? 0));
    _width = TextEditingController(text: _formatMeasure(block?.sizeW ?? 3));
    _depth = TextEditingController(text: _formatMeasure(block?.sizeD ?? 3));
    _height = TextEditingController(text: _formatMeasure(block?.sizeH ?? 3));
    _rotation = TextEditingController(text: _formatMeasure(block?.rotY ?? 0));
    final adjustment = block?.imageAdjustment ?? const ImageUvAdjustment();
    _uvOffsetX = TextEditingController(
      text: _formatMeasure(adjustment.offsetX),
    );
    _uvOffsetY = TextEditingController(
      text: _formatMeasure(adjustment.offsetY),
    );
    _uvScale = TextEditingController(text: _formatMeasure(adjustment.scale));
    _uvRotation = TextEditingController(
      text: _formatMeasure(adjustment.rotationDeg),
    );
    _fitMode = normalizeImageFitMode(adjustment.fitMode);
    _imagePath = block?.imagePath;
    _color = block?.color;
    _doorFace = block?.doorFace;
    final targetIds = widget.structures
        .where((structure) => structure.id != null)
        .map((structure) => structure.id!)
        .toSet();
    _linkKind =
        widget.decorative && structureBlockLinkKinds.contains(block?.linkKind)
        ? block?.linkKind
        : null;
    _linkedStructureId = targetIds.contains(block?.linkedStructureId)
        ? block!.linkedStructureId
        : null;
    _clearImage = false;
    _clearColor = widget.decorative && block?.color == null;
  }

  @override
  void dispose() {
    _label.dispose();
    _x.dispose();
    _y.dispose();
    _z.dispose();
    _width.dispose();
    _depth.dispose();
    _height.dispose();
    _rotation.dispose();
    _uvOffsetX.dispose();
    _uvOffsetY.dispose();
    _uvScale.dispose();
    _uvRotation.dispose();
    super.dispose();
  }

  double _number(
    TextEditingController controller,
    double fallback, {
    double min = 0.2,
    double max = 50,
  }) {
    final value = double.tryParse(controller.text.replaceAll(',', '.'));
    return (value ?? fallback).clamp(min, max).toDouble();
  }

  void _step(
    TextEditingController controller,
    double delta, {
    double min = 0.2,
    double max = 50,
  }) {
    final value = _number(controller, min, min: min, max: max);
    final next = (value + delta).clamp(min, max).toDouble();
    setState(() => controller.text = _formatMeasure(next));
  }

  double _adjustNumber(
    TextEditingController controller,
    double fallback, {
    required double min,
    required double max,
  }) {
    final value = double.tryParse(controller.text.replaceAll(',', '.'));
    return (value ?? fallback).clamp(min, max).toDouble();
  }

  void _adjustStep(
    TextEditingController controller,
    double delta, {
    required double fallback,
    required double min,
    required double max,
  }) {
    final value = _adjustNumber(controller, fallback, min: min, max: max);
    final next = (value + delta).clamp(min, max).toDouble();
    setState(() => controller.text = _formatMeasure(next));
  }

  ImageUvAdjustment _imageAdjustmentValue() {
    return ImageUvAdjustment(
      offsetX: _adjustNumber(_uvOffsetX, 0, min: -2, max: 2),
      offsetY: _adjustNumber(_uvOffsetY, 0, min: -2, max: 2),
      scale: _adjustNumber(_uvScale, 1, min: 0.1, max: 4),
      rotationDeg: _adjustNumber(_uvRotation, 0, min: -180, max: 180),
      fitMode: _fitMode,
    );
  }

  Future<void> _pickImage() async {
    final path = await widget.pickImage();
    if (path == null || !mounted) return;
    setState(() {
      _imagePath = path;
      _clearImage = false;
    });
  }

  void _save() {
    final label = _label.text.trim();
    final targetIds = widget.structures
        .where((structure) => structure.id != null)
        .map((structure) => structure.id!)
        .toSet();
    final hasLink =
        _linkKind != null &&
        structureBlockLinkKinds.contains(_linkKind) &&
        targetIds.contains(_linkedStructureId);
    Navigator.of(context).pop(
      _ShapeFormResult(
        label: label.isEmpty ? null : label,
        posX: _number(_x, 0, min: -50),
        posY: _number(_y, 0, min: -50),
        posZ: _number(_z, 0, min: -50),
        sizeW: _number(_width, 3),
        sizeD: _number(_depth, 3),
        sizeH: _number(_height, 3),
        rotY: _number(_rotation, 0, min: -180, max: 180),
        imagePath: _clearImage ? null : _imagePath,
        color: _clearColor ? null : _color,
        clearImage: _clearImage,
        clearColor: _clearColor,
        doorFace: widget.decorative ? null : _doorFace,
        linkKind: hasLink ? _linkKind : null,
        linkedStructureId: hasLink ? _linkedStructureId : null,
        imageAdjustment: widget.decorative
            ? _imageAdjustmentValue()
            : (widget.block?.imageAdjustment ?? const ImageUvAdjustment()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        key: const Key('structure_block_edit_sheet'),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.block == null ? 'Adicionar' : 'Editar'} '
                '${widget.decorative ? _shapeName(widget.shape) : 'andar'}',
                style: const TextStyle(
                  fontFamily: isekaiSerif,
                  fontSize: 18,
                  color: IsekaiColors.goldSoft,
                ),
              ),
              const SizedBox(height: 12),
              _FormSection(
                title: 'Identidade',
                children: [
                  TextField(
                    key: const Key('shape_label_field'),
                    controller: _label,
                    decoration: const InputDecoration(
                      labelText: 'Rótulo opcional',
                    ),
                  ),
                ],
              ),
              if (!widget.decorative)
                _FormSection(
                  title: 'Porta',
                  children: [
                    Wrap(
                      key: const Key('block_door_face_selector'),
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          key: const Key('block_door_face_none'),
                          label: const Text('Nenhuma'),
                          selected: _doorFace == null,
                          onSelected: (_) => setState(() => _doorFace = null),
                        ),
                        for (final entry in const {
                          'north': 'Norte',
                          'east': 'Leste',
                          'south': 'Sul',
                          'west': 'Oeste',
                        }.entries)
                          ChoiceChip(
                            key: Key('block_door_face_${entry.key}'),
                            label: Text(entry.value),
                            selected: _doorFace == entry.key,
                            onSelected: (_) =>
                                setState(() => _doorFace = entry.key),
                          ),
                      ],
                    ),
                  ],
                ),
              if (widget.decorative)
                _FormSection(
                  title: 'Vínculo',
                  children: [
                    Wrap(
                      key: const Key('block_link_kind_selector'),
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          key: const Key('block_link_kind_none'),
                          label: const Text('Nenhum'),
                          selected: _linkKind == null,
                          onSelected: (_) => setState(() {
                            _linkKind = null;
                            _linkedStructureId = null;
                          }),
                        ),
                        for (final entry in const {
                          'structure': 'Estrutura',
                          'planet': 'Planeta',
                          'portal': 'Portal',
                        }.entries)
                          ChoiceChip(
                            key: Key('block_link_kind_${entry.key}'),
                            label: Text(entry.value),
                            selected: _linkKind == entry.key,
                            onSelected: widget.structures.isEmpty
                                ? null
                                : (_) => setState(() {
                                    _linkKind = entry.key;
                                    final ids = widget.structures
                                        .where((s) => s.id != null)
                                        .map((s) => s.id!)
                                        .toList();
                                    if (!ids.contains(_linkedStructureId)) {
                                      _linkedStructureId = ids.first;
                                    }
                                  }),
                          ),
                      ],
                    ),
                    if (_linkKind != null) ...[
                      const SizedBox(height: 8),
                      if (widget.structures.isEmpty)
                        const Text(
                          'Crie outra estrutura primeiro.',
                          style: TextStyle(
                            fontSize: 12,
                            color: IsekaiColors.textMuted,
                          ),
                        )
                      else
                        DropdownButtonFormField<int>(
                          key: const Key('block_link_target_selector'),
                          initialValue:
                              widget.structures.any(
                                (s) => s.id == _linkedStructureId,
                              )
                              ? _linkedStructureId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Alvo'),
                          items: [
                            for (final structure in widget.structures)
                              if (structure.id != null)
                                DropdownMenuItem<int>(
                                  value: structure.id,
                                  child: Text(
                                    structure.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                          ],
                          onChanged: (value) =>
                              setState(() => _linkedStructureId = value),
                        ),
                    ],
                  ],
                ),
              if (widget.includePosition)
                _FormSection(
                  title: 'Posição (m)',
                  children: [
                    _StepperField(
                      keyBase: 'structure_block_pos_x',
                      label: 'X',
                      controller: _x,
                      onMinus: () => _step(_x, -0.5, min: -50),
                      onPlus: () => _step(_x, 0.5, min: -50),
                    ),
                    _StepperField(
                      keyBase: 'structure_block_pos_y',
                      label: 'Y',
                      controller: _y,
                      onMinus: () => _step(_y, -0.5, min: -50),
                      onPlus: () => _step(_y, 0.5, min: -50),
                    ),
                    _StepperField(
                      keyBase: 'structure_block_pos_z',
                      label: 'Z',
                      controller: _z,
                      onMinus: () => _step(_z, -0.5, min: -50),
                      onPlus: () => _step(_z, 0.5, min: -50),
                    ),
                  ],
                ),
              _FormSection(
                title: 'Tamanho (m) e giro',
                children: [
                  _StepperField(
                    keyBase: 'shape_size_w',
                    label: 'Largura',
                    controller: _width,
                    onMinus: () => _step(_width, -0.5),
                    onPlus: () => _step(_width, 0.5),
                    onFineMinus: () => _step(_width, -0.1),
                    onFinePlus: () => _step(_width, 0.1),
                    minusTooltip: 'Diminuir 0,5 m',
                    plusTooltip: 'Aumentar 0,5 m',
                  ),
                  _StepperField(
                    keyBase: 'shape_size_d',
                    label: widget.shape == 'plane' ? 'Prof. (ign.)' : 'Prof.',
                    controller: _depth,
                    onMinus: () => _step(_depth, -0.5),
                    onPlus: () => _step(_depth, 0.5),
                    onFineMinus: () => _step(_depth, -0.1),
                    onFinePlus: () => _step(_depth, 0.1),
                    minusTooltip: 'Diminuir 0,5 m',
                    plusTooltip: 'Aumentar 0,5 m',
                  ),
                  _StepperField(
                    keyBase: 'shape_size_h',
                    label: 'Altura',
                    controller: _height,
                    onMinus: () => _step(_height, -0.5),
                    onPlus: () => _step(_height, 0.5),
                    onFineMinus: () => _step(_height, -0.1),
                    onFinePlus: () => _step(_height, 0.1),
                    minusTooltip: 'Diminuir 0,5 m',
                    plusTooltip: 'Aumentar 0,5 m',
                  ),
                  _StepperField(
                    keyBase: 'shape_rot_y',
                    label: 'Giro (°)',
                    controller: _rotation,
                    onMinus: () => _step(_rotation, -15, min: -180, max: 180),
                    onPlus: () => _step(_rotation, 15, min: -180, max: 180),
                    minusTooltip: 'Diminuir 15°',
                    plusTooltip: 'Aumentar 15°',
                  ),
                ],
              ),
              _FormSection(
                title: 'Aparência',
                children: widget.decorative
                    ? [
                        const Text(
                          'Cor da forma',
                          style: TextStyle(color: IsekaiColors.textMuted),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              key: const Key('shape_color_none'),
                              label: const Text('Molde'),
                              selected: _clearColor,
                              onSelected: (_) =>
                                  setState(() => _clearColor = true),
                            ),
                            for (final entry in _shapeColors.asMap().entries)
                              ChoiceChip(
                                key: Key('shape_color_${entry.key}'),
                                label: const SizedBox(width: 18, height: 18),
                                selected: !_clearColor && _color == entry.value,
                                avatar: CircleAvatar(
                                  backgroundColor: Color(entry.value),
                                ),
                                onSelected: (_) => setState(() {
                                  _color = entry.value;
                                  _clearColor = false;
                                }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _clearImage
                                    ? 'Sem imagem'
                                    : (_imagePath ?? 'Sem imagem'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: IsekaiColors.textMuted,
                                ),
                              ),
                            ),
                            IconButton(
                              key: const Key('shape_image_button'),
                              tooltip: 'Escolher imagem',
                              icon: const Icon(Icons.photo_library_outlined),
                              onPressed: _pickImage,
                            ),
                            IconButton(
                              key: const Key('shape_clear_image_button'),
                              tooltip: 'Remover imagem',
                              icon: const Icon(
                                Icons.image_not_supported_outlined,
                              ),
                              onPressed: _clearImage || _imagePath == null
                                  ? null
                                  : () => setState(() {
                                      _clearImage = true;
                                    }),
                            ),
                          ],
                        ),
                      ]
                    : const [
                        Text(
                          '[Aparência vem do cômodo]',
                          style: TextStyle(
                            fontSize: 12,
                            color: IsekaiColors.textMuted,
                          ),
                        ),
                      ],
              ),
              if (widget.decorative)
                _FormSection(
                  title: 'Ajuste da imagem',
                  children: [
                    Wrap(
                      key: const Key('shape_uv_fit_selector'),
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final entry in const {
                          'cover': 'Cobrir',
                          'contain': 'Conter',
                          'stretch': 'Esticar',
                          'tile': 'Repetir',
                        }.entries)
                          ChoiceChip(
                            key: Key('shape_uv_fit_${entry.key}'),
                            label: Text(entry.value),
                            selected: _fitMode == entry.key,
                            onSelected: (_) =>
                                setState(() => _fitMode = entry.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _StepperField(
                      keyBase: 'shape_uv_offset_x',
                      label: 'Desloc. X',
                      controller: _uvOffsetX,
                      onMinus: () => _adjustStep(
                        _uvOffsetX,
                        -0.05,
                        fallback: 0,
                        min: -2,
                        max: 2,
                      ),
                      onPlus: () => _adjustStep(
                        _uvOffsetX,
                        0.05,
                        fallback: 0,
                        min: -2,
                        max: 2,
                      ),
                      minusTooltip: 'Mover imagem para esquerda',
                      plusTooltip: 'Mover imagem para direita',
                    ),
                    _StepperField(
                      keyBase: 'shape_uv_offset_y',
                      label: 'Desloc. Y',
                      controller: _uvOffsetY,
                      onMinus: () => _adjustStep(
                        _uvOffsetY,
                        -0.05,
                        fallback: 0,
                        min: -2,
                        max: 2,
                      ),
                      onPlus: () => _adjustStep(
                        _uvOffsetY,
                        0.05,
                        fallback: 0,
                        min: -2,
                        max: 2,
                      ),
                      minusTooltip: 'Mover imagem para cima',
                      plusTooltip: 'Mover imagem para baixo',
                    ),
                    _StepperField(
                      keyBase: 'shape_uv_scale',
                      label: 'Escala',
                      controller: _uvScale,
                      onMinus: () => _adjustStep(
                        _uvScale,
                        -0.1,
                        fallback: 1,
                        min: 0.1,
                        max: 4,
                      ),
                      onPlus: () => _adjustStep(
                        _uvScale,
                        0.1,
                        fallback: 1,
                        min: 0.1,
                        max: 4,
                      ),
                      minusTooltip: 'Diminuir zoom',
                      plusTooltip: 'Aumentar zoom',
                    ),
                    _StepperField(
                      keyBase: 'shape_uv_rotation',
                      label: 'Giro img. (°)',
                      controller: _uvRotation,
                      onMinus: () => _adjustStep(
                        _uvRotation,
                        -15,
                        fallback: 0,
                        min: -180,
                        max: 180,
                      ),
                      onPlus: () => _adjustStep(
                        _uvRotation,
                        15,
                        fallback: 0,
                        min: -180,
                        max: 180,
                      ),
                      minusTooltip: 'Girar -15°',
                      plusTooltip: 'Girar +15°',
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: TextButton(
                        key: const Key('shape_cancel_button'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        key: const Key('shape_save_button'),
                        onPressed: _save,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Salvar'),
                        style: FilledButton.styleFrom(
                          backgroundColor: IsekaiColors.cyan,
                          foregroundColor: IsekaiColors.background,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      decoration: BoxDecoration(
        color: IsekaiColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: IsekaiColors.cyanDim),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: isekaiSerif,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: IsekaiColors.goldSoft,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _StepperField extends StatelessWidget {
  const _StepperField({
    required this.keyBase,
    required this.label,
    required this.controller,
    required this.onMinus,
    required this.onPlus,
    this.onFineMinus,
    this.onFinePlus,
    this.minusTooltip = 'Diminuir',
    this.plusTooltip = 'Aumentar',
  });

  final String keyBase;
  final String label;
  final TextEditingController controller;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onFineMinus;
  final VoidCallback? onFinePlus;
  final String minusTooltip;
  final String plusTooltip;

  @override
  Widget build(BuildContext context) {
    final hasFine = onFineMinus != null && onFinePlus != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 74,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                key: Key('${keyBase}_minus'),
                tooltip: minusTooltip,
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: onMinus,
              ),
              Expanded(
                child: TextField(
                  key: Key('${keyBase}_field'),
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(isDense: true),
                ),
              ),
              IconButton(
                key: Key('${keyBase}_plus'),
                tooltip: plusTooltip,
                icon: const Icon(Icons.add_circle_outline),
                onPressed: onPlus,
              ),
            ],
          ),
          if (hasFine)
            Padding(
              padding: const EdgeInsets.only(left: 74),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        key: Key('${keyBase}_minus_01'),
                        onPressed: onFineMinus,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 44),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 12),
                        ),
                        child: const Text('−0,1 m'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        key: Key('${keyBase}_plus_01'),
                        onPressed: onFinePlus,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 44),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 12),
                        ),
                        child: const Text('+0,1 m'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StructureData {
  final Structure? structure;
  final List<StructureBlock> blocks;
  final Map<int, Scene> scenes;
  final Map<int, List<ScenePart>> parts;
  final Map<int, Structure> structures;
  final List<SurfaceLayer> surfaceLayers;

  const _StructureData({
    required this.structure,
    required this.blocks,
    required this.scenes,
    required this.parts,
    required this.structures,
    this.surfaceLayers = const [],
  });
}

class _CustomPrefabDialog extends StatefulWidget {
  final String title;
  final String initialName;
  final String initialCategory;

  const _CustomPrefabDialog({
    required this.title,
    required this.initialName,
    required this.initialCategory,
  });

  @override
  State<_CustomPrefabDialog> createState() => _CustomPrefabDialogState();
}

class _CustomPrefabDialogState extends State<_CustomPrefabDialog> {
  late final TextEditingController _controller;
  late String _category;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    _category = normalizeCustomPrefabCategory(widget.initialCategory);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('prefab_name_dialog'),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('prefab_name_field'),
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            const SizedBox(height: 12),
            const Text('Escala'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in const [
                  ('small', 'Pequeno'),
                  ('medium', 'Médio'),
                  ('large', 'Grande'),
                ])
                  ChoiceChip(
                    key: Key('prefab_scale_${entry.$1}'),
                    label: Text(entry.$2),
                    selected: _category == entry.$1,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _category = entry.$1),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('prefab_name_cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('prefab_name_save'),
          onPressed: () {
            final name = _controller.text.trim();
            if (name.isEmpty) return;
            Navigator.of(context).pop((name: name, category: _category));
          },
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
