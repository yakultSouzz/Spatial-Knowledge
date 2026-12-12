import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/ground_plane.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/services/file_service.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/widgets/perspective_guides_overlay.dart';

class SceneViewer extends StatefulWidget {
  const SceneViewer({super.key, required this.scene});

  final Scene scene;

  @override
  State<SceneViewer> createState() => _SceneViewerState();
}

class _SceneViewerState extends State<SceneViewer> {
  static const double _walkPassThreshold = 0.05;
  static const double _walkBackgroundK = 0.35;
  static const double _walkStep = 0.30;
  static const double _walkFallbackDistance = 1.8;

  late Future<_SceneData> _sceneDataFuture;
  late Scene _scene;
  bool isCreatingMode = false;
  bool isBuilderMode = false;
  int _guidesMode = 0;
  List<Offset> _guideVps = const <Offset>[];
  double _horizonY = defaultGroundHorizonY;
  double? _floorY;
  bool _showFloorGrid = false;
  List<Hotspot> _hotspots = <Hotspot>[];
  int? _activeHotspotId;
  double? _gestureStartScale;
  double? _gestureStartRotation;
  bool _walking = false;
  double _walkD = 0;
  double _lookDx = 0;
  double? _walkDragStartD;
  double? _walkDragStartLook;
  Offset? _walkDragStartFocal;

  @override
  void initState() {
    super.initState();
    _scene = widget.scene;
    _floorY = widget.scene.floorY;
    _showFloorGrid = widget.scene.floorY != null;
    _sceneDataFuture = _loadSceneData();
  }

  void _cycleGuidesMode() {
    setState(() {
      _guidesMode = (_guidesMode + 1) % 4;
    });
  }

  void _onGuidesChanged(int mode, List<Offset> vps) {
    if (!mounted) {
      return;
    }
    setState(() {
      _guidesMode = mode;
      _guideVps = List<Offset>.of(vps);
      _horizonY = resolveGroundHorizonY(
        mode: mode,
        horizonY: _scene.horizonY,
        vp1Y: vps.isNotEmpty ? vps[0].dy : null,
        vp2Y: vps.length >= 2 ? vps[1].dy : null,
        vp3Y: vps.length >= 3 ? vps[2].dy : null,
      );
    });
    unawaited(_persistGuides(mode, vps));
  }

  Future<void> _toggleFloorGrid() async {
    final sceneId = _scene.id;
    final turningOn = !_showFloorGrid;
    final floorY = turningOn ? _horizonY : null;
    setState(() {
      _showFloorGrid = turningOn;
      _floorY = floorY;
      if (!turningOn) {
        _resetWalk();
      }
    });
    if (sceneId == null) {
      return;
    }
    final vps = _guideVps;
    await DatabaseHelper.instance.updateSceneGuides(
      sceneId,
      mode: _guidesMode,
      vp1X: vps.isNotEmpty ? vps[0].dx : null,
      vp1Y: vps.isNotEmpty ? vps[0].dy : null,
      vp2X: vps.length >= 2 ? vps[1].dx : null,
      vp2Y: vps.length >= 2 ? vps[1].dy : null,
      vp3X: vps.length >= 3 ? vps[2].dx : null,
      vp3Y: vps.length >= 3 ? vps[2].dy : null,
      horizonY: _horizonY,
      floorY: floorY,
    );
  }

  bool get _hasGuideHorizon => _guidesMode > 0;

  double get _principalVpX {
    if (_guideVps.isEmpty) {
      return 0.5;
    }
    if (_guidesMode >= 3 && _guideVps.length >= 3) {
      return _guideVps[2].dx;
    }
    return _guideVps.first.dx;
  }

  double get _walkVpX {
    return walkVanishingX(
      _guidesMode,
      vp1X: _guideVps.isNotEmpty ? _guideVps.first.dx : null,
    );
  }

  double get _walkMaxDistance {
    final horizon = _floorY;
    if (horizon == null) {
      return _walkFallbackDistance;
    }
    double? nearest;
    for (final hotspot in _hotspots) {
      if (!hotspot.onGround) {
        continue;
      }
      final z = groundDepth(hotspot.yCoord, horizon);
      if (z != null && (nearest == null || z < nearest)) {
        nearest = z;
      }
    }
    if (nearest == null) {
      return _walkFallbackDistance;
    }
    return (nearest - _walkPassThreshold).clamp(0.5, 6.0).toDouble();
  }

  double get _walkProgress {
    final max = _walkMaxDistance;
    if (max <= 0) {
      return 0;
    }
    return (_walkD / max).clamp(0.0, 1.0).toDouble();
  }

  double _lookLimitForD(double d) {
    final bg = backgroundWalkScale(d, _walkMaxDistance, k: _walkBackgroundK);
    return ((bg - 1) * 0.35).clamp(0.0, 0.20).toDouble();
  }

  void _toggleWalking() {
    setState(() {
      _walking = !_walking;
      _walkD = 0;
      _lookDx = 0;
      if (_walking) {
        isCreatingMode = false;
      }
    });
  }

  void _resetWalk() {
    _walking = false;
    _walkD = 0;
    _lookDx = 0;
    _walkDragStartD = null;
    _walkDragStartLook = null;
    _walkDragStartFocal = null;
  }

