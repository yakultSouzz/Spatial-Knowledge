import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/door_portal.dart';
import 'package:ske/geometry/face_texture.dart';
import 'package:ske/geometry/locus_pins.dart';
import 'package:ske/geometry/room_objects.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/surface_layer.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/object_memory_card.dart';
import 'package:ske/screens/object_memory_edit_sheet.dart';
import 'package:ske/screens/room_cutout_drawer.dart';
import 'package:ske/screens/room_cutout_name.dart';
import 'package:ske/screens/room_object_edit_sheet.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/services/file_service.dart';
import 'package:ske/services/surface_layer_composer.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/widgets/surface_layers_sheet.dart';

/// Molde de ambiente em primeira pessoa com persistência.
/// D11=SIM, D12=A, D13=A, D14=A.
class RoomScreen extends StatefulWidget {
  const RoomScreen({
    super.key,
    this.sceneId,
    this.pickDressedImage,
    this.pickCutoutImage,
    this.pickMemoryImage,
    this.entryFace,
  });

  final int? sceneId;

  /// Face da porta externa (`north`/`east`/`south`/`west`) quando aberto pelo
  /// modo Andar; `null` preserva a abertura normal pelo hub.
  final String? entryFace;

  /// Optional test hook. Returns an already persisted image path.
  final Future<String?> Function()? pickDressedImage;

  /// Optional test hook. Returns an already persisted image path.
  final Future<String?> Function()? pickCutoutImage;

  /// Optional test hook. Returns an already persisted image path.
  final Future<String?> Function()? pickMemoryImage;

  static void resetSession() => _RoomScreenState.reset();

