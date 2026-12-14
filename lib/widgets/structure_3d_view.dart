import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/face_texture.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure_block.dart';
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

Color _moldColor(String partType) => switch (partType) {
      'piece_wall_front' => IsekaiMoldColors.wallFront,
      'piece_wall_right' => IsekaiMoldColors.wallRight,
      'piece_wall_back' => IsekaiMoldColors.wallBack,
      'piece_wall_left' => IsekaiMoldColors.wallLeft,
      'piece_ceiling' => IsekaiMoldColors.ceiling,
      _ => IsekaiMoldColors.floor,
    };

FaceUvMapping _outerUvMapping(String partType) =>
    partType == 'piece_ceiling'
        ? const FaceUvMapping(flipV: true)
        : const FaceUvMapping();

double structureFocalFor(Size size) =>
    math.max(0.88, (size.width / size.height) / math.tan(35 * math.pi / 180)) *
    size.height /
    2;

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
  });

  final List<StructureBlock> blocks;
  final Map<int, Scene> scenes;
  final Map<int, List<ScenePart>> parts;
  final OrbitCamera camera;
  final int? selectedBlockId;
  final ValueChanged<OrbitCamera> onCameraChanged;
  final ValueChanged<StructureBlock?> onSelectBlock;
  final ValueChanged<Size> onViewportChanged;

  @override
  State<Structure3DView> createState() => _Structure3DViewState();
}

class _Structure3DViewState extends State<Structure3DView> {
  Map<String, ui.Image> _images = const {};
  double? _scaleStartDistance;
  Size? _reportedSize;
  Offset? _tapPoint;
  Offset? _lastFocalPoint;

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
      if (block.sceneId == null) continue;
      for (final part in widget.parts[block.sceneId] ?? const <ScenePart>[]) {
        if (!part.partType.startsWith('piece_')) continue;
        final path = part.imagePath?.trim();
        if (path != null && path.isNotEmpty) paths.add(path);
      }
    }
    return paths;
  }

  Future<void> _loadImages(Set<String> paths) async {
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
    setState(() => _images = loaded);
    for (final image in old.values) {
      image.dispose();
    }
  }

  List<OuterFace> _faces(Size size) {
    Offset? project(Vec3 p) =>
        widget.camera.project(p, size, structureFocalFor(size));
    return sortFacesByDepth(
      widget.blocks
          .expand(boxOuterFaces)
          .where(
            (face) =>
                face.partType != 'piece_floor' &&
                isFaceFrontFacing(
                  face.normal,
                  face.center,
                  widget.camera.position,
                ) &&
                project(face.center) != null,
          ),
      widget.camera.position,
    );
  }

  void _change(OrbitCamera camera) => widget.onCameraChanged(camera);

  void _handleTap(Offset point, Size size) {
    Offset? project(Vec3 p) =>
        widget.camera.project(p, size, structureFocalFor(size));
    final faces = _faces(size);
    for (final face in faces.reversed) {
      if (faceContainsScreenPoint(face, point, project)) {
        widget.onSelectBlock(face.block);
        return;
      }
    }
    widget.onSelectBlock(null);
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
        return GestureDetector(
          key: const Key('structure_3d_view'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _tapPoint = details.localPosition,
          onTap: () {
            final point = _tapPoint;
            _tapPoint = null;
            if (point != null) _handleTap(point, size);
          },
          onScaleStart: (details) {
            _scaleStartDistance = widget.camera.distance;
            _lastFocalPoint = details.focalPoint;
          },
          onScaleUpdate: (details) {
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
          child: CustomPaint(
            painter: _StructurePainter(
              blocks: widget.blocks,
              scenes: widget.scenes,
              parts: widget.parts,
              camera: widget.camera,
              focal: structureFocalFor(size),
              images: _images,
              selectedBlockId: widget.selectedBlockId,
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
              ],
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
    required this.focal,
    required this.images,
    required this.selectedBlockId,
  });

  final List<StructureBlock> blocks;
  final Map<int, Scene> scenes;
  final Map<int, List<ScenePart>> parts;
  final OrbitCamera camera;
  final double focal;
  final Map<String, ui.Image> images;
  final int? selectedBlockId;

  Offset? project(Vec3 point, Size size) =>
      camera.project(point, size, focal);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = IsekaiColors.background,
    );
    _ground(canvas, size);
    final faces = <OuterFace>[];
    for (final block in blocks) {
      for (final face in boxOuterFaces(block)) {
        if (face.partType == 'piece_floor') continue;
        if (!isFaceFrontFacing(face.normal, face.center, camera.position)) {
          continue;
        }
        if (project(face.center, size) == null) continue;
        faces.add(face);
      }
    }
    for (final face in sortFacesByDepth(faces, camera.position)) {
      _face(canvas, size, face);
    }
    _labels(canvas, size, faces);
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
    canvas.drawPath(
      Path()..addPolygon(points, true),
      shadow,
    );
    final grid = Paint()
      ..color = IsekaiMoldColors.planGrid.withValues(alpha: 0.45)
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
      if ((part.imagePath ?? '').trim().isEmpty &&
          part.targetSceneId == null) {
        continue;
      }
      return part;
    }
    return null;
  }

  void _face(Canvas canvas, Size size, OuterFace face) {
    final part = _partFor(face);
    final scene = face.block.sceneId == null
        ? null
        : scenes[face.block.sceneId];
    final orphan = face.block.sceneId != null && scene == null;
    final image = part == null
        ? null
        : images[(part.imagePath ?? '').trim()];
    if (image != null) {
      _textured(canvas, size, face, part!, image);
    } else {
      _solid(canvas, size, face, orphan: orphan);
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

  void _textured(Canvas canvas, Size size, OuterFace face, ScenePart part,
      ui.Image image) {
    final uvRect = ImageUvRect.cover(
      faceAspectWOverH: face.width / face.height,
      imageWidth: image.width.toDouble(),
      imageHeight: image.height.toDouble(),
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
        uvs.add(vertexUvPixels(vertex, uvRect, mapping));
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
      canvas.drawVertices(
        vertices,
        ui.BlendMode.srcOver,
        Paint()
          ..shader = ui.ImageShader(
            image,
            ui.TileMode.clamp,
            ui.TileMode.clamp,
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

  void _solid(Canvas canvas, Size size, OuterFace face,
      {required bool orphan}) {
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
          ? IsekaiColors.gold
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

  void _labels(Canvas canvas, Size size, List<OuterFace> faces) {
    final seen = <int>{};
    for (final face in faces) {
      final id = face.block.id ?? face.block.sortOrder;
      if (!seen.add(id)) continue;
      final center = project(face.center, size);
      if (center == null) continue;
      final scene = face.block.sceneId == null
          ? null
          : scenes[face.block.sceneId];
      final title = face.block.sceneId != null && scene == null
          ? '[Ambiente não encontrado]'
          : face.block.label ?? scene?.name ?? 'Andar';
      final painter = TextPainter(
        text: TextSpan(
          text: title,
          style: TextStyle(
            fontFamily: isekaiSerif,
            fontSize: 11,
            color: scene == null && face.block.sceneId != null
                ? Colors.redAccent
                : IsekaiColors.goldSoft,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, center + const Offset(12, -6));
    }
  }

  @override
  bool shouldRepaint(covariant _StructurePainter old) =>
      old.blocks != blocks ||
      old.scenes != scenes ||
      old.parts != parts ||
      old.camera != camera ||
      old.focal != focal ||
      old.images != images ||
      old.selectedBlockId != selectedBlockId;
}