  void _stepWalk(int direction) {
    final next = (_walkD + direction * _walkStep)
        .clamp(0.0, _walkMaxDistance)
        .toDouble();
    final limit = _lookLimitForD(next);
    setState(() {
      _walkD = next;
      _lookDx = _lookDx.clamp(-limit, limit).toDouble();
      if (next == 0) {
        _lookDx = 0;
      }
    });
  }

  void _onWalkPanStart(DragStartDetails details) {
    _walkDragStartD = _walkD;
    _walkDragStartLook = _lookDx;
    _walkDragStartFocal = details.localPosition;
  }

  void _onWalkPanUpdate(DragUpdateDetails details, BoxConstraints constraints) {
    final startD = _walkDragStartD;
    final startLook = _walkDragStartLook;
    final startFocal = _walkDragStartFocal;
    if (startD == null || startLook == null || startFocal == null) {
      return;
    }
    if (constraints.maxHeight <= 0 || constraints.maxWidth <= 0) {
      return;
    }
    final delta = details.localPosition - startFocal;
    final nextD = (startD - delta.dy / constraints.maxHeight * _walkMaxDistance)
        .clamp(0.0, _walkMaxDistance)
        .toDouble();
    final limit = _lookLimitForD(nextD);
    final nextLook = (startLook - delta.dx / constraints.maxWidth * limit * 2)
        .clamp(-limit, limit)
        .toDouble();
    setState(() {
      _walkD = nextD;
      _lookDx = nextD == 0 ? 0 : nextLook;
    });
  }

  void _onWalkPanEnd(DragEndDetails details) {
    _walkDragStartD = null;
    _walkDragStartLook = null;
    _walkDragStartFocal = null;
  }

  ({double x, double y, double scale, bool passed}) _walkedHotspot(
    Hotspot hotspot,
  ) {
    final horizon = _floorY!;
    final vx = _walkVpX;
    final backgroundScale = backgroundWalkScale(
      _walkD,
      _walkMaxDistance,
      k: _walkBackgroundK,
    );
    if (hotspot.onGround) {
      final z = groundDepth(hotspot.yCoord, horizon);
      if (z != null) {
        final factor = walkFactor(z, _walkD, passThreshold: _walkPassThreshold);
        if (factor == null) {
          return (
            x: hotspot.xCoord,
            y: hotspot.yCoord,
            scale: hotspot.scale,
            passed: true,
          );
        }
        final point = walkedPoint(
          hotspot.xCoord,
          hotspot.yCoord,
          horizon,
          vx,
          _walkD,
          passThreshold: _walkPassThreshold,
        );
        final ground = groundScale(hotspot.yCoord, horizon, minScale: 0.5);
        return (
          x: point.$1 + _lookDx,
          y: point.$2,
          scale: hotspot.scale * (ground ?? 1.0) * factor,
          passed: false,
        );
      }
    }
    return (
      x: vx + (hotspot.xCoord - vx) * backgroundScale + _lookDx,
      y: horizon + (hotspot.yCoord - horizon) * backgroundScale,
      scale: hotspot.scale * backgroundScale,
      passed: false,
    );
  }

  Matrix4 _walkImageMatrix(BoxConstraints constraints) {
    final horizon = _floorY ?? defaultGroundHorizonY;
    final vp = Offset(
      _walkVpX * constraints.maxWidth,
      horizon * constraints.maxHeight,
    );
    final scale = backgroundWalkScale(
      _walkD,
      _walkMaxDistance,
      k: _walkBackgroundK,
    );
    final look = _lookDx * constraints.maxWidth;
    return Matrix4.identity()
      ..translateByDouble(vp.dx + look, vp.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-vp.dx, -vp.dy, 0, 1);
  }

  Widget _buildWalkingImage(String imagePath, BoxConstraints constraints) {
    final image = _buildSceneImage(imagePath);
    if (!_walking || _floorY == null) {
      return image;
    }
    return ClipRect(
      child: Transform(
        transform: _walkImageMatrix(constraints),
        alignment: Alignment.topLeft,
        child: image,
      ),
    );
  }