  /// Carrega dados e imagens da sala antes de abrir a rota.
  ///
  /// Respeita o teto de [timeout] e nunca lança: em falha ou estouro a sala
  /// abre e faz o carregamento normal.
  static Future<void> preload(
    int sceneId, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    final load = _readRoomData(sceneId);
    try {
      final data = await load.timeout(timeout);
      if (data == null) return;
      _preloadedRooms.remove(sceneId)?.disposeImages();
      _preloadedRooms[sceneId] = data;
    } catch (_) {
      load
          .then((data) {
            if (data == null) return;
            if (!identical(_preloadedRooms[sceneId], data)) {
              data.disposeImages();
            }
          })
          .catchError((_) {});
    }
  }

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

const double _eye = 1.5;
const double _near = 0.05;
const double _reach = 1.8;
const double _margin = 0.4;
const double _colHalf = 0.2;
const double _colGap = 0.2;
const String _idle = 'Arraste para andar. Chegue perto e toque em uma peça.';
const String _dressIdle = 'Toque em uma face para vesti-la.';
const String _planIdle =
    'Toque na grade para criar uma coluna • toque num recorte da gaveta para colocá-lo';
const String _exploreIdle =
    'Ande pela sala e toque num pino Loci para abrir a memória.';
const int _dressSubdivisions = 12;
const Map<String, double> _dressShade = {
  'piece_wall_front': 0.08,
  'piece_wall_right': 0.12,
  'piece_wall_back': 0.16,
  'piece_wall_left': 0.20,
  'piece_floor': 0.10,
  'piece_ceiling': 0.04,
};

class _V {
  const _V(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

class _Dims {
  const _Dims(this.width, this.length, this.height);
  final double width;
  final double length;
  final double height;
  String get label => '${_fmt(width)} × ${_fmt(length)} × ${_fmt(height)} m';
}

String _fmt(double v) => v == v.roundToDouble()
    ? '${v.round()}'
    : v.toStringAsFixed(1).replaceAll('.', ',');

const Map<String, _Dims> _presets = {
  'Quarto': _Dims(3, 3, 2.7),
  'Garagem': _Dims(3, 6, 2.5),
  'Salão': _Dims(10, 15, 4),
};

class _Piece {
  const _Piece(
    this.name,
    this.color,
    this.origin,
    this.du,
    this.dv,
    this.w,
    this.h,
  );
  final String name;
  final Color color;
  final _V origin;
  final _V du;
  final _V dv;
  final double w;
  final double h;
  _V at(double u, double v) => _V(
    origin.x + du.x * u + dv.x * v,
    origin.y + du.y * u + dv.y * v,
    origin.z + du.z * u + dv.z * v,
  );
}

List<_Piece> _buildPieces(_Dims d) {
  final x = d.width / 2;
  final z = d.length / 2;
  const up = _V(0, 1, 0);
  return [
    _Piece(
      'Parede da frente',
      IsekaiMoldColors.wallFront,
      _V(-x, 0, -z),
      const _V(1, 0, 0),
      up,
      d.width,
      d.height,
    ),
    _Piece(
      'Parede da direita',
      IsekaiMoldColors.wallRight,
      _V(x, 0, -z),
      const _V(0, 0, 1),
      up,
      d.length,
      d.height,
    ),
    _Piece(
      'Parede de trás',
      IsekaiMoldColors.wallBack,
      _V(x, 0, z),
      const _V(-1, 0, 0),
      up,
      d.width,
      d.height,
    ),
    _Piece(
      'Parede da esquerda',
      IsekaiMoldColors.wallLeft,
      _V(-x, 0, z),
      const _V(0, 0, -1),
      up,
      d.length,
      d.height,
    ),
    _Piece(
      'Chão',
      IsekaiMoldColors.floor,
      _V(-x, 0, z),
      const _V(1, 0, 0),
      const _V(0, 0, -1),
      d.width,
      d.length,
    ),
    _Piece(
      'Teto',
      IsekaiMoldColors.ceiling,
      _V(-x, d.height, -z),
      const _V(1, 0, 0),
      const _V(0, 0, 1),
      d.width,
      d.length,
    ),
  ];
}

String? _slugForPiece(String name) {
  switch (name) {
    case 'Parede da frente':
      return 'piece_wall_front';
    case 'Parede da direita':
      return 'piece_wall_right';
    case 'Parede de trás':
      return 'piece_wall_back';
    case 'Parede da esquerda':
      return 'piece_wall_left';
    case 'Chão':
      return 'piece_floor';
    case 'Teto':
      return 'piece_ceiling';
    default:
      return null;
  }
}

String? _pieceNameFromSlug(String slug) {
  switch (slug) {
    case 'piece_wall_front':
      return 'Parede da frente';
    case 'piece_wall_right':
      return 'Parede da direita';
    case 'piece_wall_back':
      return 'Parede de trás';
    case 'piece_wall_left':
      return 'Parede da esquerda';
    case 'piece_floor':
      return 'Chão';
    case 'piece_ceiling':
      return 'Teto';
    default:
      return null;
  }
}

String? _doorWallSlugForFace(String? face) => switch (face) {
  'north' => 'piece_wall_front',
  'south' => 'piece_wall_back',
  'east' => 'piece_wall_right',
  'west' => 'piece_wall_left',
  _ => null,
};

class _Column {
  const _Column({
    this.scenePartId,
    required this.localId,
    required this.x,
    required this.z,
    this.memoryId,
  });
  final int? scenePartId;
  final int localId;
  final double x;
  final double z;
  final int? memoryId;

  String get name => 'Coluna $localId';

  _Column copyWith({
    double? x,
    double? z,
    int? memoryId,
    bool clearMemory = false,
  }) => _Column(
    scenePartId: scenePartId,
    localId: localId,
    x: x ?? this.x,
    z: z ?? this.z,
    memoryId: clearMemory ? null : (memoryId ?? this.memoryId),
  );

  bool blocks(double px, double pz) =>
      (px - x).abs() < _colHalf + _colGap &&
      (pz - z).abs() < _colHalf + _colGap;
}

class _Camera {
  const _Camera(this.x, this.z, this.yaw);
  final double x;
  final double z;
  final double yaw;
}

_Camera _startFor(_Dims d) => _Camera(0, d.length / 2 - _margin, 0);

double _focal(Size s) =>
    math.max(0.88, (s.width / s.height) / math.tan(35 * math.pi / 180)) *
    s.height /
    2;

class _RoomLoadData {
  const _RoomLoadData({
    required this.sceneId,
    required this.dims,
    required this.sceneName,
    required this.columns,
    required this.pieceMemories,
    required this.pieceImagePaths,
    required this.pieceTargets,
    required this.pieceAdjustments,
    required this.pieceImages,
    required this.piecePartIds,
    required this.pieceLayers,
    required this.layerImages,
    required this.cutouts,
    required this.roomObjects,
    required this.roomObjectImages,
    required this.objectMemories,
    required this.memoryImages,
  });

  final int sceneId;
  final _Dims dims;
  final String sceneName;
  final List<_Column> columns;
  final Map<String, int> pieceMemories;
  final Map<String, String> pieceImagePaths;
  final Map<String, int> pieceTargets;
  final Map<String, ImageUvAdjustment> pieceAdjustments;
  final Map<String, ui.Image> pieceImages;
  final Map<String, int> piecePartIds;
  final Map<int, List<SurfaceLayer>> pieceLayers;
  final Map<String, ui.Image> layerImages;
  final List<Cutout> cutouts;
  final List<RoomObject> roomObjects;
  final Map<int, ui.Image> roomObjectImages;
  final Map<int, ObjectMemory> objectMemories;
  final Map<int, ui.Image> memoryImages;

  void disposeImages() {
    for (final image in pieceImages.values) {
      image.dispose();
    }
    for (final image in roomObjectImages.values) {
      image.dispose();
    }
    for (final image in memoryImages.values) {
      image.dispose();
    }
    for (final image in layerImages.values) {
      image.dispose();
    }
  }
}

final Map<int, _RoomLoadData> _preloadedRooms = {};

Future<ui.Image?> _decodeImage(String path) async {
  try {
    final file = File(path);
    if (!file.existsSync()) return null;
    final bytes = file.readAsBytesSync();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  } catch (_) {
    return null;
  }
}

Future<_RoomLoadData?> _readRoomData(int sid) async {
  final helper = DatabaseHelper.instance;
  final scene = await helper.getSceneById(sid);
  if (scene == null) return null;
  final parts = await helper.getScenePartsForScene(sid);
  final cutouts = await helper.getAllCutouts();
  final roomData = await helper.getRoomObjectsWithMemoriesForEnvironment(sid);
  final roomObjects = roomData.objects;
  final objectMemories = roomData.memories;

  final columns = <_Column>[];
  final pieceMemories = <String, int>{};
  final pieceImagePaths = <String, String>{};
  final pieceTargets = <String, int>{};
  final pieceAdjustments = <String, ImageUvAdjustment>{};
  final piecePartIds = <String, int>{};
  var nextLocalId = 1;
  for (final p in parts) {
    if (p.partType == 'column') {
      columns.add(
        _Column(
          scenePartId: p.id,
          localId: nextLocalId++,
          x: p.x,
          z: p.z,
          memoryId: p.memoryId,
        ),
      );
    } else if (p.partType.startsWith('piece_')) {
      final name = _pieceNameFromSlug(p.partType);
      if (name == null) continue;
      if (p.memoryId != null) {
        pieceMemories[name] = p.memoryId!;
      }
      pieceAdjustments[p.partType] = p.imageAdjustment;
      if (p.id != null) piecePartIds[p.partType] = p.id!;
      final path = p.imagePath?.trim();
      if (path != null && path.isNotEmpty) {
        pieceImagePaths[p.partType] = path;
      }
      if (p.targetSceneId != null) {
        pieceTargets[p.partType] = p.targetSceneId!;
      }
    }
  }

  final pieceImages = <String, ui.Image>{};
  final roomObjectImages = <int, ui.Image>{};
  final memoryImages = <int, ui.Image>{};
  final pieceLayers = <int, List<SurfaceLayer>>{};
  final layerImages = <String, ui.Image>{};
  try {
    for (final entry in pieceImagePaths.entries) {
      final image = await _decodeImage(entry.value);
      if (image != null) {
        pieceImages[entry.key] = image;
      }
    }
    for (final object in roomObjects) {
      final id = object.id;
      if (id == null) continue;
      final image = await _decodeImage(object.imagePath);
      if (image != null) {
        roomObjectImages[id] = image;
      }
    }
    for (final memory in objectMemories) {
      final id = memory.id;
      final path = memory.imagePath;
      if (id == null || path == null || path.trim().isEmpty) continue;
      final image = await _decodeImage(path);
      if (image != null) {
        memoryImages[id] = image;
      }
    }
    if (piecePartIds.isNotEmpty) {
      final allLayers = await helper.getAllSurfaceLayers();
      final partIds = piecePartIds.values.toSet();
      for (final layer in allLayers) {
        if (layer.targetType != 'scene_part' ||
            !partIds.contains(layer.targetId)) {
          continue;
        }
        pieceLayers
            .putIfAbsent(layer.targetId, () => <SurfaceLayer>[])
            .add(layer);
        final path = layer.imagePath?.trim();
        if (path == null || path.isEmpty || layerImages.containsKey(path)) {
          continue;
        }
        final image = await _decodeImage(path);
        if (image != null) layerImages[path] = image;
      }
    }
  } catch (_) {
    for (final image in pieceImages.values) {
      image.dispose();
    }
    for (final image in roomObjectImages.values) {
      image.dispose();
    }
    for (final image in memoryImages.values) {
      image.dispose();
    }
    for (final image in layerImages.values) {
      image.dispose();
    }
    rethrow;
  }

  final dims = _Dims(scene.width ?? 3, scene.depth ?? 3, scene.height ?? 2.7);
  final sceneName = scene.name.trim();
  return _RoomLoadData(
    sceneId: sid,
    dims: dims,
    sceneName: sceneName.isEmpty ? 'Molde' : sceneName,
    columns: columns,
    pieceMemories: pieceMemories,
    pieceImagePaths: pieceImagePaths,
    pieceTargets: pieceTargets,
    pieceAdjustments: pieceAdjustments,
    pieceImages: pieceImages,
    piecePartIds: piecePartIds,
    pieceLayers: pieceLayers,
    layerImages: layerImages,
    cutouts: cutouts,
    roomObjects: roomObjects,
    roomObjectImages: roomObjectImages,
    objectMemories: {
      for (final memory in objectMemories) memory.roomObjectId: memory,
    },
    memoryImages: memoryImages,
  );
}

class _RoomScreenState extends State<RoomScreen> {
  static void reset() {}

  int? _sceneId;
  String _sceneName = 'Molde';
  bool _loading = true;
  _Dims _dims = const _Dims(3, 3, 2.7);
  List<_Piece> _pieces = _buildPieces(const _Dims(3, 3, 2.7));
  _Camera _cam = _startFor(const _Dims(3, 3, 2.7));
  List<_Column> _columns = const [];
  Map<String, int> _pieceMemories = {};
  Map<String, String> _pieceImagePaths = {};
  Map<String, int> _pieceTargets = {};
  Map<String, ImageUvAdjustment> _pieceAdjustments = {};
  Map<String, ui.Image> _pieceImages = {};
  Map<String, int> _piecePartIds = {};
  Map<int, List<SurfaceLayer>> _pieceLayers = {};
  Map<String, ui.Image> _layerImages = {};
  String _hint = _idle;
  bool _plan = false;
  bool _dress = false;
  bool _explore = false;
  int? _selectedLocalId;
  int? _draggingLocalId;
  List<Cutout> _cutouts = const [];
  List<RoomObject> _roomObjects = const [];
  Map<int, ui.Image> _roomObjectImages = {};
  Map<int, ObjectMemory> _objectMemories = {};
  Map<int, ui.Image> _memoryImages = {};
  int? _selectedObjectId;
  int? _draggingObjectId;
  bool _snapEnabled = true;
  bool _drawerCollapsed = true;
  String _cutoutTab = 'prop';
  RoomObject? _lastRemovedObject;
  ObjectMemory? _lastRemovedMemory;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final image in _pieceImages.values) {
      image.dispose();
    }
    for (final image in _roomObjectImages.values) {
      image.dispose();
    }
    for (final image in _memoryImages.values) {
      image.dispose();
    }
    for (final image in _layerImages.values) {
      image.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final requested = widget.sceneId;
    if (requested != null) {
      final preloaded = _preloadedRooms.remove(requested);
      if (preloaded != null) {
        final old = _applyLoaded(preloaded);
        for (final image in old) {
          image.dispose();
        }
        return;
      }
    }
    final helper = DatabaseHelper.instance;
    int sid;
    if (widget.sceneId != null) {
      sid = widget.sceneId!;
    } else {
      sid = await helper.getOrCreateSingletonEnvironment();
    }
    final data = await _readRoomData(sid);
    if (!mounted) {
      data?.disposeImages();
      return;
    }
    if (data == null) {
      setState(() => _loading = false);
      return;
    }
    final old = _applyLoaded(data);
    setState(() {});
    for (final image in old) {
      image.dispose();
    }
  }

  List<ui.Image> _applyLoaded(_RoomLoadData data) {
    final old = <ui.Image>[
      ..._pieceImages.values,
      ..._roomObjectImages.values,
      ..._memoryImages.values,
      ..._layerImages.values,
    ];
    _sceneId = data.sceneId;
    _sceneName = data.sceneName;
    _dims = data.dims;
    _pieces = _buildPieces(data.dims);
    _columns = data.columns;
    _pieceMemories = data.pieceMemories;
    _pieceImagePaths = data.pieceImagePaths;
    _pieceTargets = data.pieceTargets;
    _pieceAdjustments = data.pieceAdjustments;
    _pieceImages = data.pieceImages;
    _piecePartIds = data.piecePartIds;
    _pieceLayers = data.pieceLayers;
    _layerImages = data.layerImages;
    _cutouts = data.cutouts;
    _roomObjects = data.roomObjects;
    _roomObjectImages = data.roomObjectImages;
    _objectMemories = data.objectMemories;
    _memoryImages = data.memoryImages;
    _cam =
        _entryStart(data.dims, widget.entryFace, data.columns) ??
        _freeStart(data.dims);
    _loading = false;
    return old;
  }

  Future<String?> _pickImagePath() async {
    final override = widget.pickDressedImage;
    if (override != null) return override();
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    return FileService().saveImagePermanently(picked.path);
  }

  double _aspectFor(RoomObject object) {
    for (final cutout in _cutouts) {
      if (cutout.id == object.cutoutId) return cutout.aspect;
    }
    final image = _roomObjectImages[object.id];
    if (image != null && image.height > 0) {
      return image.width / image.height;
    }
    return 1.0;
  }

  double _objectWidth(RoomObject object) => object.heightM * _aspectFor(object);

  Future<String?> _pickCutoutPath() async {
    final override = widget.pickCutoutImage;
    if (override != null) return override();
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    return FileService().saveImagePermanently(picked.path);
  }

  Future<String?> _pickMemoryPath() async {
    final override = widget.pickMemoryImage;
    if (override != null) return override();
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    return FileService().saveImagePermanently(picked.path);
  }

  Future<void> _importCutout() async {
    final path = await _pickCutoutPath();
    if (!mounted || path == null) return;
    final image = await _decodeImage(path);
    final aspect = image == null || image.height == 0
        ? 1.0
        : image.width / image.height;
    image?.dispose();
    if (!mounted) return;
    final suggestedName = suggestCutoutName(
      path,
      nextNumber: _cutouts.length + 1,
    );
    final meta = await showDialog<_CutoutMeta>(
      context: context,
      builder: (_) => _CutoutImportDialog(initialName: suggestedName),
    );
    if (!mounted || meta == null) return;
    final cutout = Cutout(
      name: meta.name,
      imagePath: path,
      category: meta.category,
      aspect: aspect,
      createdAt: DateTime.now(),
    );
    final id = await DatabaseHelper.instance.insertCutout(cutout);
    if (!mounted) return;
    setState(() {
      _cutouts = [..._cutouts, cutout.copyWith(id: id)];
      _cutoutTab = meta.category;
      _hint = 'Recorte "${meta.name}" importado.';
    });
  }

  Future<void> _deleteCutout(Cutout cutout) async {
    final id = cutout.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir recorte'),
        content: Text(
          'Remover "${cutout.name}" da biblioteca? Objetos já colocados '
          'continuam na sala.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await DatabaseHelper.instance.deleteCutout(id);
    if (!mounted) return;
    setState(() {
      _cutouts = _cutouts.where((c) => c.id != id).toList();
      _hint = 'Recorte removido da biblioteca.';
    });
  }

  Future<void> _placeCutout(Cutout cutout) async {
    final sid = _sceneId;
    final id = cutout.id;
    if (sid == null || id == null) return;
    final width = cutout.aspect;
    final spot = snapRoomPosition(
      x: 0,
      z: 0,
      width: width,
      rotationYDeg: 0,
      roomWidth: _dims.width,
      roomDepth: _dims.length,
      snap: _snapEnabled,
    );
    final object = RoomObject(
      environmentId: sid,
      cutoutId: id,
      imagePath: cutout.imagePath,
      x: spot.x,
      z: spot.z,
      heightM: 1.0,
      layer: 2,
      label: cutout.name,
      createdAt: DateTime.now(),
    );
    final objectId = await DatabaseHelper.instance.insertRoomObject(object);
    final image = await _decodeImage(cutout.imagePath);
    if (!mounted) {
      image?.dispose();
      return;
    }
    final placed = object.copyWith(id: objectId);
    setState(() {
      _roomObjects = [..._roomObjects, placed];
      if (image != null) _roomObjectImages[objectId] = image;
      _selectedObjectId = objectId;
      _selectedLocalId = null;
      _plan = true;
      _dress = false;
      _hint = '${cutout.name} adicionado. Arraste na planta para mover.';
    });
  }

  void _toggleSnap() {
    setState(() {
      _snapEnabled = !_snapEnabled;
      _hint = _snapEnabled
          ? 'Snap ligado: grade de 0,25 m.'
          : 'Snap desligado: posição livre.';
    });
  }

  RoomObject? _selectedObject() {
    final id = _selectedObjectId;
    if (id == null) return null;
    for (final object in _roomObjects) {
      if (object.id == id) return object;
    }
    return null;
  }

  Future<RoomObject> _saveObjectEdit(RoomObject object) async {
    final clamped = clampRoomPosition(
      x: object.x,
      z: object.z,
      width: _objectWidth(object),
      rotationYDeg: object.rotationYDeg,
      roomWidth: _dims.width,
      roomDepth: _dims.length,
    );
    final updated = object.copyWith(x: clamped.x, z: clamped.z);
    await DatabaseHelper.instance.updateRoomObject(updated);
    if (mounted) {
      setState(() {
        _roomObjects = [
          for (final item in _roomObjects)
            item.id == updated.id ? updated : item,
        ];
        _hint = 'Recorte atualizado.';
      });
    }
    return updated;
  }

  Future<void> _editSelectedObject() async {
    final object = _selectedObject();
    if (object == null) return;
    final result = await showRoomObjectEditSheet(context, object: object);
    if (!mounted || result == null) return;
    if (result.action == 'delete') {
      await _removeObject(result.object);
      return;
    }
    if (result.action == 'duplicate') {
      await _duplicateObject(result.object);
      return;
    }
    if (result.action == 'memory') {
      final updated = await _saveObjectEdit(result.object);
      if (!mounted) return;
      await _openMemoryEditor(updated);
      return;
    }
    await _saveObjectEdit(result.object);
  }

  Future<void> _openMemoryEditor(RoomObject object) async {
    final objectId = object.id;
    final sid = _sceneId;
    if (objectId == null || sid == null) return;
    final memory = _objectMemories[objectId];
    final locusNumber =
        memory?.locusNumber ??
        await DatabaseHelper.instance.nextLocusNumber(sid);
    if (!mounted) return;
    final result = await showObjectMemoryEditor(
      context,
      object: object,
      memory: memory,
      locusNumber: locusNumber,
      pickImage: _pickMemoryPath,
    );
    if (!mounted || result == null) return;
    if (result.action == 'delete') {
      await _deleteMemory(memory);
      return;
    }
    final now = DateTime.now();
    final imagePath = result.removeImage ? null : result.imagePath;
    final draft = memory == null
        ? ObjectMemory(
            roomObjectId: objectId,
            title: result.title,
            body: result.body,
            tags: result.tags,
            imagePath: imagePath,
            locusNumber: locusNumber,
            createdAt: now,
            updatedAt: now,
          )
        : memory.copyWith(
            title: result.title,
            body: result.body,
            tags: result.tags,
            imagePath: imagePath,
            clearImage: result.removeImage,
            updatedAt: now,
          );
    final saved = memory == null
        ? draft.copyWith(
            id: await DatabaseHelper.instance.insertObjectMemory(draft),
          )
        : await _persistMemoryUpdate(draft);
    if (!mounted) return;
    final savedId = saved.id;
    final oldImage = memory?.id == null ? null : _memoryImages[memory!.id];
    final sameImage =
        memory != null && (memory.imagePath ?? '') == (imagePath ?? '');
    ui.Image? memoryImage;
    if (imagePath != null && imagePath.trim().isNotEmpty) {
      memoryImage = sameImage ? oldImage : await _decodeImage(imagePath);
    }
    if (!mounted) {
      if (memoryImage != null && !identical(memoryImage, oldImage)) {
        memoryImage.dispose();
      }
      return;
    }
    if (oldImage != null && !identical(oldImage, memoryImage)) {
      oldImage.dispose();
    }
    setState(() {
      _objectMemories = {..._objectMemories, objectId: saved};
      if (savedId != null) {
        if (memoryImage != null) {
          _memoryImages = {..._memoryImages, savedId: memoryImage};
        } else {
          final next = {..._memoryImages}..remove(savedId);
          _memoryImages = next;
        }
      }
      _hint = 'Memória Loci #${saved.locusNumber} salva.';
    });
  }

  Future<ObjectMemory> _persistMemoryUpdate(ObjectMemory memory) async {
    await DatabaseHelper.instance.updateObjectMemory(memory);
    return memory;
  }

  Future<void> _deleteMemory(ObjectMemory? memory) async {
    final id = memory?.id;
    if (id == null) return;
    await DatabaseHelper.instance.deleteObjectMemory(id);
    if (!mounted) return;
    final image = _memoryImages[id];
    setState(() {
      final next = {..._objectMemories}
        ..removeWhere((_, value) => value.id == id);
      _objectMemories = next;
      final nextImages = {..._memoryImages}..remove(id);
      _memoryImages = nextImages;
      _hint = 'Memória removida.';
    });
    image?.dispose();
  }

  Future<void> _duplicateObject(RoomObject source) async {
    final sid = _sceneId;
    if (sid == null) return;
    final spot = snapRoomPosition(
      x: source.x + 0.25,
      z: source.z,
      width: _objectWidth(source),
      rotationYDeg: source.rotationYDeg,
      roomWidth: _dims.width,
      roomDepth: _dims.length,
      snap: _snapEnabled,
    );
    final copy = RoomObject(
      environmentId: source.environmentId,
      cutoutId: source.cutoutId,
      imagePath: source.imagePath,
      x: spot.x,
      z: spot.z,
      y: source.y,
      heightM: source.heightM,
      rotationYDeg: source.rotationYDeg,
      layer: source.layer,
      label: source.label,
      billboard: source.billboard,
      createdAt: DateTime.now(),
    );
    final newId = await DatabaseHelper.instance.insertRoomObject(copy);
    final image = await _decodeImage(copy.imagePath);
    if (!mounted) {
      image?.dispose();
      return;
    }
    final placed = copy.copyWith(id: newId);
    setState(() {
      _roomObjects = [..._roomObjects, placed];
      if (image != null) _roomObjectImages[newId] = image;
      _selectedObjectId = newId;
      _hint = 'Recorte duplicado.';
    });
  }

  Future<void> _removeObject(RoomObject object) async {
    final id = object.id;
    if (id == null) return;
    final memory = _objectMemories[id];
    await DatabaseHelper.instance.deleteRoomObject(id);
    if (!mounted) return;
    final oldMemoryImage = _memoryImages[memory?.id];
    setState(() {
      _roomObjects = _roomObjects.where((item) => item.id != id).toList();
      final nextMemories = {..._objectMemories}..remove(id);
      _objectMemories = nextMemories;
      if (memory?.id != null) {
        final nextImages = {..._memoryImages}..remove(memory!.id);
        _memoryImages = nextImages;
      }
      _selectedObjectId = null;
      _lastRemovedObject = object;
      _lastRemovedMemory = memory;
      _hint = 'Recorte removido. Toque em Desfazer para voltar.';
    });
    oldMemoryImage?.dispose();
  }

  Future<void> _undoRemoveObject() async {
    final object = _lastRemovedObject;
    if (object == null) return;
    final memory = _lastRemovedMemory;
    await DatabaseHelper.instance.insertRoomObject(object);
    if (memory != null) {
      await DatabaseHelper.instance.insertObjectMemory(memory);
    }
    final image =
        _roomObjectImages[object.id] ?? await _decodeImage(object.imagePath);
    final memoryPath = memory?.imagePath;
    final memoryImage = memoryPath != null && memoryPath.trim().isNotEmpty
        ? await _decodeImage(memoryPath)
        : null;
    if (!mounted) {
      image?.dispose();
      memoryImage?.dispose();
      return;
    }
    setState(() {
      final restored = [..._roomObjects, object]
        ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
      _roomObjects = restored;
      if (image != null && object.id != null) {
        _roomObjectImages[object.id!] = image;
      }
      if (memory != null && object.id != null) {
        _objectMemories = {..._objectMemories, object.id!: memory};
        if (memoryImage != null && memory.id != null) {
          _memoryImages = {..._memoryImages, memory.id!: memoryImage};
        }
      }
      _selectedObjectId = object.id;
      _lastRemovedObject = null;
      _lastRemovedMemory = null;
      _hint = 'Recorte restaurado.';
    });
  }

  RoomObject? _roomObjectAtPlan(Offset p, Size size) {
    final world = _toWorld(p, size);
    final scale = _planScale(size);
    if (scale <= 0) return null;
    final reach = math.max(22 / scale, 0.12);
    RoomObject? best;
    var bestDistance = double.infinity;
    for (final object in _roomObjects) {
      final quad = roomObjectQuad(object, aspect: _aspectFor(object));
      final a = Offset(quad[0].x, quad[0].z);
      final b = Offset(quad[1].x, quad[1].z);
      final distance = _distanceToSegment(world, a, b);
      if (distance <= reach && distance < bestDistance) {
        best = object;
        bestDistance = distance;
      }
    }
    return best;
  }

  double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lengthSquared <= 1e-12) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / lengthSquared).clamp(
      0.0,
      1.0,
    );
    final closest = a + ab * t;
    return (p - closest).distance;
  }

