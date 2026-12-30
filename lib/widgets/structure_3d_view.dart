import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/door_portal.dart';
import 'package:ske/geometry/draw_order.dart';
import 'package:ske/geometry/face_texture.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/geometry/shape_meshes.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/models/surface_layer.dart';
import 'package:ske/theme/isekai_theme.dart';

enum StructureViewMode { list, outside }

const Map<String, double> _outerShade = {
  'piece_wall_front': 0.08,
  'piece_wall_right': 0.12,
  'piece_wall_back': 0.16,
  'piece_wall_left': 0.20,
  'piece_ceiling': 0.04,
};

const int _outerSubdivisions = 6;
const int _shapeShadowSamples = 24;

const Map<String, double> _shapeShade = {
  'shape_cylinder_side': 0.1,
  'shape_cylinder_top': 0.04,
  'shape_cylinder_bottom': 0.16,
  'shape_cone_side': 0.1,
  'shape_cone_base': 0.16,
  'shape_sphere': 0.08,
  'shape_plane': 0.06,
};

Color _moldColor(String partType) => switch (partType) {
  'piece_wall_front' => IsekaiMoldColors.wallFront,
  'piece_wall_right' => IsekaiMoldColors.wallRight,
  'piece_wall_back' => IsekaiMoldColors.wallBack,
  'piece_wall_left' => IsekaiMoldColors.wallLeft,
  'piece_ceiling' => IsekaiMoldColors.ceiling,
  _ => IsekaiMoldColors.floor,
};

FaceUvMapping _outerUvMapping(String partType) => partType == 'piece_ceiling'
    ? const FaceUvMapping(flipV: true)
    : const FaceUvMapping();

Color _shapeColor(StructureBlock block) =>
    Color(block.color ?? IsekaiMoldColors.wallFront.toARGB32());

double _shapeFaceAspect(
  ShapeMeshTriangle triangle,
  StructureBlock block,
  ui.Image image,
) {
  final width = image.width.toDouble();
  final height = image.height.toDouble();
  final mode = normalizeImageFitMode(block.imageAdjustment.fitMode);
  if (triangle.part == 'shape_plane') {
    return block.sizeW / math.max(block.sizeH, 1e-6);
  }
  if (mode == 'tile') {
    return math.pi * block.sizeW / math.max(block.sizeH, 1e-6);
  }
  return width / height;
}

double structureFocalFor(Size size) =>
    math.max(0.88, (size.width / size.height) / math.tan(42 * math.pi / 180)) *
    size.height /
    2;

class StructureFaceHit {
  const StructureFaceHit({
    required this.block,
    required this.face,
    required this.point,
  });
  final StructureBlock block;
  final OuterFace face;
  final Offset point;
}

class Structure3DView extends StatefulWidget {
  const Structure3DView({
    super.key,
    required this.blocks,
    required this.scenes,
    required this.parts,
    required this.camera,
    required this.selectedBlockId,
    required this.onCameraChanged,
    required this.onSelectBlock,
    required this.onViewportChanged,
    this.buildMode = false,
    this.directDragEnabled = false,
    this.dragPreviewBlock,
    this.onDragSelectedStart,
    this.onDragSelectedUpdate,
    this.onDragSelectedEnd,
    this.onDragSelectedCancel,
    this.walkMode = false,
    this.walkPose,
    this.walkLookSensitivity = 1.0,
    this.onWalkPoseChanged,
    this.highlightedBlockId,
    this.highlightedFacePartType,
    this.onFaceTap,
    this.surfaceLayers = const [],
  });

  final List<StructureBlock> blocks;
  final Map<int, Scene> scenes;
  final Map<int, List<ScenePart>> parts;
  final OrbitCamera camera;
  final int? selectedBlockId;
  final ValueChanged<OrbitCamera> onCameraChanged;
  final ValueChanged<StructureBlock?> onSelectBlock;
  final ValueChanged<Size> onViewportChanged;
  final bool buildMode;
  final bool directDragEnabled;
  final StructureBlock? dragPreviewBlock;
  final VoidCallback? onDragSelectedStart;
  final ValueChanged<Vec3>? onDragSelectedUpdate;
  final VoidCallback? onDragSelectedEnd;
  final VoidCallback? onDragSelectedCancel;
  final bool walkMode;
  final ObserverPose? walkPose;
  final double walkLookSensitivity;
  final ValueChanged<ObserverPose>? onWalkPoseChanged;
  final int? highlightedBlockId;
  final String? highlightedFacePartType;
  final ValueChanged<StructureFaceHit>? onFaceTap;
  final List<SurfaceLayer> surfaceLayers;

  @override
  State<Structure3DView> createState() => _Structure3DViewState();
}

class _Structure3DViewState extends State<Structure3DView> {
  Map<String, ui.Image> _images = const {};
  bool _loadingImages = false;
  double? _scaleStartDistance;
  Size? _reportedSize;
  Offset? _tapPoint;
  Offset? _lastFocalPoint;
  Offset? _pointerDownPoint;
  bool _draggingBlock = false;
  Vec3? _dragStartHit;
  Vec3? _dragStartPosition;
  double? _dragPlaneY;
  ObserverPose? _walkStartPose;
  Offset? _walkStartFocalPoint;