  Widget _buildWalkBar() {
    return SafeArea(
      top: false,
      child: Container(
        key: const Key('walk_bar'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: IsekaiColors.background.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: IsekaiColors.gold.withValues(alpha: 0.6)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Arraste para cima para avançar',
              style: TextStyle(color: IsekaiColors.textMuted, fontSize: 11),
            ),
            Row(
              children: [
                TextButton(
                  key: const Key('walk_back_button'),
                  onPressed: _walkD <= 0 ? null : () => _stepWalk(-1),
                  child: const Text('◀ Passo'),
                ),
                Expanded(
                  child: Text(
                    'Distância ${(_walkProgress * 100).round()}%',
                    key: const Key('walk_distance_label'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: IsekaiColors.goldSoft,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('walk_forward_button'),
                  onPressed: _walkD >= _walkMaxDistance
                      ? null
                      : () => _stepWalk(1),
                  child: const Text('Passo ▶'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _persistGuides(int mode, List<Offset> vps) async {
    final sceneId = _scene.id;
    if (sceneId == null) {
      return;
    }
    final horizon = vps.length >= 2
        ? (vps[0].dy + vps[1].dy) / 2
        : vps.isNotEmpty
        ? vps.first.dy
        : null;
    await DatabaseHelper.instance.updateSceneGuides(
      sceneId,
      mode: mode,
      vp1X: vps.isNotEmpty ? vps[0].dx : null,
      vp1Y: vps.isNotEmpty ? vps[0].dy : null,
      vp2X: vps.length >= 2 ? vps[1].dx : null,
      vp2Y: vps.length >= 2 ? vps[1].dy : null,
      vp3X: vps.length >= 3 ? vps[2].dx : null,
      vp3Y: vps.length >= 3 ? vps[2].dy : null,
      horizonY: horizon,
      floorY: _floorY,
    );
  }

  List<Offset> _guideVpsFromScene(Scene scene) {
    final vps = <Offset>[
      if (scene.vp1X != null && scene.vp1Y != null)
        Offset(scene.vp1X!, scene.vp1Y!),
      if (scene.vp2X != null && scene.vp2Y != null)
        Offset(scene.vp2X!, scene.vp2Y!),
      if (scene.vp3X != null && scene.vp3Y != null)
        Offset(scene.vp3X!, scene.vp3Y!),
    ];
    if (vps.length == defaultPerspectiveVps(scene.vpMode).length &&
        vps.isNotEmpty) {
      return vps;
    }
    return defaultPerspectiveVps(scene.vpMode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(_scene.name),
        actions: [
          IconButton(
            key: const Key('builder_mode_button'),
            icon: Icon(
              Icons.dashboard_customize,
              color: isBuilderMode ? IsekaiColors.gold : null,
            ),
            tooltip: isBuilderMode
                ? 'Sair do Modo Construtor'
                : 'Modo Construtor',
            onPressed: _toggleBuilderMode,
          ),
          if (isBuilderMode)
            IconButton(
              key: const Key('perspective_guides_button'),
              icon: Icon(
                Icons.grid_4x4,
                color: _guidesMode > 0 ? IsekaiColors.gold : null,
              ),
              tooltip: _guidesMode == 0
                  ? 'Guias: desligado (toque para 1 ponto)'
                  : _guidesMode == 1
                  ? 'Guias: 1 ponto (toque para 2)'
                  : _guidesMode == 2
                  ? 'Guias: 2 pontos (toque para 3)'
                  : 'Guias: 3 pontos (toque para desligar)',
              onPressed: _cycleGuidesMode,
            ),
          if (isBuilderMode)
            IconButton(
              key: const Key('floor_toggle_button'),
              icon: Icon(
                Icons.grid_on,
                color: _showFloorGrid ? IsekaiColors.gold : null,
              ),
              tooltip: _showFloorGrid
                  ? 'Chão: grade ligada'
                  : 'Chão: conferir horizonte',
              onPressed: _toggleFloorGrid,
            ),
          if (!isBuilderMode && _floorY != null)
            IconButton(
              key: const Key('walk_toggle_button'),
              icon: Icon(
                Icons.directions_walk,
                color: _walking ? IsekaiColors.gold : null,
              ),
              tooltip: _walking ? 'Sair do modo Andar' : 'Andar',
              onPressed: _toggleWalking,
            ),
          IconButton(
            key: const Key('edit_scene_button'),
            icon: const Icon(Icons.edit),
            tooltip: 'Editar cena',
            onPressed: _showEditSceneDialog,
          ),
        ],
      ),
      floatingActionButton: _walking
          ? null
          : FloatingActionButton(
              key: const Key('add_hotspot_button'),
              backgroundColor: IsekaiColors.gold,
              foregroundColor: IsekaiColors.background,
              tooltip: 'Adicionar hotspot',
              onPressed: _enableCreatingMode,
              child: const Icon(Icons.add),
            ),
      body: FutureBuilder<_SceneData>(
        future: _sceneDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Erro ao carregar a cena: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: Text('Nenhuma cena encontrada.'));
          }

          final sceneData = snapshot.data!;
          return LayoutBuilder(
            builder: (context, constraints) {
              return SizedBox(
                key: const Key('scene_interactive_viewer'),
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        key: const Key('image_tap_area'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: isCreatingMode
                            ? (details) => _handleImageTap(
                                details,
                                constraints,
                                sceneData.scene,
                              )
                            : null,
                        child: _buildWalkingImage(
                          sceneData.scene.imagePath,
                          constraints,
                        ),
                      ),
                    ),
                    if (isBuilderMode)
                      Positioned.fill(
                        child: PerspectiveGuidesOverlay(
                          mode: _guidesMode,
                          initialVps: _guideVps,
                          onChanged: _onGuidesChanged,
                        ),
                      ),
                    if (isBuilderMode && _showFloorGrid)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            key: const Key('floor_grid_overlay'),
                            painter: _FloorGridPainter(
                              horizonY: _horizonY,
                              vanishingX: _principalVpX,
                            ),
                          ),
                        ),
                      ),
                    if (_walking && !isBuilderMode)
                      Positioned.fill(
                        child: GestureDetector(
                          key: const Key('walk_gesture_area'),
                          behavior: HitTestBehavior.opaque,
                          onPanStart: _onWalkPanStart,
                          onPanUpdate: (details) =>
                              _onWalkPanUpdate(details, constraints),
                          onPanEnd: _onWalkPanEnd,
                        ),
                      ),
                    ...sceneData.hotspots.map(
                      (hotspot) => _buildHotspot(context, hotspot, constraints),
                    ),
                    if (_walking && !isBuilderMode)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: _buildWalkBar(),
                      ),
                    if (isBuilderMode && _showFloorGrid && !_hasGuideHorizon)
                      Positioned(
                        left: 12,
                        right: 12,
                        top: 12,
                        child: IgnorePointer(
                          child: Container(
                            key: const Key('floor_hint'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: IsekaiColors.background.withValues(
                                alpha: 0.85,
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: IsekaiColors.gold.withValues(alpha: 0.6),
                              ),
                            ),
                            child: const Text(
                              'Arraste os pontos de fuga para o horizonte da foto',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: IsekaiColors.goldSoft,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<_SceneData> _loadSceneData() async {
    final helper = DatabaseHelper.instance;
    final sceneId = _scene.id;
    if (sceneId == null) {
      throw StateError('A cena selecionada não possui um ID válido.');
    }
    final hotspots = await helper.getHotspotsForScene(sceneId);
    hotspots.sort((a, b) {
      final byLayer = a.zIndex.compareTo(b.zIndex);
      if (byLayer != 0) {
        return byLayer;
      }
      return (a.id ?? 0).compareTo(b.id ?? 0);
    });
    _hotspots = hotspots;
    final currentScene = await helper.getSceneById(sceneId) ?? _scene;
    _guidesMode = currentScene.vpMode;
    _guideVps = _guideVpsFromScene(currentScene);
    _floorY = currentScene.floorY;
    _showFloorGrid = currentScene.floorY != null;
    _horizonY = resolveGroundHorizonY(
      mode: _guidesMode,
      horizonY: currentScene.horizonY,
      vp1Y: currentScene.vp1Y,
      vp2Y: currentScene.vp2Y,
      vp3Y: currentScene.vp3Y,
    );
    if (_walking) {
      _walkD = _walkD.clamp(0.0, _walkMaxDistance).toDouble();
      final limit = _lookLimitForD(_walkD);
      _lookDx = _lookDx.clamp(-limit, limit).toDouble();
    }
    return _SceneData(currentScene, hotspots);
  }

  void _toggleBuilderMode() {
    setState(() {
      isBuilderMode = !isBuilderMode;
      if (isBuilderMode) {
        isCreatingMode = false;
        _resetWalk();
      }
    });
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isBuilderMode
              ? 'Modo Construtor: Arraste e pinça os objetos. O zoom da imagem está desativado'
              : 'Modo Construtor desativado',
        ),
      ),
    );
  }

  Hotspot? _hotspotById(int? hotspotId) {
    if (hotspotId == null) {
      return null;
    }
    for (final hotspot in _hotspots) {
      if (hotspot.id == hotspotId) {
        return hotspot;
      }
    }
    return null;
  }

  Hotspot _withSpatial(
    Hotspot hotspot, {
    double? xCoord,
    double? yCoord,
    double? scale,
    double? rotation,
  }) {
    return Hotspot(
      id: hotspot.id,
      sceneId: hotspot.sceneId,
      xCoord: xCoord ?? hotspot.xCoord,
      yCoord: yCoord ?? hotspot.yCoord,
      type: hotspot.type,
      label: hotspot.label,
      targetSceneId: hotspot.targetSceneId,
      customIconPath: hotspot.customIconPath,
      scale: scale ?? hotspot.scale,
      rotation: rotation ?? hotspot.rotation,
      zIndex: hotspot.zIndex,
      onGround: hotspot.onGround,
    );
  }

  void _updateHotspotLocally(Hotspot updated) {
    final index = _hotspots.indexWhere((hotspot) => hotspot.id == updated.id);
    if (index == -1) {
      return;
    }
    setState(() {
      _hotspots[index] = updated;
      _hotspots.sort((a, b) {
        final byLayer = a.zIndex.compareTo(b.zIndex);
        if (byLayer != 0) {
          return byLayer;
        }
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });
    });
  }

  void _onHotspotScaleStart(Hotspot hotspot) {
    final current = _hotspotById(hotspot.id) ?? hotspot;
    if (current.id == null) {
      return;
    }
    _activeHotspotId = current.id;
    _gestureStartScale = current.scale;
    _gestureStartRotation = current.rotation;
  }

  void _onHotspotScaleUpdate(
    ScaleUpdateDetails details,
    Hotspot hotspot,
    BoxConstraints constraints,
  ) {
    if (!isBuilderMode) {
      return;
    }
    final current = _hotspotById(hotspot.id);
    if (current == null) {
      return;
    }
    if (details.pointerCount == 1) {
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      if (width <= 0 || height <= 0) {
        return;
      }
      final nextX = (current.xCoord + details.focalPointDelta.dx / width)
          .clamp(0.0, 1.0)
          .toDouble();
      final nextY = (current.yCoord + details.focalPointDelta.dy / height)
          .clamp(0.0, 1.0)
          .toDouble();
      _updateHotspotLocally(
        _withSpatial(current, xCoord: nextX, yCoord: nextY),
      );
      return;
    }
    if (details.pointerCount == 2) {
      final baseScale = _gestureStartScale ?? current.scale;
      final baseRotation = _gestureStartRotation ?? current.rotation;
      _updateHotspotLocally(
        _withSpatial(
          current,
          scale: (baseScale * details.scale).clamp(0.1, 10.0).toDouble(),
          rotation: baseRotation + details.rotation,
        ),
      );
    }
  }

  Future<void> _onHotspotScaleEnd() async {
    final hotspotId = _activeHotspotId;
    _activeHotspotId = null;
    _gestureStartScale = null;
    _gestureStartRotation = null;
    final hotspot = _hotspotById(hotspotId);
    if (hotspot == null || hotspot.id == null) {
      return;
    }
    await DatabaseHelper.instance.updateHotspot(hotspot);
  }

  Widget _buildSceneImage(String imagePath) {
    if (imagePath.startsWith('http')) {
      return Image.network(
        imagePath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const Center(
          child: Text(
            'Imagem não encontrada',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    if (imagePath.startsWith('/')) {
      return Image.file(
        File(imagePath),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const Center(
          child: Text(
            'Imagem não encontrada',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    return Image.asset(
      imagePath,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => const Center(
        child: Text(
          'Imagem não encontrada',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  void _showEditSceneDialog() {
    final nameController = TextEditingController(text: _scene.name);
    final imagePathController = TextEditingController(text: _scene.imagePath);
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Editar Cena'),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      key: const Key('edit_scene_name_field'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome da Cena',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('edit_scene_image_field'),
                      controller: imagePathController,
                      decoration: InputDecoration(
                        labelText: 'Caminho da Imagem',
                        suffixIcon: IconButton(
                          key: const Key('pick_scene_image_button'),
                          icon: const Icon(Icons.photo_library),
                          tooltip: 'Escolher da Galeria',
                          onPressed: () async {
                            final picker = ImagePicker();
                            final picked = await picker.pickImage(
                              source: ImageSource.gallery,
                            );
                            if (picked == null) {
                              return;
                            }
                            final savedPath = await FileService()
                                .saveImagePermanently(picked.path);
                            imagePathController.text = savedPath;
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_scene_edit_button'),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final imagePath = imagePathController.text.trim();
                    if (name.isEmpty || imagePath.isEmpty) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(content: Text('Preencha nome e imagem')),
                      );
                      return;
                    }
                    final updatedScene = Scene(
                      id: _scene.id,
                      name: name,
                      imagePath: imagePath,
                      createdAt: _scene.createdAt,
                    );
                    await DatabaseHelper.instance.updateScene(updatedScene);
                    if (!dialogContext.mounted) {
                      return;
                    }
                    Navigator.of(dialogContext).pop();
                    if (!mounted) {
                      return;
                    }
                    setState(() {
                      _scene = updatedScene;
                      _sceneDataFuture = _loadSceneData();
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Cena atualizada com sucesso'),
                      ),
                    );
                  },
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      imagePathController.dispose();
    });
  }

  void _enableCreatingMode() {
    setState(() {
      isCreatingMode = true;
      isBuilderMode = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Toque na imagem para adicionar um ponto')),
    );
  }

  void _handleImageTap(
    TapDownDetails details,
    BoxConstraints constraints,
    Scene scene,
  ) {
    final sceneId = scene.id;
    if (sceneId == null) {
      return;
    }
    final x = constraints.maxWidth == 0
        ? 0.0
        : (details.localPosition.dx / constraints.maxWidth)
              .clamp(0.0, 1.0)
              .toDouble();
    final y = constraints.maxHeight == 0
        ? 0.0
        : (details.localPosition.dy / constraints.maxHeight)
              .clamp(0.0, 1.0)
              .toDouble();
    _showCreateHotspotDialog(sceneId, x, y);
  }

  String _portalTargetLabel(Scene scene) {
    return scene.type == 'environment'
        ? '${scene.name} · ambiente'
        : scene.name;
  }

  void _showCreateHotspotDialog(int sceneId, double x, double y) {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    var selectedType = 'memory';
    int? selectedTargetSceneId;
    String? selectedCustomIconPath;
    var onGround = false;
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return FutureBuilder<List<Scene>>(
              future: DatabaseHelper.instance.getAllScenes(),
              builder: (context, snapshot) {
                final allScenes = snapshot.data ?? const <Scene>[];
                final availableScenes = allScenes
                    .where(
                      (scene) =>
                          scene.id != sceneId &&
                          (scene.type == 'image' ||
                              scene.type == 'environment'),
                    )
                    .toList();
                if (selectedType == 'portal' &&
                    selectedTargetSceneId != null &&
                    !availableScenes.any(
                      (s) => s.id == selectedTargetSceneId,
                    )) {
                  selectedTargetSceneId = null;
                }
                return AlertDialog(
                  title: const Text('Novo hotspot'),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            key: const Key('new_memory_title_field'),
                            controller: titleController,
                            decoration: const InputDecoration(
                              labelText: 'Título',
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: const Key('new_hotspot_type_dropdown'),
                            initialValue: selectedType,
                            decoration: const InputDecoration(
                              labelText: 'Tipo',
                            ),
                            items: const [
                              DropdownMenuItem(
                                key: Key('memory_type_option'),
                                value: 'memory',
                                child: Text('Memória'),
                              ),
                              DropdownMenuItem(
                                key: Key('portal_type_option'),
                                value: 'portal',
                                child: Text('Portal'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              setDialogState(() => selectedType = value);
                            },
                          ),
                          if (selectedType == 'memory') ...[
                            const SizedBox(height: 12),
                            TextField(
                              key: const Key('new_memory_content_field'),
                              controller: contentController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Conteúdo Inicial',
                              ),
                            ),
                          ],
                          if (selectedType == 'portal') ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              key: const Key(
                                'new_hotspot_target_scene_dropdown',
                              ),
                              initialValue: selectedTargetSceneId,
                              decoration: const InputDecoration(
                                labelText: 'Cena de Destino',
                              ),
                              items: availableScenes
                                  .where((s) => s.id != null)
                                  .map(
                                    (s) => DropdownMenuItem<int>(
                                      value: s.id,
                                      child: Text(_portalTargetLabel(s)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                setDialogState(
                                  () => selectedTargetSceneId = value,
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 12),
                          SwitchListTile(
                            key: const Key('hotspot_on_ground_switch'),
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Pousado no chão'),
                            subtitle: const Text(
                              'Objetos pousados mudam de tamanho com a distância e ganham sombra. Objetos flutuando mantêm o tamanho.',
                            ),
                            value: onGround,
                            onChanged: (value) =>
                                setDialogState(() => onGround = value),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            key: const Key('add_hotspot_icon_button'),
                            icon: const Icon(Icons.image),
                            label: Text(
                              selectedType == 'portal'
                                  ? 'Imagem do Caminho (opcional)'
                                  : 'Adicionar Imagem (PNG)',
                            ),
                            onPressed: () async {
                              final picked = await ImagePicker().pickImage(
                                source: ImageSource.gallery,
                              );
                              if (picked == null) {
                                return;
                              }
                              final savedPath = await FileService()
                                  .saveImagePermanently(picked.path);
                              if (!dialogContext.mounted) {
                                return;
                              }
                              setDialogState(
                                () => selectedCustomIconPath = savedPath,
                              );
                            },
                          ),
                          if (selectedCustomIconPath != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              selectedCustomIconPath!,
                              key: const Key('selected_hotspot_icon_path'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      key: const Key('cancel_hotspot_button'),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Cancelar'),
                    ),
                    TextButton(
                      key: const Key('save_hotspot_button'),
                      onPressed: () {
                        if (selectedType == 'portal') {
                          if (selectedTargetSceneId == null) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text('Selecione a cena de destino'),
                              ),
                            );
                            return;
                          }
                          _createPortalHotspot(
                            dialogContext,
                            sceneId,
                            x,
                            y,
                            titleController.text.trim(),
                            selectedTargetSceneId!,
                            selectedCustomIconPath,
                            onGround,
                          );
                          return;
                        }
                        _createHotspotAndMemory(
                          dialogContext,
                          sceneId,
                          x,
                          y,
                          titleController.text.trim(),
                          contentController.text.trim(),
                          selectedCustomIconPath,
                          onGround,
                        );
                      },
                      child: const Text('Salvar'),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    ).whenComplete(() {
      titleController.dispose();
      contentController.dispose();
    });
  }

  Future<void> _createPortalHotspot(
    BuildContext dialogContext,
    int sceneId,
    double x,
    double y,
    String title,
    int targetSceneId,
    String? customIconPath,
    bool onGround,
  ) async {
    if (title.isEmpty) {
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        const SnackBar(content: Text('Informe o título do portal')),
      );
      return;
    }
    final targetScene = await DatabaseHelper.instance.getSceneById(
      targetSceneId,
    );
    if (targetScene == null) {
      if (!dialogContext.mounted) {
        return;
      }
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        const SnackBar(content: Text('Cena de destino não encontrada')),
      );
      return;
    }
    await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: x,
        yCoord: y,
        type: 'portal',
        label: title,
        targetSceneId: targetSceneId,
        customIconPath: customIconPath,
        onGround: onGround,
      ),
    );

    if (!dialogContext.mounted) {
      return;
    }
    Navigator.of(dialogContext).pop();
    if (!mounted) {
      return;
    }
    setState(() {
      isCreatingMode = false;
      _sceneDataFuture = _loadSceneData();
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Portal criado com sucesso')));
  }

  Future<void> _createHotspotAndMemory(
    BuildContext dialogContext,
    int sceneId,
    double x,
    double y,
    String title,
    String content,
    String? customIconPath,
    bool onGround,
  ) async {
    if (title.isEmpty) {
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        const SnackBar(content: Text('Informe o título da memória')),
      );
      return;
    }

    final now = DateTime.now();
    final memoryId = await DatabaseHelper.instance.insertMemory(
      Memory(
        title: title,
        contentMarkdown: jsonEncode([
          {'insert': content},
          {'insert': '\n'},
        ]),
        createdAt: now,
        updatedAt: now,
      ),
    );
    final hotspotId = await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: x,
        yCoord: y,
        type: 'memory',
        label: title,
        customIconPath: customIconPath,
        onGround: onGround,
      ),
    );
    await DatabaseHelper.instance.insertAssociation(
      Association(
        hotspotId: hotspotId,
        memoryId: memoryId,
        relationType: 'reference',
      ),
    );

    if (!dialogContext.mounted) {
      return;
    }
    Navigator.of(dialogContext).pop();
    if (!mounted) {
      return;
    }
    setState(() {
      isCreatingMode = false;
      _sceneDataFuture = _loadSceneData();
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Hotspot criado com sucesso')));
  }

  Widget _buildHotspotIcon(Hotspot hotspot, {required bool isBuilder}) {
    final isPortal = hotspot.targetSceneId != null || hotspot.type == 'portal';
    if (hotspot.customIconPath != null) {
      final customIconPath = hotspot.customIconPath!;
      final iconKey = Key(
        'hotspot_icon_${hotspot.id ?? hotspot.label.hashCode}',
      );
      final fallback = _HotspotMarker(isPortal: isPortal, pulse: isBuilder);
      if (customIconPath.startsWith('http')) {
        return Image.network(
          customIconPath,
          key: iconKey,
          width: 50,
          height: 50,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallback,
        );
      }
      if (customIconPath.startsWith('/')) {
        return Image.file(
          File(customIconPath),
          key: iconKey,
          width: 50,
          height: 50,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallback,
        );
      }
      return Image.asset(
        customIconPath,
        key: iconKey,
        width: 50,
        height: 50,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return _HotspotMarker(isPortal: isPortal, pulse: isBuilder);
  }

  Widget _buildHotspot(
    BuildContext context,
    Hotspot hotspot,
    BoxConstraints constraints,
  ) {
    final walking = _walking && !isBuilderMode && _floorY != null;
    final walk = walking ? _walkedHotspot(hotspot) : null;
    final groundFactor = _floorY == null || !hotspot.onGround
        ? null
        : groundScale(hotspot.yCoord, _floorY!, minScale: 0.5);
    final effectiveScale = walk?.scale ?? hotspot.scale * (groundFactor ?? 1.0);
    final iconSize = hotspot.customIconPath != null ? 50.0 : 32.0;
    final shadowWidth = iconSize * 0.9 * effectiveScale;
    final shadowHeight = shadowWidth * 0.3;
    final shadowTop = iconSize * (1 + effectiveScale) / 2 + 2;
    final markerKey = hotspot.id ?? hotspot.label.hashCode;
    final x = walk?.x ?? hotspot.xCoord;
    final y = walk?.y ?? hotspot.yCoord;
    final content = Stack(
      clipBehavior: Clip.none,
      children: [
        if (groundFactor != null)
          Positioned(
            left: 0,
            right: 0,
            top: shadowTop,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  key: Key('hotspot_ground_shadow_$markerKey'),
                  width: shadowWidth,
                  height: shadowHeight,
                  decoration: BoxDecoration(
                    color: IsekaiColors.background.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.all(
                      Radius.elliptical(shadowWidth / 2, shadowHeight / 2),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: IsekaiColors.background.withValues(alpha: 0.30),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Transform.rotate(
          angle: hotspot.rotation,
          child: GestureDetector(
            key: Key('hotspot_${hotspot.id}'),
            onTap: isBuilderMode
                ? null
                : hotspot.id == null && hotspot.targetSceneId == null
                ? null
                : () => _handleHotspotTap(context, hotspot),
            onLongPress: hotspot.id == null
                ? null
                : isBuilderMode
                ? () => _showEditHotspotDialog(hotspot)
                : () => _confirmDeleteHotspot(hotspot.id!),
            onScaleStart: isBuilderMode
                ? (_) => _onHotspotScaleStart(hotspot)
                : null,
            onScaleUpdate: isBuilderMode
                ? (details) =>
                      _onHotspotScaleUpdate(details, hotspot, constraints)
                : null,
            onScaleEnd: isBuilderMode ? (_) => _onHotspotScaleEnd() : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Transform.scale(
                  key: Key('hotspot_visual_scale_$markerKey'),
                  scale: effectiveScale,
                  child: _buildHotspotIcon(hotspot, isBuilder: isBuilderMode),
                ),
                const SizedBox(height: 4),
                Container(
                  constraints: const BoxConstraints(maxWidth: 140),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    hotspot.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    return Positioned(
      left: x * constraints.maxWidth,
      top: y * constraints.maxHeight,
      child: walking
          ? AnimatedOpacity(
              key: Key('hotspot_walk_opacity_$markerKey'),
              opacity: (walk?.passed ?? false) ? 0 : 1,
              duration: const Duration(milliseconds: 120),
              child: IgnorePointer(
                key: Key('hotspot_walk_ignore_$markerKey'),
                ignoring: walk?.passed ?? false,
                child: content,
              ),
            )
          : content,
    );
  }

  Future<void> _showEditHotspotDialog(Hotspot hotspot) async {
    final hotspotId = hotspot.id;
    if (hotspotId == null) {
      return;
    }
    var onGround = hotspot.onGround;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text('Editar ${hotspot.label}'),
              content: SwitchListTile(
                key: const Key('hotspot_on_ground_switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Pousado no chão'),
                subtitle: const Text(
                  'Objetos pousados mudam de tamanho com a distância e ganham sombra. Objetos flutuando mantêm o tamanho.',
                ),
                value: onGround,
                onChanged: (value) => setDialogState(() => onGround = value),
              ),
              actions: [
                TextButton(
                  key: const Key('cancel_hotspot_ground_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_hotspot_ground_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
    if (saved != true || !mounted) {
      return;
    }
    await DatabaseHelper.instance.updateHotspotOnGround(hotspotId, onGround);
    if (!mounted) {
      return;
    }
    _updateHotspotLocally(hotspot.copyWith(onGround: onGround));
  }

  Future<void> _confirmDeleteHotspot(int hotspotId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir ponto'),
          content: const Text(
            'Deseja excluir este ponto e sua memória associada?',
          ),
          actions: [
            TextButton(
              key: const Key('cancel_delete_hotspot_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_hotspot_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }

    final memory = await DatabaseHelper.instance.getMemoryByHotspotId(
      hotspotId,
    );
    await DatabaseHelper.instance.deleteHotspot(hotspotId);
    final memoryId = memory?.id;
    if (memoryId != null) {
      await DatabaseHelper.instance.deleteMemory(memoryId);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _sceneDataFuture = _loadSceneData();
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Ponto excluído')));
  }

  Future<void> _handleHotspotTap(BuildContext context, Hotspot hotspot) async {
    final targetSceneId = hotspot.targetSceneId;
    if (targetSceneId != null) {
      final targetScene = await DatabaseHelper.instance.getSceneById(
        targetSceneId,
      );
      if (!context.mounted) {
        return;
      }
      if (targetScene == null) {
        showIsekaiMessage(context, 'Destino não encontrado');
        return;
      }
      final targetId = targetScene.id;
      if (targetScene.type == 'environment' && targetId == null) {
        showIsekaiMessage(context, 'Destino não encontrado');
        return;
      }
      await Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 500),
          reverseTransitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, _, _) => targetScene.type == 'environment'
              ? RoomScreen(sceneId: targetId)
              : SceneViewer(scene: targetScene),
          transitionsBuilder: (_, animation, _, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
      return;
    }

    final hotspotId = hotspot.id;
    if (hotspotId == null) {
      return;
    }
    await _openMemory(context, hotspotId);
  }

  Future<void> _openMemory(BuildContext context, int hotspotId) async {
    final memory = await DatabaseHelper.instance.getMemoryByHotspotId(
      hotspotId,
    );
    if (!context.mounted) {
      return;
    }
    if (memory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhuma memória associada')),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => MemoryViewerScreen(memory: memory),
      ),
    );
  }
}

class _FloorGridPainter extends CustomPainter {
  _FloorGridPainter({required this.horizonY, required this.vanishingX});

  final double horizonY;
  final double vanishingX;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final h = horizonY.clamp(0.0, 1.0);
    final horizonPx = h * size.height;
    final vp = Offset(vanishingX * size.width, horizonPx);
    final depthPaint = Paint()
      ..color = IsekaiColors.gold.withValues(alpha: 0.22)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final horizonPaint = Paint()
      ..color = IsekaiColors.gold.withValues(alpha: 0.4)
      ..strokeWidth = 1;

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, horizonPx, size.width, size.height));
    for (final depth in const <double>[2, 3, 4, 5, 6, 8, 10, 12]) {
      final y = h + 1 / depth;
      if (y > 1) {
        continue;
      }
      final py = y * size.height;
      canvas.drawLine(Offset(0, py), Offset(size.width, py), depthPaint);
    }
    for (var i = 0; i <= 8; i++) {
      final x = size.width * i / 8;
      canvas.drawLine(Offset(x, size.height), vp, depthPaint);
    }
    canvas.restore();

    canvas.drawLine(
      Offset(0, horizonPx),
      Offset(size.width, horizonPx),
      horizonPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _FloorGridPainter oldDelegate) =>
      oldDelegate.horizonY != horizonY || oldDelegate.vanishingX != vanishingX;
}

class _HotspotMarker extends StatelessWidget {
  const _HotspotMarker({required this.isPortal, required this.pulse});

  final bool isPortal;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final icon = Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: IsekaiColors.gold.withValues(alpha: pulse ? 0.45 : 0.30),
        border: Border.all(color: IsekaiColors.gold, width: 2),
        boxShadow: pulse
            ? [
                BoxShadow(
                  color: IsekaiColors.gold.withValues(alpha: 0.55),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: Icon(
        isPortal ? Icons.arrow_forward : Icons.menu_book,
        size: 16,
        color: IsekaiColors.background,
      ),
    );
    if (!pulse) return icon;
    return _Pulsing(child: icon);
  }
}

class _Pulsing extends StatefulWidget {
  const _Pulsing({required this.child});

  final Widget child;

  @override
  State<_Pulsing> createState() => _PulsingState();
}

class _PulsingState extends State<_Pulsing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: 0.95,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

class _SceneData {
  const _SceneData(this.scene, this.hotspots);

  final Scene scene;
  final List<Hotspot> hotspots;
}