  void _moveObjectTo(double x, double z, RoomObject object) {
    final spot = snapRoomPosition(
      x: x,
      z: z,
      width: _objectWidth(object),
      rotationYDeg: object.rotationYDeg,
      roomWidth: _dims.width,
      roomDepth: _dims.length,
      snap: _snapEnabled,
    );
    setState(() {
      _roomObjects = [
        for (final item in _roomObjects)
          item.id == object.id ? item.copyWith(x: spot.x, z: spot.z) : item,
      ];
    });
  }

  Future<void> _planObjectDragEnd() async {
    final id = _draggingObjectId;
    _draggingObjectId = null;
    if (id == null) return;
    final object = _roomObjects.firstWhere(
      (item) => item.id == id,
      orElse: () => _roomObjects.isEmpty
          ? RoomObject(
              environmentId: _sceneId ?? 0,
              cutoutId: 0,
              imagePath: '',
              createdAt: DateTime.now(),
            )
          : _roomObjects.first,
    );
    if (object.id == null) return;
    await DatabaseHelper.instance.updateRoomObject(object);
  }

  bool _blocked(double x, double z) => _columns.any((c) => c.blocks(x, z));

  void _move(double forward, double side, [double turn = 0]) {
    setState(() {
      _hint = _dress ? _dressIdle : _idle;
      final yaw = _cam.yaw + turn;
      final s = math.sin(yaw);
      final c = math.cos(yaw);
      final limX = _dims.width / 2 - _margin;
      final limZ = _dims.length / 2 - _margin;
      var nx = (_cam.x + s * forward + c * side).clamp(-limX, limX);
      var nz = (_cam.z - c * forward + s * side).clamp(-limZ, limZ);
      if (_blocked(nx, nz)) {
        if (!_blocked(nx, _cam.z)) {
          nz = _cam.z;
        } else if (!_blocked(_cam.x, nz)) {
          nx = _cam.x;
        } else {
          nx = _cam.x;
          nz = _cam.z;
        }
      }
      _cam = _Camera(nx, nz, yaw);
    });
  }

  Future<void> _editDims() async {
    final result = await showDialog<_Dims>(
      context: context,
      builder: (_) => _DimsDialog(initial: _dims),
    );
    if (!mounted || result == null) return;
    final sid = _sceneId;
    if (sid == null) return;

    final limX = result.width / 2 - _colHalf;
    final limZ = result.length / 2 - _colHalf;
    final adjusted = <_Column>[];
    for (final c in _columns) {
      final nx = c.x.clamp(-limX, limX);
      final nz = c.z.clamp(-limZ, limZ);
      final nc = c.copyWith(x: nx, z: nz);
      adjusted.add(nc);
      if (c.scenePartId != null) {
        await DatabaseHelper.instance.updateScenePart(
          ScenePart(
            id: c.scenePartId!,
            sceneId: sid,
            partType: 'column',
            x: nx,
            z: nz,
            width: _colHalf * 2,
            height: result.height,
            depth: _colHalf * 2,
            memoryId: c.memoryId,
          ),
        );
      }
    }
    await DatabaseHelper.instance.updateSceneDimensions(
      sid,
      width: result.width,
      depth: result.length,
      height: result.height,
    );
    if (!mounted) return;
    setState(() {
      _dims = result;
      _pieces = _buildPieces(result);
      _columns = adjusted;
      _cam = _freeStart(result);
      _hint = _idle;
    });
  }

  _Camera? _entryStart(_Dims d, String? face, List<_Column> columns) {
    if (face == null) return null;
    final limX = d.width / 2 - _margin;
    final limZ = d.length / 2 - _margin;
    final start = switch (face) {
      'north' => _Camera(0, -limZ, math.pi),
      'south' => _Camera(0, limZ, 0),
      'east' => _Camera(limX, 0, -math.pi / 2),
      'west' => _Camera(-limX, 0, math.pi / 2),
      _ => null,
    };
    if (start == null) return null;
    if (columns.any((c) => c.blocks(start.x, start.z))) return null;
    return start;
  }

  _Camera _freeStart(_Dims d) {
    final start = _startFor(d);
    final limX = d.width / 2 - _margin;
    final limZ = d.length / 2 - _margin;
    for (var z = start.z; z >= -limZ; z -= 0.2) {
      for (var x = 0.0; x <= limX; x += 0.2) {
        if (!_blocked(x, z)) return _Camera(x, z, 0);
        if (!_blocked(-x, z)) return _Camera(-x, z, 0);
      }
    }
    return start;
  }

  double _planScale(Size size) => math.min(
    (size.width - 32) / _dims.width,
    (size.height - 32) / _dims.length,
  );

  Offset _toWorld(Offset p, Size size) =>
      (p - size.center(Offset.zero)) / _planScale(size);

  _Column? _columnAt(Offset p, Size size) {
    final w = _toWorld(p, size);
    final reach = math.max(_colHalf, 22 / _planScale(size));
    for (final c in _columns) {
      if ((w.dx - c.x).abs() <= reach && (w.dy - c.z).abs() <= reach) {
        return c;
      }
    }
    return null;
  }

  Offset? _spot(Offset world, [int? ignoreLocalId]) {
    final limX = _dims.width / 2 - _colHalf;
    final limZ = _dims.length / 2 - _colHalf;
    final x = ((world.dx * 4).round() / 4).clamp(-limX, limX);
    final z = ((world.dy * 4).round() / 4).clamp(-limZ, limZ);
    final onViewer = _Column(localId: 0, x: x, z: z).blocks(_cam.x, _cam.z);
    final onColumn = _columns.any(
      (c) =>
          c.localId != ignoreLocalId &&
          (c.x - x).abs() < _colHalf * 2 &&
          (c.z - z).abs() < _colHalf * 2,
    );
    return onViewer || onColumn ? null : Offset(x, z);
  }

  Future<void> _planTap(Offset p, Size size) async {
    final sid = _sceneId;
    if (sid == null) return;
    final object = _roomObjectAtPlan(p, size);
    if (object != null) {
      setState(() {
        _selectedObjectId = object.id;
        _selectedLocalId = null;
        _hint = '${object.label ?? 'Recorte'} selecionado. Arraste para mover.';
      });
      return;
    }
    final hit = _columnAt(p, size);
    if (hit != null) {
      setState(() {
        _selectedLocalId = hit.localId;
        _selectedObjectId = null;
        _hint = '${hit.name} selecionada. Arraste para mover.';
      });
      return;
    }
    final spot = _spot(_toWorld(p, size));
    if (spot == null) {
      setState(
        () => _hint = 'Aí não cabe: há outra coluna ou você está nesse lugar.',
      );
      return;
    }
    final partId = await DatabaseHelper.instance.insertScenePart(
      ScenePart(
        sceneId: sid,
        partType: 'column',
        x: spot.dx,
        z: spot.dy,
        width: _colHalf * 2,
        height: _dims.height,
        depth: _colHalf * 2,
      ),
    );
    if (!mounted) return;
    setState(() {
      final nextLocal = _columns.isEmpty
          ? 1
          : _columns.map((c) => c.localId).reduce(math.max) + 1;
      final col = _Column(
        scenePartId: partId,
        localId: nextLocal,
        x: spot.dx,
        z: spot.dy,
      );
      _columns = [..._columns, col];
      _selectedLocalId = col.localId;
      _selectedObjectId = null;
      _hint = '${col.name} criada.';
    });
  }

  void _planDragUpdate(Offset p, Size size) {
    final objectId = _draggingObjectId;
    if (objectId != null) {
      final object = _roomObjects.firstWhere(
        (item) => item.id == objectId,
        orElse: () => _roomObjects.isEmpty
            ? RoomObject(
                environmentId: _sceneId ?? 0,
                cutoutId: 0,
                imagePath: '',
                createdAt: DateTime.now(),
              )
            : _roomObjects.first,
      );
      if (object.id == null) return;
      final world = _toWorld(p, size);
      _moveObjectTo(world.dx, world.dy, object);
      return;
    }
    final id = _draggingLocalId;
    if (id == null) return;
    final spot = _spot(_toWorld(p, size), id);
    if (spot == null) return;
    setState(() {
      _selectedLocalId = id;
      _selectedObjectId = null;
      _columns = [
        for (final c in _columns)
          c.localId == id ? c.copyWith(x: spot.dx, z: spot.dy) : c,
      ];
    });
  }

  Future<void> _planDragEnd() async {
    if (_draggingObjectId != null) {
      await _planObjectDragEnd();
      return;
    }
    final id = _draggingLocalId;
    _draggingLocalId = null;
    if (id == null) return;
    final sid = _sceneId;
    if (sid == null) return;
    final col = _columns.firstWhere(
      (c) => c.localId == id,
      orElse: () => const _Column(localId: 0, x: 0, z: 0),
    );
    if (col.scenePartId == null) return;
    await DatabaseHelper.instance.updateScenePart(
      ScenePart(
        id: col.scenePartId!,
        sceneId: sid,
        partType: 'column',
        x: col.x,
        z: col.z,
        width: _colHalf * 2,
        height: _dims.height,
        depth: _colHalf * 2,
        memoryId: col.memoryId,
      ),
    );
  }