  @override
  void initState() {
    super.initState();
    _loadImages(_imagePaths());
  }

  @override
  void didUpdateWidget(covariant Structure3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_imagePaths().join('\n') != _images.keys.join('\n')) {
      _loadImages(_imagePaths());
    }
    if (!widget.buildMode || !widget.directDragEnabled) {
      _resetDrag();
    }
  }

  void _resetDrag() {
    _draggingBlock = false;
    _dragStartHit = null;
    _dragStartPosition = null;
    _dragPlaneY = null;
  }

  @override
  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
    super.dispose();
  }

  Set<String> _imagePaths() {
    final paths = <String>{};
    for (final block in widget.blocks) {
      final blockPath = block.imagePath?.trim();
      if (blockPath != null && blockPath.isNotEmpty) paths.add(blockPath);
      if (block.sceneId == null) continue;
      for (final part in widget.parts[block.sceneId] ?? const <ScenePart>[]) {
        if (!part.partType.startsWith('piece_')) continue;
        final path = part.imagePath?.trim();
        if (path != null && path.isNotEmpty) paths.add(path);
      }
    }
    for (final layer in widget.surfaceLayers) {
      final path = layer.imagePath?.trim();
      if (path != null && path.isNotEmpty) paths.add(path);
    }
    return paths;
  }

  Future<void> _loadImages(Set<String> paths) async {
    if (paths.isEmpty) {
      if (_loadingImages) setState(() => _loadingImages = false);
      return;
    }
    if (!_loadingImages) setState(() => _loadingImages = true);
    final loaded = <String, ui.Image>{};
    for (final path in paths) {
      try {
        final file = File(path);
        if (!file.existsSync()) continue;
        final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
        loaded[path] = (await codec.getNextFrame()).image;
      } catch (_) {
        continue;
      }
    }
    if (!mounted) {
      for (final image in loaded.values) {
        image.dispose();
      }
      return;
    }
    final old = _images;
    setState(() {
      _images = loaded;
      _loadingImages = false;
    });
    for (final image in old.values) {
      image.dispose();
    }
  }

  WalkCamera? get _walkCamera => widget.walkMode && widget.walkPose != null
      ? WalkCamera(pose: widget.walkPose!)
      : null;

  ViewCamera get _activeCamera => _walkCamera ?? widget.camera;

  List<StructureBlock> _blocksWithPreview() {
    final preview = widget.dragPreviewBlock;
    if (preview == null || preview.id == null) return widget.blocks;
    return [
      for (final block in widget.blocks)
        if (block.id == preview.id) preview else block,
    ];
  }

  StructureBlock? _selectedBlock(List<StructureBlock> blocks) {
    final id = widget.selectedBlockId;
    if (id == null) return null;
    for (final block in blocks) {
      if (block.id == id) return block;
    }
    return null;
  }

  List<OuterFace> _faces(List<StructureBlock> blocks, Size size) {
    final camera = _activeCamera;
    Offset? project(Vec3 p) => camera.project(p, size, structureFocalFor(size));
    return sortFacesByDepth(
      blocks
          .expand(boxOuterFaces)
          .where(
            (face) =>
                face.partType != 'piece_floor' &&
                isFaceFrontFacing(face.normal, face.center, camera.position) &&
                project(face.center) != null,
          ),
      camera.position,
    );
  }

  void _change(OrbitCamera camera) => widget.onCameraChanged(camera);

  Vec3? _screenToPlane(Offset point, Size size, double planeY) {
    final camera = widget.camera;
    final focal = structureFocalFor(size);
    final vx = (point.dx - size.width / 2) / focal;
    final vy = (size.height / 2 - point.dy) / focal;
    final direction = (camera.right * vx + camera.up * vy + camera.forward)
        .normalized();
    if (direction.y.abs() < 1e-5) return null;
    final t = (planeY - camera.position.y) / direction.y;
    if (!t.isFinite || t <= 0) return null;
    return camera.position + direction * t;
  }

  void _handleTap(List<StructureBlock> blocks, Offset point, Size size) {
    final focal = structureFocalFor(size);
    final camera = _activeCamera;
    if (widget.buildMode && widget.selectedBlockId != null) {
      final selected = _selectedBlock(blocks);
      if (selected != null) {
        final face = faceHitTest(selected, point, camera, size, focal);
        if (face != null) {
          widget.onFaceTap?.call(
            StructureFaceHit(block: selected, face: face, point: point),
          );
          return;
        }
      }
    }
    Offset? project(Vec3 p) => camera.project(p, size, focal);
    final faces = _faces(blocks, size);
    for (final face in faces.reversed) {
      if (faceContainsScreenPoint(face, point, project)) {
        widget.onSelectBlock(face.block);
        return;
      }
    }
    final shapes = sortShapeBlocksByDepth(
      blocks.where((block) => block.shape != 'box'),
      camera.position,
    );
    for (final block in shapes.reversed) {
      final mesh = shapeMeshFor(block);
      for (final triangle in mesh.triangles) {
        if (!shapeTriangleFrontFacing(triangle, camera.position)) {
          continue;
        }
        if (shapeTriangleContainsScreenPoint(triangle, point, project)) {
          widget.onSelectBlock(block);
          return;
        }
      }
    }
    widget.onSelectBlock(null);
  }

  ({StructureBlock block, Offset point})? _selectedLabel(
    List<StructureBlock> blocks,
    Size size,
  ) {
    if (widget.walkMode) return null;
    final block = _selectedBlock(blocks);
    if (block == null) return null;
    final point = _activeCamera.project(
      Vec3(block.posX, block.posY + block.sizeH, block.posZ),
      size,
      structureFocalFor(size),
    );
    if (point == null) return null;
    return (block: block, point: point);
  }

  String _blockTitle(StructureBlock block) {
    final scene = block.sceneId == null ? null : widget.scenes[block.sceneId];
    if (block.sceneId != null && scene == null) {
      return '[Ambiente não encontrado]';
    }
    return block.label ?? scene?.name ?? 'Andar';
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size != _reportedSize) {
          _reportedSize = size;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onViewportChanged(size);
          });
        }
        final blocks = _blocksWithPreview();
        final label = _selectedLabel(blocks, size);
        return Listener(
          onPointerDown: (event) {
            _pointerDownPoint ??= event.localPosition;
          },
          onPointerUp: (_) => _pointerDownPoint = null,
          onPointerCancel: (_) => _pointerDownPoint = null,
          child: GestureDetector(
            key: const Key('structure_3d_view'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _tapPoint = details.localPosition,
            onTap: () {
              final point = _tapPoint;
              _tapPoint = null;
              if (point != null) _handleTap(blocks, point, size);
            },
            onScaleStart: (details) {
              if (widget.walkMode && widget.walkPose != null) {
                _walkStartPose = widget.walkPose;
                _walkStartFocalPoint = details.focalPoint;
                return;
              }
              if (details.pointerCount <= 1 &&
                  widget.buildMode &&
                  widget.directDragEnabled) {
                final selected = _selectedBlock(blocks);
                if (selected != null) {
                  final point = _pointerDownPoint ?? details.localFocalPoint;
                  final hit = faceHitTest(
                    selected,
                    point,
                    widget.camera,
                    size,
                    structureFocalFor(size),
                  );
                  if (hit != null) {
                    final planeY = selected.posY + selected.sizeH / 2;
                    final hitWorld = _screenToPlane(point, size, planeY);
                    if (hitWorld != null) {
                      _draggingBlock = true;
                      _dragStartHit = hitWorld;
                      _dragStartPosition = Vec3(
                        selected.posX,
                        selected.posY,
                        selected.posZ,
                      );
                      _dragPlaneY = planeY;
                      _scaleStartDistance = null;
                      _lastFocalPoint = null;
                      widget.onDragSelectedStart?.call();
                      return;
                    }
                  }
                }
              }
              final camera = widget.camera;
              _scaleStartDistance = camera.distance;
              _lastFocalPoint = details.focalPoint;
            },
            onScaleUpdate: (details) {
              if (_draggingBlock) {
                if (details.pointerCount > 1) {
                  _resetDrag();
                  widget.onDragSelectedCancel?.call();
                  _scaleStartDistance = widget.camera.distance;
                  _lastFocalPoint = details.localFocalPoint;
                  return;
                }
                final startHit = _dragStartHit;
                final startPosition = _dragStartPosition;
                final planeY = _dragPlaneY;
                if (startHit == null ||
                    startPosition == null ||
                    planeY == null) {
                  return;
                }
                final hit = _screenToPlane(
                  details.localFocalPoint,
                  size,
                  planeY,
                );
                if (hit == null) return;
                final delta = hit - startHit;
                widget.onDragSelectedUpdate?.call(
                  Vec3(
                    startPosition.x + delta.x,
                    startPosition.y,
                    startPosition.z + delta.z,
                  ),
                );
                return;
              }
              if (widget.walkMode && widget.walkPose != null) {
                final start = _walkStartPose ?? widget.walkPose!;
                final focalStart = _walkStartFocalPoint ?? details.focalPoint;
                final delta = details.focalPoint - focalStart;
                widget.onWalkPoseChanged?.call(
                  start.copyWith(
                    yaw:
                        start.yaw +
                        delta.dx *
                            walkLookYawSpeed *
                            widget.walkLookSensitivity,
                    pitch:
                        (start.pitch -
                                delta.dy *
                                    walkLookPitchSpeed *
                                    widget.walkLookSensitivity)
                            .clamp(walkMinPitch, walkMaxPitch)
                            .toDouble(),
                  ),
                );
                return;
              }
              final camera = widget.camera;
              final previous = _lastFocalPoint ?? details.focalPoint;
              final delta = details.focalPoint - previous;
              _lastFocalPoint = details.focalPoint;
              final start = _scaleStartDistance ?? camera.distance;
              final scale = details.scale <= 0 ? 1.0 : details.scale;
              _change(
                camera.copyWith(
                  yaw: camera.yaw + delta.dx * 0.35,
                  pitch: camera.pitch - delta.dy * 0.25,
                  distance: start / scale,
                ),
              );
            },
            onScaleEnd: (_) {
              if (_draggingBlock) {
                _resetDrag();
                widget.onDragSelectedEnd?.call();
                return;
              }
              _scaleStartDistance = null;
              _lastFocalPoint = null;
              _walkStartPose = null;
              _walkStartFocalPoint = null;
              _pointerDownPoint = null;
            },
            child: CustomPaint(
              painter: _StructurePainter(
                blocks: blocks,
                scenes: widget.scenes,
                parts: widget.parts,
                camera: _activeCamera,
                walkCamera: _walkCamera,
                focal: structureFocalFor(size),
                images: _images,
                surfaceLayers: widget.surfaceLayers,
                selectedBlockId: widget.selectedBlockId,
                highlightedBlockId: widget.highlightedBlockId,
                highlightedFacePartType: widget.highlightedFacePartType,
              ),
              child: Stack(
                children: [
                  const Positioned.fill(child: SizedBox.expand()),
                  if (widget.blocks.isEmpty)
                    const Center(
                      child: Text(
                        '[ Sem andares para mostrar ]',
                        key: Key('structure_empty_hint'),
                        style: TextStyle(color: IsekaiColors.textMuted),
                      ),
                    ),
                  if (_loadingImages)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: IgnorePointer(
                        child: SizedBox(
                          height: 2,
                          child: LinearProgressIndicator(
                            key: const Key('structure_images_loading'),
                            minHeight: 2,
                            backgroundColor: Colors.transparent,
                            color: IsekaiColors.gold.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                  if (label != null)
                    Positioned(
                      left: label.point.dx,
                      top: label.point.dy - 30,
                      child: IgnorePointer(
                        key: const Key('structure_selected_label'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _blockTitle(label.block),
                            style: const TextStyle(
                              fontFamily: isekaiSerif,
                              fontSize: 12,
                              color: IsekaiColors.goldSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StructurePainter extends CustomPainter {
  _StructurePainter({
    required this.blocks,
    required this.scenes,
    required this.parts,
    required this.camera,
    required this.walkCamera,
    required this.focal,
    required this.images,
    required this.surfaceLayers,
    required this.selectedBlockId,
    this.highlightedBlockId,
    this.highlightedFacePartType,
  });

  final List<StructureBlock> blocks;
  final Map<int, Scene> scenes;
  final Map<int, List<ScenePart>> parts;
  final ViewCamera camera;
  final WalkCamera? walkCamera;
  final double focal;
  final Map<String, ui.Image> images;
  final List<SurfaceLayer> surfaceLayers;
  final int? selectedBlockId;
  final int? highlightedBlockId;
  final String? highlightedFacePartType;

  Offset? project(Vec3 point, Size size) => camera.project(point, size, focal);

  List<SurfaceLayer> _layersFor(String targetType, int? targetId) {
    if (targetId == null) return const [];
    final result =
        surfaceLayers
            .where(
              (layer) =>
                  layer.visible &&
                  layer.targetType == targetType &&
                  layer.targetId == targetId &&
                  (layer.imagePath ?? '').trim().isNotEmpty,
            )
            .toList()
          ..sort((a, b) => a.zOrder.compareTo(b.zOrder));
    return result;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (walkCamera != null) {
      _walkBackground(canvas, size, walkCamera!);
    } else {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = IsekaiColors.background,
      );
      _ground(canvas, size);
    }
    _blockShadows(canvas, size);
    final items = orderStructurePrimitives(
      blocks: blocks,
      camera: camera,
      project: (point) => project(point, size),
    );
    var index = 0;
    while (index < items.length) {
      final item = items[index];
      if (item.face != null) {
        _face(canvas, size, item.face!);
        index++;
        continue;
      }
      final block = item.block;
      final triangles = <ShapeMeshTriangle>[];
      while (index < items.length &&
          items[index].triangle != null &&
          identical(items[index].block, block)) {
        triangles.add(items[index].triangle!);
        index++;
      }
      _shape(canvas, size, block, ShapeMesh(triangles));
    }
    _doorMarkers(canvas, size);
  }

  void _doorMarkers(Canvas canvas, Size size) {
    for (final block in blocks) {
      if (block.sceneId == null) continue;
      final portal = doorPortalFor(block);
      if (portal == null) continue;
      final toCamera = camera.position - portal.center;
      if (toCamera.dot(portal.normal) <= 0.05) continue;
      final faceWidth = switch (portal.face) {
        BlockFace.north || BlockFace.south => block.sizeW,
        BlockFace.east || BlockFace.west => block.sizeD,
        _ => 0.0,
      };
      if (faceWidth <= 0) continue;
      final markerWidth = math.min(1.2, math.max(0.3, faceWidth * 0.5));
      final markerHeight = math.min(2.1, math.max(0.4, block.sizeH * 0.72));
      final tangentLocal = switch (portal.face) {
        BlockFace.north || BlockFace.south => const Vec3(1, 0, 0),
        BlockFace.east || BlockFace.west => const Vec3(0, 0, 1),
        _ => const Vec3(1, 0, 0),
      };
      final tangent = rotateY(tangentLocal, block.rotY).normalized();
      final base =
          Vec3(portal.center.x, block.posY + 0.02, portal.center.z) +
          portal.normal * 0.012;
      final half = tangent * (markerWidth / 2);
      final top = Vec3(base.x, block.posY + markerHeight, base.z);
      final points = <Offset>[];
      for (final point in [base - half, base + half, top + half, top - half]) {
        final projected = project(point, size);
        if (projected == null) break;
        points.add(projected);
      }
      if (points.length != 4) continue;
      final path = Path()
        ..moveTo(points[0].dx, points[0].dy)
        ..lineTo(points[1].dx, points[1].dy)
        ..lineTo(points[2].dx, points[2].dy)
        ..lineTo(points[3].dx, points[3].dy)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = IsekaiColors.gold.withValues(alpha: 0.16),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = IsekaiColors.gold.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void _walkBackground(Canvas canvas, Size size, WalkCamera camera) {
    final horizon = (size.height / 2 + math.tan(camera.pitchRad) * focal)
        .clamp(-size.height * 4, size.height * 5)
        .toDouble();
    final skyBottom = horizon.clamp(0.0, size.height).toDouble();
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [IsekaiColors.background, Color(0xFF2B2350)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    final groundTop = horizon.clamp(0.0, size.height).toDouble();
    if (groundTop < size.height) {
      canvas.drawRect(
        Rect.fromLTRB(0, groundTop, size.width, size.height),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF101322), Color(0xFF07090F)],
          ).createShader(Rect.fromLTRB(0, groundTop, size.width, size.height)),
      );
    }
    final lines = buildGroundGrid(camera.pose);
    final linePaint = Paint();
    for (final line in lines) {
      final segment = _clipProjectLine(line.a, line.b, size, camera);
      if (segment == null) continue;
      final midX = (line.a.x + line.b.x) / 2;
      final midZ = (line.a.z + line.b.z) / 2;
      final dx = midX - camera.pose.x;
      final dz = midZ - camera.pose.z;
      final distance = math.sqrt(dx * dx + dz * dz);
      final fade = (1 - distance / walkDefaultGridRadius)
          .clamp(0.0, 1.0)
          .toDouble();
      if (fade <= 0) continue;
      final base = line.major ? 0.34 : 0.16;
      linePaint
        ..color = IsekaiColors.cyan.withValues(alpha: base * fade)
        ..strokeWidth = line.major ? 1.4 : 1.0;
      canvas.drawLine(segment.a, segment.b, linePaint);
    }
    if (skyBottom > 0) {
      canvas.drawLine(
        Offset(0, skyBottom),
        Offset(size.width, skyBottom),
        Paint()
          ..color = IsekaiColors.cyanDim.withValues(alpha: 0.22)
          ..strokeWidth = 1,
      );
    }
  }

  ({Offset a, Offset b})? _clipProjectLine(
    Vec3 a,
    Vec3 b,
    Size size,
    WalkCamera camera,
  ) {
    var va = camera.viewPoint(a);
    var vb = camera.viewPoint(b);
    if (va.z < camera.near && vb.z < camera.near) return null;
    if (va.z < camera.near) {
      final t = (camera.near - va.z) / (vb.z - va.z);
      va = va + (vb - va) * t;
    } else if (vb.z < camera.near) {
      final t = (camera.near - vb.z) / (va.z - vb.z);
      vb = vb + (va - vb) * t;
    }
    Offset project(Vec3 view) => Offset(
      size.width / 2 + view.x / view.z * focal,
      size.height / 2 - view.y / view.z * focal,
    );
    return (a: project(va), b: project(vb));
  }

  void _blockShadows(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;
    for (final block in blocks) {
      final rx = math.max(block.sizeW / 2, 0.15);
      final rz = math.max(block.sizeD / 2, 0.15);
      final points = <Offset>[];
      for (var i = 0; i < _shapeShadowSamples; i++) {
        final angle = i * math.pi * 2 / _shapeShadowSamples;
        final local = Vec3(rx * math.cos(angle), 0, rz * math.sin(angle));
        final point =
            rotateY(local, block.rotY) +
            Vec3(block.posX, block.posY + 0.01, block.posZ);
        final projected = project(point, size);
        if (projected == null) break;
        points.add(projected);
      }
      if (points.length == _shapeShadowSamples) {
        canvas.drawPath(Path()..addPolygon(points, true), paint);
      }
    }
  }

  void _ground(Canvas canvas, Size size) {
    final bounds = boundsForBlocks(blocks);
    final y = bounds.min.y - 0.04;
    final minX = bounds.min.x.floor() - 2.0;
    final maxX = bounds.max.x.ceil() + 2.0;
    final minZ = bounds.min.z.floor() - 2.0;
    final maxZ = bounds.max.z.ceil() + 2.0;
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    final corners = [
      Vec3(bounds.min.x, y, bounds.min.z),
      Vec3(bounds.max.x, y, bounds.min.z),
      Vec3(bounds.max.x, y, bounds.max.z),
      Vec3(bounds.min.x, y, bounds.max.z),
    ].map((p) => project(p, size));
    final points = <Offset>[];
    for (final corner in corners) {
      if (corner == null) return;
      points.add(corner);
    }
    canvas.drawPath(Path()..addPolygon(points, true), shadow);
    final grid = Paint()
      ..color = IsekaiColors.cyanDim
      ..strokeWidth = 1;
    for (var x = minX; x <= maxX; x++) {
      final a = project(Vec3(x, y, minZ), size);
      final b = project(Vec3(x, y, maxZ), size);
      if (a != null && b != null) canvas.drawLine(a, b, grid);
    }
    for (var z = minZ; z <= maxZ; z++) {
      final a = project(Vec3(minX, y, z), size);
      final b = project(Vec3(maxX, y, z), size);
      if (a != null && b != null) canvas.drawLine(a, b, grid);
    }
  }

  ScenePart? _partFor(OuterFace face) {
    final sceneId = face.block.sceneId;
    if (sceneId == null) return null;
    for (final part in parts[sceneId] ?? const <ScenePart>[]) {
      if (part.partType != face.partType) continue;
      if ((part.imagePath ?? '').trim().isEmpty && part.targetSceneId == null) {
        continue;
      }
      return part;
    }
    return null;
  }

  void _shape(Canvas canvas, Size size, StructureBlock block, ShapeMesh mesh) {
    final imagePath = block.imagePath?.trim() ?? '';
    final image = imagePath.isEmpty ? null : images[imagePath];
    final positions = <Offset>[];
    final uvs = <Offset>[];
    final indices = <int>[];
    final polygons = <List<Offset>>[];
    final shades = <double>[];
    for (final triangle in mesh.triangles) {
      final a = project(triangle.a.position, size);
      final b = project(triangle.b.position, size);
      final c = project(triangle.c.position, size);
      if (a == null || b == null || c == null) continue;
      final base = positions.length;
      positions.addAll([a, b, c]);
      indices.addAll([base, base + 1, base + 2]);
      if (image != null) {
        for (final vertex in [triangle.a, triangle.b, triangle.c]) {
          uvs.add(
            adjustedVertexUvPixels(
              FaceVertex3(x: 0, y: 0, z: 0, u: vertex.uv.dx, v: vertex.uv.dy),
              faceAspectWOverH: _shapeFaceAspect(triangle, block, image),
              imageWidth: image.width.toDouble(),
              imageHeight: image.height.toDouble(),
              adjustment: block.imageAdjustment,
            ),
          );
        }
      }
      polygons.add([a, b, c]);
      shades.add(_shapeShade[triangle.part] ?? 0.1);
    }
    if (positions.isEmpty) return;

    if (image != null) {
      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: uvs,
        indices: indices,
      );
      final tileMode = imageUvTileMode(block.imageAdjustment.fitMode);
      canvas.drawVertices(
        vertices,
        ui.BlendMode.srcOver,
        Paint()
          ..shader = ui.ImageShader(
            image,
            tileMode,
            tileMode,
            Matrix4.identity().storage,
            filterQuality: ui.FilterQuality.medium,
          ),
      );
      vertices.dispose();
    } else {
      final fill = Paint()..color = _shapeColor(block);
      for (final polygon in polygons) {
        canvas.drawPath(Path()..addPolygon(polygon, true), fill);
      }
    }

    for (final layer in _layersFor('structure_block', block.id)) {
      final layerImage = images[(layer.imagePath ?? '').trim()];
      if (layerImage == null) continue;
      final layerUvs = <Offset>[];
      for (final triangle in mesh.triangles) {
        final a = project(triangle.a.position, size);
        final b = project(triangle.b.position, size);
        final c = project(triangle.c.position, size);
        if (a == null || b == null || c == null) continue;
        for (final vertex in [triangle.a, triangle.b, triangle.c]) {
          layerUvs.add(
            adjustedVertexUvPixels(
              FaceVertex3(x: 0, y: 0, z: 0, u: vertex.uv.dx, v: vertex.uv.dy),
              faceAspectWOverH: _shapeFaceAspect(triangle, block, layerImage),
              imageWidth: layerImage.width.toDouble(),
              imageHeight: layerImage.height.toDouble(),
              adjustment: layer.adjustment,
            ),
          );
        }
      }
      if (layerUvs.isEmpty) continue;
      final layerVertices = ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: layerUvs,
        indices: indices,
      );
      final tileMode = imageUvTileMode(layer.adjustment.fitMode);
      canvas.drawVertices(
        layerVertices,
        ui.BlendMode.srcOver,
        Paint()
          ..color = Colors.white.withValues(alpha: layer.opacity)
          ..shader = ui.ImageShader(
            layerImage,
            tileMode,
            tileMode,
            Matrix4.identity().storage,
            filterQuality: ui.FilterQuality.medium,
          ),
      );
      layerVertices.dispose();
    }

    final selected = block.id != null && block.id == selectedBlockId;
    final edge = Paint()
      ..color = selected
          ? IsekaiColors.cyan
          : Color.lerp(_shapeColor(block), IsekaiColors.background, 0.45)!
      ..strokeWidth = selected ? 2.5 : 0.8
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < polygons.length; i++) {
      final path = Path()..addPolygon(polygons[i], true);
      final shade = shades[i];
      if (shade > 0) {
        canvas.drawPath(
          path,
          Paint()..color = const Color(0xFF000000).withValues(alpha: shade),
        );
      }
      canvas.drawPath(path, edge);
    }
  }

  void _face(Canvas canvas, Size size, OuterFace face) {
    final part = _partFor(face);
    final scene = face.block.sceneId == null
        ? null
        : scenes[face.block.sceneId];
    final orphan = face.block.sceneId != null && scene == null;
    final image = part == null ? null : images[(part.imagePath ?? '').trim()];
    if (image != null) {
      _textured(canvas, size, face, part!, image);
    } else {
      _solid(canvas, size, face, orphan: orphan);
    }
    if (part?.id != null) {
      final partLayers = _layersFor('scene_part', part!.id);
      if (partLayers.isNotEmpty) {
        _faceLayers(canvas, size, face, partLayers);
        _facePath(canvas, size, face, _edgePaint(face, orphan: orphan));
      }
    }
    final isHighlighted =
        highlightedBlockId != null &&
        face.block.id == highlightedBlockId &&
        face.partType == highlightedFacePartType;
    if (isHighlighted) {
      final points = <Offset>[];
      for (final corner in face.corners) {
        final p = project(corner, size);
        if (p == null) {
          points.clear();
          break;
        }
        points.add(p);
      }
      if (points.length == 4) {
        final path = Path()..addPolygon(points, true);
        canvas.drawPath(
          path,
          Paint()..color = IsekaiColors.cyan.withValues(alpha: 0.22),
        );
        canvas.drawPath(
          path,
          Paint()
            ..color = IsekaiColors.cyan.withValues(alpha: 0.95)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2,
        );
      }
    }
    if (part?.targetSceneId != null) {
      final center = project(face.center, size);
      if (center != null) {
        canvas.drawCircle(
          center,
          5,
          Paint()
            ..color = IsekaiColors.gold
            ..style = PaintingStyle.fill,
        );
      }
    }
  }

  void _faceLayers(
    Canvas canvas,
    Size size,
    OuterFace face,
    List<SurfaceLayer> layers,
  ) {
    final mapping = _outerUvMapping(face.partType);
    for (final layer in layers) {
      final layerImage = images[(layer.imagePath ?? '').trim()];
      if (layerImage == null) continue;
      final adjustment = layer.adjustment;
      final uvRect = fitImageUvRect(
        faceAspectWOverH: face.width / face.height,
        imageWidth: layerImage.width.toDouble(),
        imageHeight: layerImage.height.toDouble(),
        fitMode: adjustment.fitMode,
      );
      final origin = camera.viewPoint(face.origin);
      final du = camera.viewDirection(face.du);
      final dv = camera.viewDirection(face.dv);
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
        nx: _outerSubdivisions,
        ny: _outerSubdivisions,
        uvRect: uvRect,
      );
      final clipped = clipTrianglesNearPlane(mesh, camera.near);
      final positions = <Offset>[];
      final uvs = <Offset>[];
      final indices = <int>[];
      for (final tri in clipped) {
        for (final vertex in [tri.a, tri.b, tri.c]) {
          positions.add(
            Offset(
              size.width / 2 + vertex.x / vertex.z * focal,
              size.height / 2 - vertex.y / vertex.z * focal,
            ),
          );
          uvs.add(
            adjustedVertexUvPixels(
              vertex,
              faceAspectWOverH: face.width / face.height,
              imageWidth: layerImage.width.toDouble(),
              imageHeight: layerImage.height.toDouble(),
              mapping: mapping,
              adjustment: adjustment,
            ),
          );
        }
        final base = positions.length - 3;
        indices.addAll([base, base + 1, base + 2]);
      }
      if (positions.isEmpty) continue;
      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: uvs,
        indices: indices,
      );
      final tileMode = imageUvTileMode(adjustment.fitMode);
      canvas.drawVertices(
        vertices,
        ui.BlendMode.srcOver,
        Paint()
          ..color = Colors.white.withValues(alpha: layer.opacity)
          ..shader = ui.ImageShader(
            layerImage,
            tileMode,
            tileMode,
            Matrix4.identity().storage,
            filterQuality: ui.FilterQuality.medium,
          ),
      );
      vertices.dispose();
    }
  }

  void _textured(
    Canvas canvas,
    Size size,
    OuterFace face,
    ScenePart part,
    ui.Image image,
  ) {
    final adjustment = part.imageAdjustment;
    final uvRect = fitImageUvRect(
      faceAspectWOverH: face.width / face.height,
      imageWidth: image.width.toDouble(),
      imageHeight: image.height.toDouble(),
      fitMode: adjustment.fitMode,
    );
    final origin = camera.viewPoint(face.origin);
    final du = camera.viewDirection(face.du);
    final dv = camera.viewDirection(face.dv);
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
      nx: _outerSubdivisions,
      ny: _outerSubdivisions,
      uvRect: uvRect,
    );
    final clipped = clipTrianglesNearPlane(mesh, camera.near);
    final positions = <Offset>[];
    final uvs = <Offset>[];
    final indices = <int>[];
    final mapping = _outerUvMapping(face.partType);
    for (final tri in clipped) {
      for (final vertex in [tri.a, tri.b, tri.c]) {
        positions.add(
          Offset(
            size.width / 2 + vertex.x / vertex.z * focal,
            size.height / 2 - vertex.y / vertex.z * focal,
          ),
        );
        uvs.add(
          adjustedVertexUvPixels(
            vertex,
            faceAspectWOverH: face.width / face.height,
            imageWidth: image.width.toDouble(),
            imageHeight: image.height.toDouble(),
            mapping: mapping,
            adjustment: adjustment,
          ),
        );
      }
      final base = positions.length - 3;
      indices.addAll([base, base + 1, base + 2]);
    }
    if (positions.isNotEmpty) {
      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: uvs,
        indices: indices,
      );
      final tileMode = imageUvTileMode(adjustment.fitMode);
      canvas.drawVertices(
        vertices,
        ui.BlendMode.srcOver,
        Paint()
          ..shader = ui.ImageShader(
            image,
            tileMode,
            tileMode,
            Matrix4.identity().storage,
            filterQuality: ui.FilterQuality.medium,
          ),
      );
      vertices.dispose();
      final shade = (_outerShade[face.partType] ?? 0.1).clamp(0.0, 0.3);
      final overlay = Paint()
        ..color = const Color(0xFF000000).withValues(alpha: shade);
      for (var i = 0; i < positions.length; i += 3) {
        canvas.drawPath(
          Path()..addPolygon(positions.sublist(i, i + 3), true),
          overlay,
        );
      }
    }
    final border = _edgePaint(face);
    _facePath(canvas, size, face, border);
  }

  void _solid(
    Canvas canvas,
    Size size,
    OuterFace face, {
    required bool orphan,
  }) {
    _facePath(
      canvas,
      size,
      face,
      Paint()
        ..color = orphan ? Colors.grey.shade600 : _moldColor(face.partType),
    );
    final edge = _edgePaint(face, orphan: orphan)..style = PaintingStyle.stroke;
    if (orphan) {
      _dashedFacePath(canvas, size, face, edge);
    } else {
      _facePath(canvas, size, face, edge);
    }
  }

  void _dashedFacePath(Canvas canvas, Size size, OuterFace face, Paint paint) {
    final path = Path();
    final points = <Offset>[];
    for (final corner in face.corners) {
      final p = project(corner, size);
      if (p == null) return;
      points.add(p);
    }
    path.addPolygon(points, true);
    for (final metric in path.computeMetrics()) {
      var start = 0.0;
      while (start < metric.length) {
        final end = math.min(start + 7, metric.length);
        canvas.drawPath(metric.extractPath(start, end), paint);
        start += 11;
      }
    }
  }

  Paint _edgePaint(OuterFace face, {bool orphan = false}) {
    final selected = face.block.id != null && face.block.id == selectedBlockId;
    return Paint()
      ..color = selected
          ? IsekaiColors.cyan
          : orphan
          ? Colors.grey.shade400
          : Color.lerp(
              _moldColor(face.partType),
              IsekaiColors.background,
              0.45,
            )!
      ..strokeWidth = selected ? 3.5 : 1.2
      ..style = PaintingStyle.stroke;
  }

  void _facePath(Canvas canvas, Size size, OuterFace face, Paint paint) {
    final points = <Offset>[];
    for (final corner in face.corners) {
      final p = project(corner, size);
      if (p == null) return;
      points.add(p);
    }
    canvas.drawPath(Path()..addPolygon(points, true), paint);
  }

  @override
  bool shouldRepaint(covariant _StructurePainter old) =>
      old.blocks != blocks ||
      old.scenes != scenes ||
      old.parts != parts ||
      old.camera != camera ||
      old.walkCamera != walkCamera ||
      old.focal != focal ||
      old.images != images ||
      old.surfaceLayers != surfaceLayers ||
      old.selectedBlockId != selectedBlockId ||
      old.highlightedBlockId != highlightedBlockId ||
      old.highlightedFacePartType != highlightedFacePartType;
}