  Future<void> _removeSelected() async {
    final id = _selectedLocalId;
    if (id == null) return;
    final idx = _columns.indexWhere((c) => c.localId == id);
    if (idx < 0) return;
    final c = _columns[idx];
    if (c.scenePartId != null) {
      await DatabaseHelper.instance.deleteScenePart(c.scenePartId!);
    }
    if (c.memoryId != null) {
      await DatabaseHelper.instance.deleteMemory(c.memoryId!);
    }
    if (!mounted) return;
    setState(() {
      _columns = [..._columns.sublist(0, idx), ..._columns.sublist(idx + 1)];
      _selectedLocalId = null;
      _selectedObjectId = null;
      _hint = 'Coluna $id removida.';
    });
  }

  void _togglePlan() {
    setState(() {
      _plan = !_plan;
      _dress = false;
      _selectedLocalId = null;
      _selectedObjectId = null;
      _draggingLocalId = null;
      _draggingObjectId = null;
      _hint = _plan ? _planIdle : _idle;
    });
  }

  void _toggleDress() {
    setState(() {
      _dress = !_dress;
      _plan = false;
      _selectedLocalId = null;
      _selectedObjectId = null;
      _draggingLocalId = null;
      _draggingObjectId = null;
      _hint = _dress ? _dressIdle : _idle;
    });
  }

  void _setExplore(bool value) {
    setState(() {
      _explore = value;
      _selectedLocalId = null;
      _selectedObjectId = null;
      _draggingLocalId = null;
      _draggingObjectId = null;
      _hint = value
          ? _exploreIdle
          : _dress
          ? _dressIdle
          : _plan
          ? _planIdle
          : _idle;
    });
  }

  Future<ObjectMemory?> _reviewMemory(int objectId, bool remembered) async {
    final current = _objectMemories[objectId];
    if (current == null) return null;
    final now = DateTime.now();
    final updated = current.copyWith(
      recallOk: current.recallOk + (remembered ? 1 : 0),
      recallMiss: current.recallMiss + (remembered ? 0 : 1),
      lastReviewedAt: now,
      updatedAt: now,
    );
    await DatabaseHelper.instance.updateObjectMemory(updated);
    if (!mounted) return updated;
    setState(() {
      _objectMemories = {..._objectMemories, objectId: updated};
      _hint = remembered ? 'Revisão: lembrou.' : 'Revisão: esqueceu.';
    });
    return updated;
  }

  Future<void> _openMemoryCard(RoomObject object) async {
    final id = object.id;
    if (id == null) return;
    final memory = _objectMemories[id];
    if (memory == null) return;
    final action = await showObjectMemoryCard(
      context,
      object: object,
      memory: memory,
      onReview: (remembered) => _reviewMemory(id, remembered),
    );
    if (!mounted || action != 'edit') return;
    final current = _roomObjects.firstWhere(
      (item) => item.id == id,
      orElse: () => object,
    );
    await _openMemoryEditor(current);
  }

  List<Widget> _explorePins(Size size) {
    final camera = RoomViewCamera(x: _cam.x, z: _cam.z, yaw: _cam.yaw);
    final focal = _focal(size);
    final pins = <Widget>[];
    for (final object in _roomObjects) {
      final id = object.id;
      if (id == null) continue;
      final memory = _objectMemories[id];
      if (memory == null) continue;
      final point = projectLocusPin(
        object: object,
        aspect: _aspectFor(object),
        camera: camera,
        size: size,
        focal: focal,
      );
      if (point == null) continue;
      final left = (point.dx - 22)
          .clamp(0.0, math.max(0.0, size.width - 44))
          .toDouble();
      final top = (point.dy - 44)
          .clamp(0.0, math.max(0.0, size.height - 48))
          .toDouble();
      pins.add(
        Positioned(
          left: left,
          top: top,
          child: GestureDetector(
            key: Key('locus_pin_$id'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _openMemoryCard(object),
            child: SizedBox(
              width: 44,
              height: 48,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  const Icon(
                    Icons.location_on,
                    color: IsekaiColors.gold,
                    size: 38,
                  ),
                  Positioned(
                    top: 5,
                    child: Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: IsekaiColors.background,
                        shape: BoxShape.circle,
                        border: Border.all(color: IsekaiColors.gold, width: 1),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${memory.locusNumber}',
                          style: const TextStyle(
                            color: IsekaiColors.goldSoft,
                            fontSize: 11,
                            height: 1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return pins;
  }

  Future<void> _tap(Offset p, Size size) async {
    final f = _focal(size);
    if (!_dress) {
      final object = hitTestRoomObjects(
        _roomObjects,
        point: p,
        camera: RoomViewCamera(x: _cam.x, z: _cam.z, yaw: _cam.yaw),
        size: size,
        focal: f,
        aspectOf: _aspectFor,
      );
      if (object != null) {
        await _openObjectSheet(object);
        return;
      }
    }
    final a = (p.dx - size.width / 2) / f;
    final dy = (size.height / 2 - p.dy) / f;
    final s = math.sin(_cam.yaw);
    final c = math.cos(_cam.yaw);
    final dx = c * a + s;
    final dz = s * a - c;
    final x = _dims.width / 2;
    final z = _dims.length / 2;

    var best = double.infinity;
    int? index;
    void plane(double d, double origin, double pos, int i) {
      if (d == 0) return;
      final t = (pos - origin) / d;
      if (t > 0 && t < best) {
        best = t;
        index = i;
      }
    }

    plane(dz, _cam.z, -z, 0);
    plane(dx, _cam.x, x, 1);
    plane(dz, _cam.z, z, 2);
    plane(dx, _cam.x, -x, 3);
    plane(dy, _eye, 0, 4);
    plane(dy, _eye, _dims.height, 5);

    final pieceIndex = index;
    String? pieceName = pieceIndex == null ? null : _pieces[pieceIndex].name;
    _Column? hitColumn;

    if (!_dress) {
      for (final col in _columns) {
        var enter = double.negativeInfinity;
        var exit = double.infinity;
        var miss = false;
        void slab(double d, double origin, double center) {
          if (d == 0) {
            if ((origin - center).abs() > _colHalf) miss = true;
            return;
          }
          final a = (center - _colHalf - origin) / d;
          final b = (center + _colHalf - origin) / d;
          enter = math.max(enter, math.min(a, b));
          exit = math.min(exit, math.max(a, b));
        }

        slab(dx, _cam.x, col.x);
        slab(dz, _cam.z, col.z);
        if (miss || enter > exit || enter <= 0 || enter >= best) continue;
        final height = _eye + dy * enter;
        if (height < 0 || height > _dims.height) continue;
        best = enter;
        hitColumn = col;
      }
    }

    if (_dress) {
      if (pieceName == null) return;
      _openDressSheet(pieceName);
      return;
    }

    final targetName = hitColumn?.name ?? pieceName;
    if (targetName == null) return;
    if (best * math.sqrt(dx * dx + dz * dz) > _reach) {
      setState(() => _hint = 'Chegue mais perto: ${targetName.toLowerCase()}.');
      return;
    }
    if (hitColumn != null) {
      await _openMemoryForColumn(hitColumn);
      return;
    }
    final slug = _slugForPiece(pieceName!);
    if (slug != null && _pieceTargets.containsKey(slug)) {
      await _openPortalFaceSheet(pieceName, slug);
      return;
    }
    await _openMemoryForPiece(pieceName);
  }

  Future<void> _openObjectSheet(RoomObject object) async {
    final title = object.label?.trim();
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          key: const Key('room_object_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title == null || title.isEmpty ? 'Recorte' : title,
                textAlign: TextAlign.center,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Altura ${_fmt(object.heightM)} m · '
                'camada ${roomObjectLayerLabels[object.layer] ?? object.layer}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              const Text(
                'A memória e as âncoras deste recorte chegam no S9.2.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('room_object_sheet_close'),
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Fechar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPortalFaceSheet(String pieceName, String slug) async {
    final targetId = _pieceTargets[slug];
    if (targetId == null) return;
    final target = await DatabaseHelper.instance.getSceneById(targetId);
    if (!mounted) return;
    if (target == null) {
      showIsekaiMessage(context, 'Destino não encontrado');
      return;
    }
    final memoryId = _pieceMemories[pieceName];
    final memory = memoryId == null
        ? null
        : await DatabaseHelper.instance.getMemoryById(memoryId);
    if (!mounted) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          key: const Key('portal_face_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                target.name,
                textAlign: TextAlign.center,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Portal em ${pieceName.toLowerCase()}.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('portal_cross_button'),
                onPressed: () => Navigator.of(sheetContext).pop('cross'),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Atravessar'),
              ),
              if (memory != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('portal_memory_button'),
                  onPressed: () => Navigator.of(sheetContext).pop('memory'),
                  icon: const Icon(Icons.menu_book),
                  label: const Text('Abrir memória'),
                ),
              ],
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'memory' && memory != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => MemoryViewerScreen(memory: memory),
        ),
      );
      return;
    }
    if (action == 'cross') {
      final id = target.id;
      if (target.type == 'environment' && id == null) {
        showIsekaiMessage(context, 'Destino não encontrado');
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => target.type == 'environment'
              ? RoomScreen(sceneId: id)
              : SceneViewer(scene: target),
        ),
      );
    }
  }

  Future<void> _openDressSheet(String pieceName) async {
    final slug = _slugForPiece(pieceName);
    if (slug == null) return;
    final hasImage = _pieceImagePaths.containsKey(slug);
    final targetId = _pieceTargets[slug];
    final target = targetId == null
        ? null
        : await DatabaseHelper.instance.getSceneById(targetId);
    if (!mounted) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
          ),
          child: SingleChildScrollView(
            child: Padding(
              key: const Key('dress_sheet'),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    pieceName,
                    textAlign: TextAlign.center,
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hasImage ? 'Esta peça já está vestida.' : 'Sem imagem.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const Key('dress_pick_button'),
                    onPressed: () => Navigator.of(sheetContext).pop('pick'),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Escolher imagem'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('dress_layers_button'),
                    onPressed: () => Navigator.of(sheetContext).pop('layers'),
                    icon: const Icon(Icons.layers),
                    label: const Text('Camadas'),
                  ),
                  if (hasImage) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('dress_adjust_button'),
                      onPressed: () => Navigator.of(sheetContext).pop('adjust'),
                      icon: const Icon(Icons.tune),
                      label: const Text('Ajustar imagem'),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      key: const Key('dress_remove_button'),
                      onPressed: () => Navigator.of(sheetContext).pop('remove'),
                      icon: const Icon(Icons.hide_image),
                      label: const Text('Remover imagem'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('dress_portal_button'),
                    onPressed: () => Navigator.of(sheetContext).pop('portal'),
                    icon: const Icon(Icons.explore),
                    label: const Text('Portal para…'),
                  ),
                  if (targetId != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Portal → ${target?.name ?? '[Destino não encontrado]'}',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'portal') {
      await _openPortalPicker(pieceName, slug);
      return;
    }
    if (action == 'layers') {
      await _openSurfaceLayersForPiece(pieceName, slug);
      return;
    }
    if (action == 'adjust') {
      await _openImageAdjustSheet(pieceName, slug);
      return;
    }
    if (action == 'remove') {
      await _setPieceImage(slug, null);
      return;
    }
    final path = await _pickImagePath();
    if (!mounted || path == null) return;
    await _setPieceImage(slug, path);
  }

  Future<void> _openImageAdjustSheet(String pieceName, String slug) async {
    final initial = _pieceAdjustments[slug] ?? const ImageUvAdjustment();
    final result = await showModalBottomSheet<ImageUvAdjustment>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) =>
          _ImageAdjustSheet(title: pieceName, initial: initial),
    );
    if (!mounted || result == null) return;
    await _setPieceImageAdjustment(slug, result);
  }

  Future<void> _setPieceImageAdjustment(
    String slug,
    ImageUvAdjustment adjustment,
  ) async {
    final sid = _sceneId;
    if (sid == null) return;
    final parts = await DatabaseHelper.instance.getScenePartsForScene(sid);
    ScenePart? existing;
    for (final part in parts) {
      if (part.partType == slug) {
        existing = part;
        break;
      }
    }
    if (existing == null || existing.id == null) return;
    await DatabaseHelper.instance.updateScenePart(
      _piecePart(
        existing,
        imagePath: existing.imagePath,
        imageAdjustment: adjustment,
      ),
    );
    if (!mounted) return;
    setState(() {
      _pieceAdjustments[slug] = adjustment;
      _hint = 'Ajuste de imagem salvo.';
    });
  }

  String _portalPlaceDetail(Scene scene) {
    if (scene.type != 'environment') return 'Foto';
    return '${_fmt(scene.width ?? 3)} × ${_fmt(scene.depth ?? 3)} × '
        '${_fmt(scene.height ?? 2.7)} m';
  }

  IconData _portalPlaceIcon(Scene scene) {
    return scene.type == 'environment'
        ? Icons.meeting_room
        : Icons.photo_camera;
  }

  Future<void> _openPortalPicker(String pieceName, String slug) async {
    final sid = _sceneId;
    if (sid == null) return;
    final scenes = await DatabaseHelper.instance.getAllScenes();
    if (!mounted) return;
    final places = scenes
        .where(
          (scene) =>
              scene.id != sid &&
              (scene.type == 'image' || scene.type == 'environment'),
        )
        .toList();
    final currentId = _pieceTargets[slug];

    final selected = await showModalBottomSheet<Object?>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          key: const Key('dress_portal_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Portal em ${pieceName.toLowerCase()}',
                textAlign: TextAlign.center,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (places.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Nenhum outro lugar disponível.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      if (currentId != null)
                        ListTile(
                          key: const Key('dress_portal_clear'),
                          leading: const Icon(Icons.link_off),
                          title: const Text('Sem portal'),
                          subtitle: const Text('Remover destino desta face'),
                          onTap: () => Navigator.of(sheetContext).pop('clear'),
                        ),
                      for (final scene in places)
                        ListTile(
                          key: Key('dress_portal_target_${scene.id}'),
                          leading: Icon(_portalPlaceIcon(scene)),
                          title: Text(
                            scene.type == 'environment'
                                ? '${scene.name} · ambiente'
                                : scene.name,
                          ),
                          subtitle: Text(_portalPlaceDetail(scene)),
                          trailing: scene.id == currentId
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () => Navigator.of(sheetContext).pop(scene.id),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    if (selected == 'clear') {
      await _clearPiecePortal(slug);
      return;
    }
    if (selected is int) {
      await _setPiecePortal(slug, selected);
    }
  }

  Future<void> _setPiecePortal(String slug, int targetSceneId) async {
    final sid = _sceneId;
    if (sid == null) return;
    await DatabaseHelper.instance.setPiecePortalTarget(
      sid,
      slug,
      targetSceneId,
    );
    if (!mounted) return;
    setState(() {
      _pieceTargets[slug] = targetSceneId;
      _hint = 'Portal ligado nesta face.';
    });
  }

  Future<void> _clearPiecePortal(String slug) async {
    final sid = _sceneId;
    if (sid == null) return;
    await DatabaseHelper.instance.clearPiecePortalTarget(sid, slug);
    if (!mounted) return;
    setState(() {
      _pieceTargets.remove(slug);
      _hint = 'Portal removido desta face.';
    });
  }

  Future<void> _openSurfaceLayersForPiece(String pieceName, String slug) async {
    final sid = _sceneId;
    if (sid == null) return;
    final parts = await DatabaseHelper.instance.getScenePartsForScene(sid);
    ScenePart? existing;
    for (final part in parts) {
      if (part.partType == slug) {
        existing = part;
        break;
      }
    }
    int partId;
    if (existing?.id != null) {
      partId = existing!.id!;
    } else {
      var width = 1.0;
      var height = 1.0;
      for (final piece in _pieces) {
        if (piece.name == pieceName) {
          width = piece.w;
          height = piece.h;
          break;
        }
      }
      partId = await DatabaseHelper.instance.insertScenePart(
        ScenePart(sceneId: sid, partType: slug, width: width, height: height),
      );
    }
    if (!mounted) return;
    final bake = await showSurfaceLayersSheet(
      context,
      targetType: 'scene_part',
      targetId: partId,
      pickImage: _pickImagePath,
      onChanged: () {
        if (mounted) _load();
      },
    );
    if (!mounted || bake != true) return;
    await _bakePiece(partId, slug);
  }

  Future<void> _bakePiece(int partId, String slug) async {
    final sid = _sceneId;
    if (sid == null) return;
    final db = DatabaseHelper.instance;
    final parts = await db.getScenePartsForScene(sid);
    ScenePart? part;
    for (final item in parts) {
      if (item.id == partId) {
        part = item;
        break;
      }
    }
    if (part == null) return;
    final layers = await db.getSurfaceLayersForTarget('scene_part', partId);
    if (layers.isEmpty) return;
    final path = await SurfaceLayerComposer().bake(
      baseImagePath: part.imagePath,
      baseAdjustment: part.imageAdjustment,
      layers: layers,
    );
    if (!mounted) return;
    if (path == null) {
      showIsekaiMessage(context, 'Não foi possível fundir as camadas.');
      return;
    }
    await db.updateScenePart(
      _piecePart(
        part,
        imagePath: path,
        imageAdjustment: const ImageUvAdjustment(),
      ),
    );
    await db.deleteSurfaceLayersForTarget('scene_part', partId);
    await _load();
    if (!mounted) return;
    setState(() {
      _hint = 'Camadas fundidas em imagem única.';
    });
  }

  Future<void> _setPieceImage(String slug, String? path) async {
    final sid = _sceneId;
    if (sid == null) return;
    final normalized = path?.trim();
    final removing = normalized == null || normalized.isEmpty;
    final newImage = removing ? null : await _decodeImage(normalized);
    if (!mounted) {
      newImage?.dispose();
      return;
    }

    final parts = await DatabaseHelper.instance.getScenePartsForScene(sid);
    final matches = parts.where((p) => p.partType == slug).toList();
    final existing = matches.isEmpty ? null : matches.first;
    if (removing) {
      if (existing == null) return;
      final hasImage = (existing.imagePath ?? '').trim().isNotEmpty;
      if (!hasImage) return;
      if (existing.memoryId == null && existing.targetSceneId == null) {
        if (existing.id != null) {
          await DatabaseHelper.instance.deleteScenePart(existing.id!);
        }
      } else {
        await DatabaseHelper.instance.updateScenePart(
          _piecePart(existing, imagePath: null),
        );
      }
    } else if (existing == null) {
      await DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sid,
          partType: slug,
          width: 0,
          height: 0,
          imagePath: normalized,
        ),
      );
    } else {
      await DatabaseHelper.instance.updateScenePart(
        _piecePart(existing, imagePath: normalized),
      );
    }
    if (!mounted) {
      newImage?.dispose();
      return;
    }

    final oldImage = _pieceImages[slug];
    final pieceName = _pieceNameFromSlug(slug)?.toLowerCase() ?? 'peça';
    setState(() {
      if (removing) {
        _pieceImagePaths.remove(slug);
        _pieceImages.remove(slug);
        _hint = 'Imagem removida de: $pieceName.';
      } else {
        _pieceImagePaths[slug] = normalized;
        _pieceAdjustments[slug] =
            existing?.imageAdjustment ?? const ImageUvAdjustment();
        if (newImage != null) {
          _pieceImages[slug] = newImage;
        } else {
          _pieceImages.remove(slug);
        }
        _hint = 'Imagem aplicada em: $pieceName.';
      }
    });
    oldImage?.dispose();
  }

  ScenePart _piecePart(
    ScenePart existing, {
    required String? imagePath,
    int? memoryId,
    ImageUvAdjustment? imageAdjustment,
  }) {
    return ScenePart(
      id: existing.id,
      sceneId: existing.sceneId,
      partType: existing.partType,
      x: existing.x,
      y: existing.y,
      z: existing.z,
      width: existing.width,
      height: existing.height,
      depth: existing.depth,
      rotation: existing.rotation,
      color: existing.color,
      imagePath: imagePath,
      memoryId: memoryId ?? existing.memoryId,
      targetSceneId: existing.targetSceneId,
      zOrder: existing.zOrder,
      imageAdjustment: imageAdjustment ?? existing.imageAdjustment,
    );
  }

  Future<void> _openMemoryForColumn(_Column col) async {
    final sid = _sceneId;
    final partId = col.scenePartId;
    if (sid == null || partId == null) return;
    final memoryId = col.memoryId;
    Memory? current;
    if (memoryId != null) {
      current = await DatabaseHelper.instance.getMemoryById(memoryId);
    }
    if (!mounted) return;
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _MemoryDialog(
        place: col.name,
        initial: [current?.title ?? '', current?.contentMarkdown ?? ''],
      ),
    );
    if (!mounted || result == null) return;
    await _applyMemory(
      pieceName: null,
      column: col,
      partId: partId,
      memoryId: memoryId,
      title: result[0],
      text: result[1],
    );
  }

  Future<void> _openMemoryForPiece(String name) async {
    final sid = _sceneId;
    if (sid == null) return;
    final memoryId = _pieceMemories[name];
    Memory? current;
    if (memoryId != null) {
      current = await DatabaseHelper.instance.getMemoryById(memoryId);
    }
    if (!mounted) return;
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _MemoryDialog(
        place: name,
        initial: [current?.title ?? '', current?.contentMarkdown ?? ''],
      ),
    );
    if (!mounted || result == null) return;
    await _applyMemory(
      pieceName: name,
      column: null,
      partId: null,
      memoryId: memoryId,
      title: result[0],
      text: result[1],
    );
  }

  Future<void> _applyMemory({
    required String? pieceName,
    required _Column? column,
    required int? partId,
    required int? memoryId,
    required String title,
    required String text,
  }) async {
    final sid = _sceneId;
    if (sid == null) return;
    final isEmpty = title.isEmpty && text.isEmpty;
    final now = DateTime.now();

    if (isEmpty) {
      if (memoryId != null) {
        await DatabaseHelper.instance.deleteMemory(memoryId);
      }
      if (pieceName != null) {
        final slug = _slugForPiece(pieceName);
        if (slug != null) {
          await _clearPieceMemory(slug);
        }
        if (!mounted) return;
        setState(() {
          _pieceMemories.remove(pieceName);
          _hint = 'Esse lugar está sem memória.';
        });
      } else if (column != null && partId != null) {
        await DatabaseHelper.instance.updateScenePart(
          ScenePart(
            id: partId,
            sceneId: sid,
            partType: 'column',
            x: column.x,
            z: column.z,
            width: _colHalf * 2,
            height: _dims.height,
            depth: _colHalf * 2,
          ),
        );
        if (!mounted) return;
        setState(() {
          final idx = _columns.indexWhere((c) => c.localId == column.localId);
          if (idx >= 0) {
            _columns[idx] = _columns[idx].copyWith(clearMemory: true);
          }
          _hint = 'Esse lugar está sem memória.';
        });
      }
      return;
    }

    int mid;
    if (memoryId == null) {
      mid = await DatabaseHelper.instance.insertMemory(
        Memory(
          title: title,
          contentMarkdown: text,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } else {
      mid = memoryId;
      await DatabaseHelper.instance.updateMemory(
        Memory(
          id: memoryId,
          title: title,
          contentMarkdown: text,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    if (pieceName != null) {
      final slug = _slugForPiece(pieceName);
      if (slug != null) {
        await _upsertPiecePart(slug, mid);
      }
      if (!mounted) return;
      setState(() {
        _pieceMemories[pieceName] = mid;
        _hint = 'Memória guardada em: ${pieceName.toLowerCase()}.';
      });
    } else if (column != null && partId != null) {
      await DatabaseHelper.instance.updateScenePart(
        ScenePart(
          id: partId,
          sceneId: sid,
          partType: 'column',
          x: column.x,
          z: column.z,
          width: _colHalf * 2,
          height: _dims.height,
          depth: _colHalf * 2,
          memoryId: mid,
        ),
      );
      if (!mounted) return;
      setState(() {
        final idx = _columns.indexWhere((c) => c.localId == column.localId);
        if (idx >= 0) {
          _columns[idx] = _columns[idx].copyWith(memoryId: mid);
        }
        _hint = 'Memória guardada em: ${column.name.toLowerCase()}.';
      });
    }
  }

  Future<void> _upsertPiecePart(String slug, int memoryId) async {
    final sid = _sceneId;
    if (sid == null) return;
    final parts = await DatabaseHelper.instance.getScenePartsForScene(sid);
    final existing = parts.where((p) => p.partType == slug).toList();
    if (existing.isEmpty) {
      await DatabaseHelper.instance.insertScenePart(
        ScenePart(
          sceneId: sid,
          partType: slug,
          width: 0,
          height: 0,
          depth: 0,
          memoryId: memoryId,
        ),
      );
    } else {
      final part = existing.first;
      await DatabaseHelper.instance.updateScenePart(
        _piecePart(part, imagePath: part.imagePath, memoryId: memoryId),
      );
    }
  }

  Future<void> _clearPieceMemory(String slug) async {
    final sid = _sceneId;
    if (sid == null) return;
    final parts = await DatabaseHelper.instance.getScenePartsForScene(sid);
    final existing = parts.where((p) => p.partType == slug).toList();
    if (existing.isEmpty) return;
    final part = existing.first;
    if (part.id == null) return;
    final hasImage = (part.imagePath ?? '').trim().isNotEmpty;
    if (!hasImage && part.targetSceneId == null) {
      await DatabaseHelper.instance.deleteScenePart(part.id!);
      return;
    }
    await DatabaseHelper.instance.updateScenePart(
      part.copyWith(clearMemory: true),
    );
  }

  Widget _buildLocusMarker(RoomObject object, ObjectMemory memory, Size size) {
    final scale = _planScale(size);
    final point = size.center(Offset.zero) + Offset(object.x, object.z) * scale;
    final left = (point.dx - 12)
        .clamp(0.0, math.max(0.0, size.width - 24))
        .toDouble();
    final top = (point.dy - 38)
        .clamp(0.0, math.max(0.0, size.height - 24))
        .toDouble();
    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        child: Semantics(
          label: 'Loci ${memory.locusNumber}',
          child: Container(
            key: Key('room_object_locus_marker_${object.id}'),
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: IsekaiColors.background,
              shape: BoxShape.circle,
              border: Border.all(color: IsekaiColors.cyan, width: 1.5),
            ),
            child: Text(
              '${memory.locusNumber}',
              style: const TextStyle(
                color: IsekaiColors.cyan,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _secondaryControls() {
    final buttonStyle = TextButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
    return Container(
      key: const Key('room_secondary_controls'),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          if (!_plan)
            TextButton(
              style: buttonStyle,
              onPressed: () => _move(0, -0.25),
              child: const Text('◀ Passo'),
            ),
          TextButton(
            style: buttonStyle,
            onPressed: _editDims,
            child: Text(_dims.label),
          ),
          if (!_plan)
            TextButton(
              style: buttonStyle,
              onPressed: () => _move(0, 0.25),
              child: const Text('Passo ▶'),
            ),
          if (_plan)
            FilterChip(
              key: const Key('room_snap_toggle'),
              label: Text(_snapEnabled ? 'Snap: ON' : 'Snap: OFF'),
              selected: _snapEnabled,
              onSelected: (_) => _toggleSnap(),
            ),
          if (_plan && _selectedObjectId != null)
            TextButton(
              key: const Key('room_edit_object_button'),
              style: buttonStyle,
              onPressed: _editSelectedObject,
              child: const Text('Editar objeto'),
            ),
          if (_plan && _selectedObjectId == null)
            TextButton(
              style: buttonStyle,
              onPressed: _selectedLocalId == null ? null : _removeSelected,
              child: const Text('Remover coluna'),
            ),
          if (_lastRemovedObject != null)
            TextButton(
              key: const Key('room_undo_object_button'),
              style: buttonStyle,
              onPressed: _undoRemoveObject,
              child: const Text('Desfazer'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(key: Key('room_loading_indicator')),
        ),
      );
    }
    final nearDoor =
        widget.entryFace != null &&
        isNearInteriorDoor(
          _cam.x,
          _cam.z,
          face: widget.entryFace,
          width: _dims.width,
          depth: _dims.length,
        );
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            _sceneName,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          if (widget.entryFace != null)
            IconButton(
              key: const Key('room_door_exit_button'),
              tooltip: 'Sair',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.logout, size: 20),
            ),
          if (!_explore) ...[
            IconButton(
              key: const Key('dress_mode_button'),
              tooltip: 'Vestir',
              onPressed: _toggleDress,
              style: IconButton.styleFrom(
                backgroundColor: _dress ? IsekaiColors.gold : null,
                foregroundColor: _dress
                    ? IsekaiColors.background
                    : IsekaiColors.goldSoft,
              ),
              icon: Icon(_dress ? Icons.check : Icons.wallpaper),
            ),
            TextButton.icon(
              onPressed: _togglePlan,
              icon: Icon(_plan ? Icons.directions_walk : Icons.map),
              label: Text(_plan ? 'Andar' : 'Planta'),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (widget.entryFace != null)
              Semantics(
                key: const Key('room_door_entry_pose'),
                label:
                    '${widget.entryFace};'
                    'x=${_cam.x.toStringAsFixed(2)};'
                    'z=${_cam.z.toStringAsFixed(2)};'
                    'yaw=${_cam.yaw.toStringAsFixed(3)}',
                child: const SizedBox(width: 1, height: 1),
              ),
            SizedBox(
              height: 56,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    _hint,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        if (_plan && !_explore) {
                          final aspects = <int, double>{
                            for (final object in _roomObjects)
                              if (object.id != null)
                                object.id!: _aspectFor(object),
                          };
                          return GestureDetector(
                            key: const Key('plan_view'),
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) => _planTap(d.localPosition, size),
                            onPanDown: (d) {
                              final object = _roomObjectAtPlan(
                                d.localPosition,
                                size,
                              );
                              if (object != null) {
                                _draggingObjectId = object.id;
                                _draggingLocalId = null;
                                setState(() {
                                  _selectedObjectId = object.id;
                                  _selectedLocalId = null;
                                });
                              } else {
                                _draggingLocalId = _columnAt(
                                  d.localPosition,
                                  size,
                                )?.localId;
                                _draggingObjectId = null;
                              }
                            },
                            onPanUpdate: (d) =>
                                _planDragUpdate(d.localPosition, size),
                            onPanEnd: (_) => _planDragEnd(),
                            child: Stack(
                              children: [
                                CustomPaint(
                                  size: size,
                                  painter: _PlanPainter(
                                    _dims,
                                    _columns,
                                    _cam,
                                    _selectedLocalId,
                                    _roomObjects,
                                    aspects,
                                    _selectedObjectId,
                                    _roomObjectImages,
                                  ),
                                ),
                                for (final object in _roomObjects)
                                  if (object.id != null &&
                                      _objectMemories[object.id] != null)
                                    _buildLocusMarker(
                                      object,
                                      _objectMemories[object.id]!,
                                      size,
                                    ),
                              ],
                            ),
                          );
                        }
                        return GestureDetector(
                          key: const Key('room_view'),
                          behavior: HitTestBehavior.opaque,
                          onTapUp: _explore
                              ? null
                              : (d) => _tap(d.localPosition, size),
                          onPanUpdate: (d) =>
                              _move(-d.delta.dy * 0.007, 0, d.delta.dx * 0.006),
                          child: ClipRect(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CustomPaint(
                                  size: size,
                                  painter: _RoomPainter(
                                    _pieces,
                                    _columns,
                                    _dims.height,
                                    _cam,
                                    _pieceImages,
                                    _pieceTargets.keys.toSet(),
                                    _pieceAdjustments,
                                    _piecePartIds,
                                    _pieceLayers,
                                    _layerImages,
                                    _roomObjects,
                                    _roomObjectImages,
                                    {
                                      for (final object in _roomObjects)
                                        if (object.id != null)
                                          object.id!: _aspectFor(object),
                                    },
                                    widget.entryFace,
                                  ),
                                ),
                                if (_pieceTargets.isNotEmpty)
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    child: IgnorePointer(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (final slug in _pieceTargets.keys)
                                            SizedBox(
                                              key: Key('portal_face_$slug'),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                if (_roomObjects.isNotEmpty)
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    child: IgnorePointer(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (final object in _roomObjects)
                                            SizedBox(
                                              key: Key(
                                                'room_object_3d_${object.id}',
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                if (_explore) ..._explorePins(size),
                                if (_doorWallSlugForFace(widget.entryFace) !=
                                    null)
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    child: IgnorePointer(
                                      child: Semantics(
                                        key: const Key('room_door_outline'),
                                        label:
                                            'door_outline;${widget.entryFace}',
                                        child: const SizedBox(
                                          width: 1,
                                          height: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _RoomModeSwitch(
                      explore: _explore,
                      onChanged: _setExplore,
                    ),
                  ),
                  if (nearDoor)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          key: const Key('room_door_exit_near_button'),
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.logout),
                          label: const Text('Sair'),
                          style: FilledButton.styleFrom(
                            backgroundColor: IsekaiColors.gold,
                            foregroundColor: IsekaiColors.background,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (!_explore) _secondaryControls(),
            if (!_explore)
              RoomCutoutDrawer(
                collapsed: _drawerCollapsed,
                activeTab: _cutoutTab,
                cutouts: _cutouts,
                onToggle: () =>
                    setState(() => _drawerCollapsed = !_drawerCollapsed),
                onTabChanged: (tab) => setState(() {
                  _cutoutTab = tab;
                  _drawerCollapsed = false;
                }),
                onImport: _importCutout,
                onPlace: _placeCutout,
                onDeleteCutout: _deleteCutout,
              ),
          ],
        ),
      ),
    );
  }
}

class _RoomModeSwitch extends StatelessWidget {
  const _RoomModeSwitch({required this.explore, required this.onChanged});

  final bool explore;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('room_mode_switch'),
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
            child: _RoomModeSegment(
              keyValue: const Key('room_build_toggle'),
              label: 'Construir',
              icon: Icons.construction,
              selected: !explore,
              selectedColor: IsekaiColors.cyan,
              onTap: () => onChanged(false),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _RoomModeSegment(
              keyValue: const Key('room_explore_toggle'),
              label: 'Explorar',
              icon: Icons.explore_outlined,
              selected: explore,
              selectedColor: IsekaiColors.gold,
              onTap: () => onChanged(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomModeSegment extends StatelessWidget {
  const _RoomModeSegment({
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

class _CutoutMeta {
  const _CutoutMeta({required this.name, required this.category});

  final String name;
  final String category;
}

class _CutoutImportDialog extends StatefulWidget {
  const _CutoutImportDialog({required this.initialName});

  final String initialName;

  @override
  State<_CutoutImportDialog> createState() => _CutoutImportDialogState();
}

class _CutoutImportDialogState extends State<_CutoutImportDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName,
  );
  String _category = 'prop';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('cutout_import_dialog'),
      title: const Text('Importar recorte'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('cutout_name_field'),
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nome'),
          ),
          const SizedBox(height: 12),
          const Text('Categoria'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final entry in const {
                'surface': 'Superfície',
                'architecture': 'Arquitetura',
                'prop': 'Objeto',
              }.entries)
                ChoiceChip(
                  key: Key('cutout_category_${entry.key}'),
                  label: Text(entry.value),
                  selected: _category == entry.key,
                  onSelected: (_) => setState(() => _category = entry.key),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(
          key: const Key('cutout_import_confirm'),
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            Navigator.of(context)
                .pop(_CutoutMeta(name: name, category: _category));
          },
          child: const Text('Importar'),
        ),
      ],
    );
  }
}

class _MemoryDialog extends StatefulWidget {
  const _MemoryDialog({required this.place, required this.initial});
  final String place;
  final List<String> initial;
  @override
  State<_MemoryDialog> createState() => _MemoryDialogState();
}

class _MemoryDialogState extends State<_MemoryDialog> {
  late final TextEditingController _title = TextEditingController(
    text: widget.initial[0],
  );
  late final TextEditingController _text = TextEditingController(
    text: widget.initial[1],
  );
  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.place),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Título'),
          ),
          TextField(
            controller: _text,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'O que lembrar aqui?'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.pop(context, [_title.text.trim(), _text.text.trim()]),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _DimsDialog extends StatefulWidget {
  const _DimsDialog({required this.initial});
  final _Dims initial;
  @override
  State<_DimsDialog> createState() => _DimsDialogState();
}

class _DimsDialogState extends State<_DimsDialog> {
  late _Dims _value = widget.initial;
  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    double step,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ${_fmt(value)} m'),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: ((max - min) / step).round(),
          onChanged: (v) => onChanged((v * 10).round() / 10),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Medidas'),
      scrollable: true,
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final e in _presets.entries)
                  ActionChip(
                    label: Text(e.key),
                    onPressed: () => setState(() => _value = e.value),
                  ),
              ],
            ),
            _slider('Largura', _value.width, 2, 20, 0.5, (v) {
              setState(() => _value = _Dims(v, _value.length, _value.height));
            }),
            _slider('Comprimento', _value.length, 2, 20, 0.5, (v) {
              setState(() => _value = _Dims(_value.width, v, _value.height));
            }),
            _slider('Altura', _value.height, 2, 6, 0.1, (v) {
              setState(() => _value = _Dims(_value.width, _value.length, v));
            }),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _value),
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(
    this.pieces,
    this.columns,
    this.height,
    this.cam,
    this.images,
    this.portals,
    this.adjustments,
    this.partIds,
    this.layersByPart,
    this.layerImages,
    this.objects,
    this.objectImages,
    this.objectAspects,
    this.doorFace,
  );
  final List<_Piece> pieces;
  final List<_Column> columns;
  final double height;
  final _Camera cam;
  final Map<String, ui.Image> images;
  final Set<String> portals;
  final Map<String, ImageUvAdjustment> adjustments;
  final Map<String, int> partIds;
  final Map<int, List<SurfaceLayer>> layersByPart;
  final Map<String, ui.Image> layerImages;
  final List<RoomObject> objects;
  final Map<int, ui.Image> objectImages;
  final Map<int, double> objectAspects;
  final String? doorFace;

  _V _view(_V p) {
    final dx = p.x - cam.x;
    final dz = p.z - cam.z;
    final s = math.sin(cam.yaw);
    final c = math.cos(cam.yaw);
    return _V(dx * c + dz * s, p.y - _eye, dx * s - dz * c);
  }

  _V _viewDirection(_V v) {
    final s = math.sin(cam.yaw);
    final c = math.cos(cam.yaw);
    return _V(v.x * c + v.z * s, v.y, v.x * s - v.z * c);
  }

  _V _cut(_V a, _V b) {
    final t = (_near - a.z) / (b.z - a.z);
    return _V(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, _near);
  }

  Offset _project(_V p, Size size, double f) =>
      Offset(size.width / 2 + p.x / p.z * f, size.height / 2 - p.y / p.z * f);

  void _fill(Canvas canvas, Size size, double f, List<_V> world, Paint paint) {
    final pts = world.map(_view).toList();
    final clipped = <_V>[];
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % pts.length];
      if (a.z >= _near) clipped.add(a);
      if ((a.z >= _near) != (b.z >= _near)) clipped.add(_cut(a, b));
    }
    if (clipped.length < 3) return;
    canvas.drawPath(
      Path()..addPolygon([for (final p in clipped) _project(p, size, f)], true),
      paint,
    );
  }

  void _line(Canvas canvas, Size size, double f, _V from, _V to, Paint paint) {
    var a = _view(from);
    var b = _view(to);
    if (a.z < _near && b.z < _near) return;
    if (a.z < _near) a = _cut(a, b);
    if (b.z < _near) b = _cut(b, a);
    canvas.drawLine(_project(a, size, f), _project(b, size, f), paint);
  }

  Paint _edgePaint(_Piece p, Color? edgeColor, {double width = 2}) {
    return Paint()
      ..color =
          edgeColor ??
          Color.lerp(
            p.color,
            IsekaiColors.background,
            IsekaiMoldColors.gridEdgeStrength,
          )!
      ..strokeWidth = width;
  }

  void _textured(
    Canvas canvas,
    Size size,
    double f,
    _Piece p,
    String slug,
    ui.Image image, {
    Color? edgeColor,
    bool portal = false,
  }) {
    _fill(canvas, size, f, [
      p.at(0, 0),
      p.at(p.w, 0),
      p.at(p.w, p.h),
      p.at(0, p.h),
    ], Paint()..color = p.color);

    final adjustment = adjustments[slug] ?? const ImageUvAdjustment();
    final faceAspect = p.w / p.h;
    final uvRect = fitImageUvRect(
      faceAspectWOverH: faceAspect,
      imageWidth: image.width.toDouble(),
      imageHeight: image.height.toDouble(),
      fitMode: adjustment.fitMode,
    );
    final origin = _view(p.origin);
    final du = _viewDirection(_V(p.du.x * p.w, p.du.y * p.w, p.du.z * p.w));
    final dv = _viewDirection(_V(p.dv.x * p.h, p.dv.y * p.h, p.dv.z * p.h));
    final mesh = subdivideFaceQuad(
      ox: origin.x,
      oy: origin.y,
      oz: origin.z,
      dux: du.x,
      duy: du.y,
      duz: du.z,
      dvx: dv.x,
      dvy: dv.y,
      dvz: dv.z,
      nx: _dressSubdivisions,
      ny: _dressSubdivisions,
      uvRect: uvRect,
    );
    final clipped = clipTrianglesNearPlane(mesh, _near);
    if (clipped.isNotEmpty) {
      final positions = <Offset>[];
      final textureCoordinates = <Offset>[];
      final indices = <int>[];
      for (final tri in clipped) {
        final base = positions.length;
        for (final vertex in [tri.a, tri.b, tri.c]) {
          positions.add(_project(_V(vertex.x, vertex.y, vertex.z), size, f));
          textureCoordinates.add(
            adjustedVertexUvPixels(
              vertex,
              faceAspectWOverH: faceAspect,
              imageWidth: image.width.toDouble(),
              imageHeight: image.height.toDouble(),
              mapping: roomFaceUvMapping,
              adjustment: adjustment,
            ),
          );
        }
        indices.addAll([base, base + 1, base + 2]);
      }
      final tileMode = imageUvTileMode(adjustment.fitMode);
      final paint = Paint()
        ..shader = ui.ImageShader(
          image,
          tileMode,
          tileMode,
          Matrix4.identity().storage,
          filterQuality: ui.FilterQuality.medium,
        );
      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: textureCoordinates,
        indices: indices,
      );
      canvas.drawVertices(vertices, ui.BlendMode.srcOver, paint);
      vertices.dispose();
      _drawPieceLayers(canvas, size, f, p, slug);

      final shade = (_dressShade[slug] ?? 0.1).clamp(0.0, 0.3);
      if (shade > 0) {
        final overlay = Paint()
          ..color = const Color(0xFF000000).withValues(alpha: shade);
        for (var i = 0; i < positions.length; i += 3) {
          canvas.drawPath(
            Path()..addPolygon([
              positions[i],
              positions[i + 1],
              positions[i + 2],
            ], true),
            overlay,
          );
        }
      }
    }

    final edge = _edgePaint(
      p,
      portal ? IsekaiColors.gold : edgeColor,
      width: portal ? 4 : 2,
    );
    _line(canvas, size, f, p.at(0, 0), p.at(p.w, 0), edge);
    _line(canvas, size, f, p.at(p.w, 0), p.at(p.w, p.h), edge);
    _line(canvas, size, f, p.at(p.w, p.h), p.at(0, p.h), edge);
    _line(canvas, size, f, p.at(0, p.h), p.at(0, 0), edge);
  }

  List<SurfaceLayer> _layersForSlug(String slug) {
    final partId = partIds[slug];
    if (partId == null) return const [];
    return layersByPart[partId] ?? const [];
  }

  bool _pieceHasLayers(String slug) {
    return _layersForSlug(slug).any(
      (layer) =>
          layer.visible &&
          (layer.imagePath ?? '').trim().isNotEmpty &&
          layerImages.containsKey((layer.imagePath ?? '').trim()),
    );
  }

  void _drawPieceLayers(
    Canvas canvas,
    Size size,
    double f,
    _Piece p,
    String slug,
  ) {
    final layers = _layersForSlug(slug);
    if (layers.isEmpty) return;
    final faceAspect = p.w / p.h;
    final origin = _view(p.origin);
    final du = _viewDirection(_V(p.du.x * p.w, p.du.y * p.w, p.du.z * p.w));
    final dv = _viewDirection(_V(p.dv.x * p.h, p.dv.y * p.h, p.dv.z * p.h));
    for (final layer in layers) {
      if (!layer.visible) continue;
      final path = (layer.imagePath ?? '').trim();
      final layerImage = layerImages[path];
      if (layerImage == null) continue;
      final adjustment = layer.adjustment;
      final uvRect = fitImageUvRect(
        faceAspectWOverH: faceAspect,
        imageWidth: layerImage.width.toDouble(),
        imageHeight: layerImage.height.toDouble(),
        fitMode: adjustment.fitMode,
      );
      final mesh = subdivideFaceQuad(
        ox: origin.x,
        oy: origin.y,
        oz: origin.z,
        dux: du.x,
        duy: du.y,
        duz: du.z,
        dvx: dv.x,
        dvy: dv.y,
        dvz: dv.z,
        nx: _dressSubdivisions,
        ny: _dressSubdivisions,
        uvRect: uvRect,
      );
      final clipped = clipTrianglesNearPlane(mesh, _near);
      if (clipped.isEmpty) continue;
      final positions = <Offset>[];
      final textureCoordinates = <Offset>[];
      final indices = <int>[];
      for (final tri in clipped) {
        final base = positions.length;
        for (final vertex in [tri.a, tri.b, tri.c]) {
          positions.add(_project(_V(vertex.x, vertex.y, vertex.z), size, f));
          textureCoordinates.add(
            adjustedVertexUvPixels(
              vertex,
              faceAspectWOverH: faceAspect,
              imageWidth: layerImage.width.toDouble(),
              imageHeight: layerImage.height.toDouble(),
              mapping: roomFaceUvMapping,
              adjustment: adjustment,
            ),
          );
        }
        indices.addAll([base, base + 1, base + 2]);
      }
      final tileMode = imageUvTileMode(adjustment.fitMode);
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: layer.opacity)
        ..shader = ui.ImageShader(
          layerImage,
          tileMode,
          tileMode,
          Matrix4.identity().storage,
          filterQuality: ui.FilterQuality.medium,
        );
      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: textureCoordinates,
        indices: indices,
      );
      canvas.drawVertices(vertices, ui.BlendMode.srcOver, paint);
      vertices.dispose();
    }
  }

  void _piece(
    Canvas canvas,
    Size size,
    double f,
    _Piece p, {
    Color? edgeColor,
  }) {
    final slug = _slugForPiece(p.name);
    final image = slug == null ? null : images[slug];
    final portal = slug != null && portals.contains(slug);
    if (slug != null && image != null) {
      _textured(
        canvas,
        size,
        f,
        p,
        slug,
        image,
        edgeColor: portal ? IsekaiColors.gold : edgeColor,
        portal: portal,
      );
      return;
    }
    _fill(canvas, size, f, [
      p.at(0, 0),
      p.at(p.w, 0),
      p.at(p.w, p.h),
      p.at(0, p.h),
    ], Paint()..color = p.color);
    if (slug != null && _pieceHasLayers(slug)) {
      _drawPieceLayers(canvas, size, f, p, slug);
    }
    final minor = Paint()
      ..color = Color.lerp(
        p.color,
        IsekaiColors.background,
        IsekaiMoldColors.gridMinorStrength,
      )!
      ..strokeWidth = 1;
    final major = Paint()
      ..color = Color.lerp(
        p.color,
        IsekaiColors.background,
        IsekaiMoldColors.gridMajorStrength,
      )!
      ..strokeWidth = 1.5;
    final edge = _edgePaint(
      p,
      portal ? IsekaiColors.gold : edgeColor,
      width: portal ? 4 : 2,
    );
    for (var i = 1; i * 0.5 < p.w; i++) {
      _line(
        canvas,
        size,
        f,
        p.at(i * 0.5, 0),
        p.at(i * 0.5, p.h),
        i.isEven ? major : minor,
      );
    }
    for (var i = 1; i * 0.5 < p.h; i++) {
      _line(
        canvas,
        size,
        f,
        p.at(0, i * 0.5),
        p.at(p.w, i * 0.5),
        i.isEven ? major : minor,
      );
    }
    _line(canvas, size, f, p.at(0, 0), p.at(p.w, 0), edge);
    _line(canvas, size, f, p.at(p.w, 0), p.at(p.w, p.h), edge);
    _line(canvas, size, f, p.at(p.w, p.h), p.at(0, p.h), edge);
    _line(canvas, size, f, p.at(0, p.h), p.at(0, 0), edge);
  }

  void _objectShadow(Canvas canvas, Size size, double f, RoomObject object) {
    final view = _view(_V(object.x, 0, object.z));
    if (view.z < _near) return;
    final width = object.heightM * (objectAspects[object.id] ?? 1.0);
    final screenWidth = width / view.z * f;
    final center = _project(view, size, f);
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: math.max(6, screenWidth * 0.85),
        height: math.max(3, screenWidth * 0.22),
      ),
      Paint()..color = const Color(0x55000000),
    );
  }

  void _texturedObject(Canvas canvas, Size size, double f, RoomObject object) {
    final image = objectImages[object.id];
    final aspect = objectAspects[object.id] ?? 1.0;
    final quad = [
      for (final point in roomObjectQuad(object, aspect: aspect))
        _V(point.x, point.y, point.z),
    ];
    if (image == null) {
      _fill(canvas, size, f, quad, Paint()..color = IsekaiColors.cyanDim);
      return;
    }
    final tl = _view(quad[3]);
    final tr = _view(quad[2]);
    final bl = _view(quad[0]);
    final uvRect = ImageUvRect(
      left: 0,
      top: 0,
      width: image.width.toDouble(),
      height: image.height.toDouble(),
    );
    final mesh = subdivideFaceQuad(
      ox: tl.x,
      oy: tl.y,
      oz: tl.z,
      dux: tr.x - tl.x,
      duy: tr.y - tl.y,
      duz: tr.z - tl.z,
      dvx: bl.x - tl.x,
      dvy: bl.y - tl.y,
      dvz: bl.z - tl.z,
      nx: 2,
      ny: 2,
      uvRect: uvRect,
    );
    final clipped = clipTrianglesNearPlane(mesh, _near);
    if (clipped.isEmpty) return;
    final positions = <Offset>[];
    final textureCoordinates = <Offset>[];
    final indices = <int>[];
    for (final tri in clipped) {
      final base = positions.length;
      for (final vertex in [tri.a, tri.b, tri.c]) {
        positions.add(_project(_V(vertex.x, vertex.y, vertex.z), size, f));
        textureCoordinates.add(vertexUvPixels(vertex, uvRect));
      }
      indices.addAll([base, base + 1, base + 2]);
    }
    final paint = Paint()
      ..shader = ui.ImageShader(
        image,
        ui.TileMode.clamp,
        ui.TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: ui.FilterQuality.medium,
      );
    final vertices = ui.Vertices(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: textureCoordinates,
      indices: indices,
    );
    canvas.drawVertices(vertices, ui.BlendMode.srcOver, paint);
    vertices.dispose();
  }

  List<_Piece> _faces(_Column c) {
    const up = _V(0, 1, 0);
    const side = _colHalf * 2;
    const light = IsekaiMoldColors.columnLight;
    const dark = IsekaiMoldColors.columnDark;
    final x0 = c.x - _colHalf;
    final x1 = c.x + _colHalf;
    final z0 = c.z - _colHalf;
    final z1 = c.z + _colHalf;
    return [
      if (cam.z < z0)
        _Piece(
          c.name,
          light,
          _V(x0, 0, z0),
          const _V(1, 0, 0),
          up,
          side,
          height,
        ),
      if (cam.z > z1)
        _Piece(
          c.name,
          light,
          _V(x1, 0, z1),
          const _V(-1, 0, 0),
          up,
          side,
          height,
        ),
      if (cam.x < x0)
        _Piece(
          c.name,
          dark,
          _V(x0, 0, z1),
          const _V(0, 0, -1),
          up,
          side,
          height,
        ),
      if (cam.x > x1)
        _Piece(
          c.name,
          dark,
          _V(x1, 0, z0),
          const _V(0, 0, 1),
          up,
          side,
          height,
        ),
    ];
  }

  void _doorOutline(Canvas canvas, Size size, double f, _Piece wall) {
    final doorWidth = math.min(roomDoorWidth, wall.w);
    final doorHeight = math.min(roomDoorHeight, wall.h);
    if (doorWidth <= 0 || doorHeight <= 0) return;
    final u0 = (wall.w - doorWidth) / 2;
    final bl = wall.at(u0, 0);
    final br = wall.at(u0 + doorWidth, 0);
    final tr = wall.at(u0 + doorWidth, doorHeight);
    final tl = wall.at(u0, doorHeight);
    _fill(canvas, size, f, [
      bl,
      br,
      tr,
      tl,
    ], Paint()..color = IsekaiColors.gold.withValues(alpha: 0.16));
    final stroke = Paint()
      ..color = IsekaiColors.gold.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    _line(canvas, size, f, bl, br, stroke);
    _line(canvas, size, f, br, tr, stroke);
    _line(canvas, size, f, tr, tl, stroke);
    _line(canvas, size, f, tl, bl, stroke);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final f = _focal(size);
    final doorWallSlug = _doorWallSlugForFace(doorFace);
    for (final p in pieces) {
      _piece(canvas, size, f, p);
      if (doorWallSlug != null && _slugForPiece(p.name) == doorWallSlug) {
        _doorOutline(canvas, size, f, p);
      }
    }
    final orderedObjects = orderRoomObjects(
      objects,
      camera: RoomViewCamera(x: cam.x, z: cam.z, yaw: cam.yaw),
      aspectOf: (object) => objectAspects[object.id] ?? 1.0,
    );
    for (final object in orderedObjects) {
      _objectShadow(canvas, size, f, object);
    }
    for (final object in orderedObjects) {
      _texturedObject(canvas, size, f, object);
    }
    double dist(_Column c) =>
        (c.x - cam.x) * (c.x - cam.x) + (c.z - cam.z) * (c.z - cam.z);
    final ordered = [...columns]..sort((a, b) => dist(b).compareTo(dist(a)));
    for (final c in ordered) {
      for (final face in _faces(c)) {
        _piece(canvas, size, f, face, edgeColor: IsekaiMoldColors.columnEdge);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoomPainter oldDelegate) =>
      oldDelegate.cam != cam ||
      oldDelegate.pieces != pieces ||
      oldDelegate.columns != columns ||
      oldDelegate.images != images ||
      oldDelegate.portals != portals ||
      oldDelegate.objects != objects ||
      oldDelegate.objectImages != objectImages ||
      oldDelegate.objectAspects != objectAspects ||
      oldDelegate.doorFace != doorFace;
}

class _PlanPainter extends CustomPainter {
  _PlanPainter(
    this.dims,
    this.columns,
    this.cam,
    this.selected,
    this.objects,
    this.aspects,
    this.selectedObject,
    this.images,
  );
  final _Dims dims;
  final List<_Column> columns;
  final _Camera cam;
  final int? selected;
  final List<RoomObject> objects;
  final Map<int, double> aspects;
  final int? selectedObject;
  final Map<int, ui.Image> images;

  String _shortName(String name) =>
      name.length <= 10 ? name : '${name.substring(0, 9)}…';

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      (size.width - 32) / dims.width,
      (size.height - 32) / dims.length,
    );
    if (scale <= 0) return;
    final center = size.center(Offset.zero);
    Offset at(double x, double z) => center + Offset(x, z) * scale;
    final x = dims.width / 2;
    final z = dims.length / 2;

    final room = Rect.fromPoints(at(-x, -z), at(x, z));
    canvas.drawRect(room, Paint()..color = IsekaiMoldColors.planBackground);
    final grid = Paint()
      ..color = IsekaiMoldColors.planGrid
      ..strokeWidth = 1;
    for (var i = 1; i < dims.width; i++) {
      canvas.drawLine(at(-x + i, -z), at(-x + i, z), grid);
    }
    for (var i = 1; i < dims.length; i++) {
      canvas.drawLine(at(-x, -z + i), at(x, -z + i), grid);
    }
    canvas.drawRect(
      room,
      Paint()
        ..color = IsekaiMoldColors.planBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    for (final c in columns) {
      canvas.drawRect(
        Rect.fromPoints(
          at(c.x - _colHalf, c.z - _colHalf),
          at(c.x + _colHalf, c.z + _colHalf),
        ),
        Paint()
          ..color = c.localId == selected
              ? IsekaiMoldColors.planSelected
              : IsekaiMoldColors.planColumn,
      );
    }

    for (final object in objects) {
      final aspect = aspects[object.id] ?? 1.0;
      final quad = roomObjectQuad(object, aspect: aspect);
      final a = at(quad[0].x, quad[0].z);
      final b = at(quad[1].x, quad[1].z);
      final center = at(object.x, object.z);
      final isSelected = object.id == selectedObject;
      final widthPx = (a - b).distance;
      final length = math.max(26.0, widthPx);
      final thickness = math.max(22.0, math.min(40.0, widthPx * 0.55));
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: length,
        height: thickness,
      );
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4));
      final image = images[object.id];
      final rad = object.rotationYDeg * math.pi / 180;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-rad);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = image == null
              ? IsekaiColors.cyanDim
              : IsekaiMoldColors.planBackground,
      );
      if (image != null && image.width > 0 && image.height > 0) {
        canvas.save();
        canvas.clipRRect(rrect);
        final imageAspect = image.width / image.height;
        var drawWidth = length;
        var drawHeight = length / imageAspect;
        if (drawHeight < thickness) {
          drawHeight = thickness;
          drawWidth = thickness * imageAspect;
        }
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromCenter(
            center: Offset.zero,
            width: drawWidth,
            height: drawHeight,
          ),
          Paint()..filterQuality = ui.FilterQuality.medium,
        );
        canvas.restore();
      }
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = isSelected
              ? IsekaiColors.cyan
              : IsekaiColors.cyan.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 2 : 1,
      );
      if (isSelected) {
        final tick = Paint()
          ..color = IsekaiColors.cyan
          ..strokeWidth = 2;
        const sizeTick = 6.0;
        for (final corner in [
          rect.topLeft,
          rect.topRight,
          rect.bottomLeft,
          rect.bottomRight,
        ]) {
          final dx = corner == rect.topLeft || corner == rect.bottomLeft
              ? sizeTick
              : -sizeTick;
          final dy = corner == rect.topLeft || corner == rect.topRight
              ? sizeTick
              : -sizeTick;
          canvas.drawLine(corner, corner + Offset(dx, 0), tick);
          canvas.drawLine(corner, corner + Offset(0, dy), tick);
        }
      }
      canvas.restore();
      final label = object.label?.trim();
      final name = _shortName(
        label == null || label.isEmpty ? 'Recorte' : label,
      );
      final text = TextPainter(
        text: TextSpan(
          text: name,
          style: TextStyle(
            fontSize: 10,
            color: isSelected ? IsekaiColors.cyan : IsekaiColors.textMuted,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: 110);
      final halfDiagonal =
          math.sqrt(length * length + thickness * thickness) / 2;
      text.paint(
        canvas,
        Offset(center.dx - text.width / 2, center.dy + halfDiagonal + 3),
      );
    }

    final me = at(cam.x, cam.z);
    final look = Offset(math.sin(cam.yaw), -math.cos(cam.yaw));
    final paint = Paint()
      ..color = IsekaiMoldColors.planObserver
      ..strokeWidth = 3;
    canvas.drawCircle(me, 7, paint);
    canvas.drawLine(me, me + look * 22, paint);
  }

  @override
  bool shouldRepaint(covariant _PlanPainter oldDelegate) =>
      oldDelegate.dims != dims ||
      oldDelegate.columns != columns ||
      oldDelegate.cam != cam ||
      oldDelegate.selected != selected ||
      oldDelegate.objects != objects ||
      oldDelegate.aspects != aspects ||
      oldDelegate.selectedObject != selectedObject ||
      oldDelegate.images != images;
}

class _ImageAdjustSheet extends StatefulWidget {
  const _ImageAdjustSheet({required this.title, required this.initial});

  final String title;
  final ImageUvAdjustment initial;

  @override
  State<_ImageAdjustSheet> createState() => _ImageAdjustSheetState();
}

class _ImageAdjustSheetState extends State<_ImageAdjustSheet> {
  late final TextEditingController _offsetX;
  late final TextEditingController _offsetY;
  late final TextEditingController _scale;
  late final TextEditingController _rotation;
  late String _fitMode;

  @override
  void initState() {
    super.initState();
    _offsetX = TextEditingController(
      text: _formatNumber(widget.initial.offsetX),
    );
    _offsetY = TextEditingController(
      text: _formatNumber(widget.initial.offsetY),
    );
    _scale = TextEditingController(text: _formatNumber(widget.initial.scale));
    _rotation = TextEditingController(
      text: _formatNumber(widget.initial.rotationDeg),
    );
    _fitMode = normalizeImageFitMode(widget.initial.fitMode);
  }

  @override
  void dispose() {
    _offsetX.dispose();
    _offsetY.dispose();
    _scale.dispose();
    _rotation.dispose();
    super.dispose();
  }

  String _formatNumber(double value) {
    final fixed = value.toStringAsFixed(2);
    return fixed.endsWith('.00') ? fixed.substring(0, fixed.length - 3) : fixed;
  }

  double _parse(TextEditingController controller, double fallback) {
    final text = controller.text.trim().replaceAll(',', '.');
    return double.tryParse(text) ?? fallback;
  }

  void _nudge(
    TextEditingController controller,
    double delta,
    double min,
    double max, {
    double fallback = 0,
  }) {
    final current = _parse(controller, fallback);
    final next = (current + delta).clamp(min, max).toDouble();
    setState(() {
      controller.text = _formatNumber(next);
    });
  }

  ImageUvAdjustment _value() {
    return ImageUvAdjustment(
      offsetX: _parse(_offsetX, 0).clamp(-2, 2).toDouble(),
      offsetY: _parse(_offsetY, 0).clamp(-2, 2).toDouble(),
      scale: _parse(_scale, 1).clamp(0.1, 4).toDouble(),
      rotationDeg: _parse(_rotation, 0).clamp(-180, 180).toDouble(),
      fitMode: _fitMode,
    );
  }

  void _reset() {
    setState(() {
      _offsetX.text = '0';
      _offsetY.text = '0';
      _scale.text = '1';
      _rotation.text = '0';
      _fitMode = defaultImageFitMode;
    });
  }

  Widget _fitChip(String mode, String label) {
    return ChoiceChip(
      key: Key('dress_uv_fit_$mode'),
      label: Text(label),
      selected: _fitMode == mode,
      onSelected: (_) => setState(() => _fitMode = mode),
    );
  }

  Widget _adjustRow({
    required String keyBase,
    required String label,
    required TextEditingController controller,
    required double step,
    required double min,
    required double max,
    required double fallback,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 74,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        IconButton(
          key: Key('${keyBase}_minus'),
          tooltip: 'Diminuir',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: () =>
              _nudge(controller, -step, min, max, fallback: fallback),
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
          tooltip: 'Aumentar',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(Icons.add_circle_outline),
          onPressed: () =>
              _nudge(controller, step, min, max, fallback: fallback),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          child: Column(
            key: const Key('dress_uv_sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ajustar imagem · ${widget.title}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _fitChip('cover', 'Cobrir'),
                  _fitChip('contain', 'Conter'),
                  _fitChip('stretch', 'Esticar'),
                  _fitChip('tile', 'Repetir'),
                ],
              ),
              const SizedBox(height: 6),
              _adjustRow(
                keyBase: 'dress_uv_offset_x',
                label: 'Desloc. X',
                controller: _offsetX,
                step: 0.05,
                min: -2,
                max: 2,
                fallback: 0,
              ),
              _adjustRow(
                keyBase: 'dress_uv_offset_y',
                label: 'Desloc. Y',
                controller: _offsetY,
                step: 0.05,
                min: -2,
                max: 2,
                fallback: 0,
              ),
              _adjustRow(
                keyBase: 'dress_uv_scale',
                label: 'Escala',
                controller: _scale,
                step: 0.1,
                min: 0.1,
                max: 4,
                fallback: 1,
              ),
              _adjustRow(
                keyBase: 'dress_uv_rotation',
                label: 'Giro (°)',
                controller: _rotation,
                step: 15,
                min: -180,
                max: 180,
                fallback: 0,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('dress_uv_reset'),
                      onPressed: _reset,
                      child: const Text('Padrão'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const Key('dress_uv_apply'),
                      onPressed: () => Navigator.of(context).pop(_value()),
                      child: const Text('Aplicar ajuste'),
                    ),
                  ),
                ],
              ),
              TextButton(
                key: const Key('dress_uv_cancel'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
