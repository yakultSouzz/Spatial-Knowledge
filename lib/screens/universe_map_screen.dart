import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/screens/note_editor_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/utils/note_links.dart';

class UniverseMapScreen extends StatefulWidget {
  const UniverseMapScreen({super.key});

  @override
  State<UniverseMapScreen> createState() => _UniverseMapScreenState();
}

class _UniverseMapScreenState extends State<UniverseMapScreen> {
  static const Size _canvasSize = Size(2000, 2000);
  static const double _nodeWidth = 140;
  static const double _nodeHeight = 64;

  final TransformationController _transformController =
      TransformationController();
  late Future<_UniverseMapData> _mapFuture;
  List<Scene> _visibleScenes = const <Scene>[];
  List<Structure> _visibleStructures = const <Structure>[];
  List<Note> _visibleNotes = const <Note>[];
  List<String> _visiblePendingTitles = const <String>[];
  Size _mapViewport = Size.zero;
  bool _needsFit = true;

  @override
  void initState() {
    super.initState();
    _mapFuture = _loadMapData();
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  Future<_UniverseMapData> _loadMapData() async {
    final db = DatabaseHelper.instance;
    final results = await Future.wait<Object>([
      db.getAllScenes(),
      db.getAllPortals(),
      db.getAllStructures(),
      db.getAllNotes(),
    ]);
    final scenes = (results[0] as List<Scene>)
        .where((scene) => scene.type != 'environment')
        .toList();
    final notes = results[3] as List<Note>;
    final graph = NoteLinkGraph.fromNotes(notes);
    final pendingByTitle = <String, String>{};
    for (final link in graph.pendingLinks) {
      pendingByTitle.putIfAbsent(
        normalizeNoteLinkTitle(link.targetTitle),
        () => link.targetTitle,
      );
    }
    final pendingKeys = pendingByTitle.keys.toList()..sort();
    return _UniverseMapData(
      scenes: scenes,
      portals: results[1] as List<Hotspot>,
      structures: results[2] as List<Structure>,
      notes: notes,
      noteGraph: graph,
      pendingTitles: [for (final key in pendingKeys) pendingByTitle[key]!],
    );
  }

  void _reload() {
    setState(() {
      _needsFit = true;
      _mapFuture = _loadMapData();
    });
  }

  bool _isEmptyMap(
    List<Scene> scenes,
    List<Structure> structures,
    List<Note> notes,
  ) {
    return scenes.isEmpty && structures.isEmpty && notes.isEmpty;
  }

  void _scheduleFit() {
    if (!_needsFit ||
        (_visibleScenes.isEmpty &&
            _visibleStructures.isEmpty &&
            _visibleNotes.isEmpty) ||
        _mapViewport.isEmpty) {
      return;
    }
    _needsFit = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _fitMap();
    });
  }

  void _fitMap() {
    if ((_visibleScenes.isEmpty &&
            _visibleStructures.isEmpty &&
            _visibleNotes.isEmpty) ||
        _mapViewport.isEmpty) {
      return;
    }
    final scenePositions = _scenePositions(_visibleScenes, _canvasSize);
    final structurePositions = _structurePositions(
      _visibleStructures,
      _canvasSize,
    );
    final notePositions = _notePositions(_visibleNotes, _canvasSize);
    final pendingPositions = _pendingPositions(
      _visiblePendingTitles,
      _canvasSize,
    );
    Rect? bounds;
    void include(Offset? position) {
      if (position == null) return;
      final nodeBounds = Rect.fromCenter(
        center: position,
        width: _nodeWidth,
        height: _nodeHeight,
      );
      bounds = bounds == null
          ? nodeBounds
          : bounds!.expandToInclude(nodeBounds);
    }

    for (final scene in _visibleScenes) {
      final id = scene.id;
      if (id == null) continue;
      include(scenePositions[id]);
    }
    for (final structure in _visibleStructures) {
      final id = structure.id;
      if (id == null) continue;
      include(structurePositions[id]);
    }
    for (final note in _visibleNotes) {
      final id = note.id;
      if (id == null) continue;
      include(notePositions[id]);
    }
    for (final title in _visiblePendingTitles) {
      include(pendingPositions[normalizeNoteLinkTitle(title)]);
    }
    if (bounds == null) {
      return;
    }
    final mapBounds = bounds!;
    final padded = mapBounds.inflate(80);
    final scale = math
        .min(
          _mapViewport.width / padded.width,
          _mapViewport.height / padded.height,
        )
        .clamp(0.2, 1.0)
        .toDouble();
    final matrix = Matrix4.identity()
      ..translateByDouble(_mapViewport.width / 2, _mapViewport.height / 2, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-padded.center.dx, -padded.center.dy, 0, 1);
    _transformController.value = matrix;
  }

  void _fitFromButton() {
    _needsFit = true;
    _fitMap();
    _needsFit = false;
  }

  Future<void> _openScene(Scene scene) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => SceneViewer(scene: scene)),
    );
    if (!mounted) return;
    _reload();
  }

  Future<void> _openNote(Note note) async {
    if (note.id == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => NoteEditorScreen(note: note)),
    );
    if (!mounted) return;
    _reload();
  }

  Future<void> _confirmDeleteScene(Scene scene) async {
    final sceneId = scene.id;
    if (sceneId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('map_delete_scene_dialog'),
          title: const Text('Excluir lugar'),
          content: Text(
            "Deseja excluir a cena '${scene.name}'? Todos os pontos de interesse e portais desta cena serão removidos.",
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
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await DatabaseHelper.instance.deleteScene(sceneId);
    if (!mounted) return;
    _reload();
    showIsekaiMessage(context, 'Lugar excluído');
  }

  Map<int, Offset> _scenePositions(List<Scene> scenes, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.32;
    final positions = <int, Offset>{};
    for (var i = 0; i < scenes.length; i++) {
      final scene = scenes[i];
      final id = scene.id;
      if (id == null) continue;
      if (scenes.length == 1) {
        positions[id] = center;
        continue;
      }
      final angle = (2 * math.pi * i / scenes.length) - math.pi / 2;
      positions[id] = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
    }
    return positions;
  }

  Map<int, Offset> _structurePositions(List<Structure> structures, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.42;
    final positions = <int, Offset>{};
    for (var i = 0; i < structures.length; i++) {
      final id = structures[i].id;
      if (id == null) continue;
      final angle = (2 * math.pi * i / structures.length) + math.pi / 4;
      positions[id] = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
    }
    return positions;
  }

  Map<int, Offset> _notePositions(List<Note> notes, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.20;
    final positions = <int, Offset>{};
    for (var i = 0; i < notes.length; i++) {
      final id = notes[i].id;
      if (id == null) continue;
      final angle = (2 * math.pi * i / notes.length) - math.pi / 2;
      positions[id] = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
    }
    return positions;
  }

  Map<String, Offset> _pendingPositions(List<String> titles, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.46;
    final positions = <String, Offset>{};
    for (var i = 0; i < titles.length; i++) {
      final angle = (2 * math.pi * i / titles.length) + math.pi / 6;
      positions[normalizeNoteLinkTitle(titles[i])] = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
    }
    return positions;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mapa-múndi'),
        actions: [
          IconButton(
            key: const Key('map_fit_button'),
            icon: const Icon(Icons.center_focus_strong),
            color: IsekaiColors.gold,
            tooltip: 'Enquadrar lugares',
            onPressed: _fitFromButton,
          ),
        ],
      ),
      body: FutureBuilder<_UniverseMapData>(
        future: _mapFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Erro ao carregar mapa: ${snapshot.error}'),
            );
          }
          final data = snapshot.data;
          if (data == null ||
              _isEmptyMap(data.scenes, data.structures, data.notes)) {
            return const Center(child: Text('Nenhum lugar no mapa ainda.'));
          }

          _visibleScenes = data.scenes;
          _visibleStructures = data.structures;
          _visibleNotes = data.notes;
          _visiblePendingTitles = data.pendingTitles;
          final positions = _scenePositions(data.scenes, _canvasSize);
          final structurePositions = _structurePositions(
            data.structures,
            _canvasSize,
          );
          final notePositions = _notePositions(data.notes, _canvasSize);
          final pendingPositions = _pendingPositions(
            data.pendingTitles,
            _canvasSize,
          );

          return LayoutBuilder(
            builder: (context, constraints) {
              _mapViewport = constraints.biggest;
              _scheduleFit();
              return InteractiveViewer(
                key: const Key('universe_map_viewer'),
                transformationController: _transformController,
                minScale: 0.2,
                maxScale: 4.0,
                constrained: false,
                boundaryMargin: const EdgeInsets.all(200),
                child: SizedBox(
                  width: _canvasSize.width,
                  height: _canvasSize.height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _UniverseMapPainter(
                            scenes: data.scenes,
                            portals: data.portals,
                            positions: positions,
                            notes: data.notes,
                            noteLinks: data.noteGraph.links,
                            notePositions: notePositions,
                            pendingPositions: pendingPositions,
                          ),
                        ),
                      ),
                      ...data.scenes.where((s) => s.id != null).map((scene) {
                        final pos = positions[scene.id!];
                        if (pos == null) return const SizedBox.shrink();
                        return Positioned(
                          key: Key('map_scene_node_${scene.id}'),
                          left: pos.dx - _nodeWidth / 2,
                          top: pos.dy - _nodeHeight / 2,
                          width: _nodeWidth,
                          height: _nodeHeight,
                          child: GestureDetector(
                            onTap: () => _openScene(scene),
                            onLongPress: () => _confirmDeleteScene(scene),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1E1E),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.amber,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.amber.withValues(alpha: 0.2),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.public,
                                    color: Colors.amber,
                                    size: 18,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    scene.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      ...data.structures.where((s) => s.id != null).map((
                        structure,
                      ) {
                        final pos = structurePositions[structure.id!];
                        if (pos == null) return const SizedBox.shrink();
                        return Positioned(
                          key: Key('map_structure_node_${structure.id}'),
                          left: pos.dx - _nodeWidth / 2,
                          top: pos.dy - _nodeHeight / 2,
                          width: _nodeWidth,
                          height: _nodeHeight,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: IsekaiColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: IsekaiColors.cyan,
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.domain,
                                    color: IsekaiColors.cyan,
                                    size: 18,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    structure.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: IsekaiColors.text,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      ...data.notes.where((n) => n.id != null).map((note) {
                        final pos = notePositions[note.id!];
                        if (pos == null) return const SizedBox.shrink();
                        return Positioned(
                          key: Key('map_note_node_${note.id}'),
                          left: pos.dx - _nodeWidth / 2,
                          top: pos.dy - _nodeHeight / 2,
                          width: _nodeWidth,
                          height: _nodeHeight,
                          child: GestureDetector(
                            onTap: () => _openNote(note),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: IsekaiColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: IsekaiColors.goldSoft,
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.menu_book,
                                    color: IsekaiColors.goldSoft,
                                    size: 18,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    note.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: IsekaiColors.text,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      ...data.pendingTitles.map((title) {
                        final key = normalizeNoteLinkTitle(title);
                        final pos = pendingPositions[key];
                        if (pos == null) return const SizedBox.shrink();
                        return Positioned(
                          key: Key('map_pending_node_$key'),
                          left: pos.dx - _nodeWidth / 2,
                          top: pos.dy - _nodeHeight / 2,
                          width: _nodeWidth,
                          height: _nodeHeight,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: IsekaiColors.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: IsekaiColors.danger,
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.link_off,
                                    color: IsekaiColors.danger,
                                    size: 18,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '[[$title]]',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: IsekaiColors.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _UniverseMapPainter extends CustomPainter {
  _UniverseMapPainter({
    required this.scenes,
    required this.portals,
    required this.positions,
    required this.notes,
    required this.noteLinks,
    required this.notePositions,
    required this.pendingPositions,
  });

  final List<Scene> scenes;
  final List<Hotspot> portals;
  final Map<int, Offset> positions;
  final List<Note> notes;
  final List<NoteLink> noteLinks;
  final Map<int, Offset> notePositions;
  final Map<String, Offset> pendingPositions;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0A0A0A);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    const gridStep = 100.0;
    for (double x = 0; x <= size.width; x += gridStep) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += gridStep) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final linePaint = Paint()
      ..color = Colors.amber.withValues(alpha: 0.65)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final arrowPaint = Paint()
      ..color = Colors.amber.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    for (final portal in portals) {
      final from = positions[portal.sceneId];
      final to = positions[portal.targetSceneId];
      if (from == null || to == null) continue;
      canvas.drawLine(from, to, linePaint);
      _drawArrowHead(canvas, from, to, arrowPaint);
    }

    final noteLinePaint = Paint()
      ..color = IsekaiColors.goldSoft.withValues(alpha: 0.65)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final pendingLinePaint = Paint()
      ..color = IsekaiColors.danger.withValues(alpha: 0.85)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final link in noteLinks) {
      final from = notePositions[link.fromNoteId];
      if (from == null) continue;
      if (link.targetNoteId != null) {
        final to = notePositions[link.targetNoteId];
        if (to == null || to == from) continue;
        canvas.drawLine(from, to, noteLinePaint);
      } else {
        final to = pendingPositions[normalizeNoteLinkTitle(link.targetTitle)];
        if (to == null) continue;
        _drawDashedLine(canvas, from, to, pendingLinePaint);
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    final delta = to - from;
    final distance = delta.distance;
    if (distance < 1) return;
    final direction = delta / distance;
    const dashLength = 10.0;
    const gapLength = 6.0;
    var travelled = 0.0;
    while (travelled < distance) {
      final start = from + direction * travelled;
      final end = from + direction * math.min(travelled + dashLength, distance);
      canvas.drawLine(start, end, paint);
      travelled += dashLength + gapLength;
    }
  }

  void _drawArrowHead(Canvas canvas, Offset from, Offset to, Paint paint) {
    final direction = to - from;
    final dist = direction.distance;
    if (dist < 1) return;
    final unit = direction / dist;
    final tip = to - unit * 70; // stop near node edge
    final normal = Offset(-unit.dy, unit.dx);
    const size = 8.0;
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        tip.dx - unit.dx * size * 1.6 + normal.dx * size,
        tip.dy - unit.dy * size * 1.6 + normal.dy * size,
      )
      ..lineTo(
        tip.dx - unit.dx * size * 1.6 - normal.dx * size,
        tip.dy - unit.dy * size * 1.6 - normal.dy * size,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _UniverseMapPainter oldDelegate) {
    return oldDelegate.scenes != scenes ||
        oldDelegate.portals != portals ||
        oldDelegate.positions != positions ||
        oldDelegate.notes != notes ||
        oldDelegate.noteLinks != noteLinks ||
        oldDelegate.notePositions != notePositions ||
        oldDelegate.pendingPositions != pendingPositions;
  }
}

class _UniverseMapData {
  const _UniverseMapData({
    required this.scenes,
    required this.portals,
    required this.structures,
    required this.notes,
    required this.noteGraph,
    required this.pendingTitles,
  });

  final List<Scene> scenes;
  final List<Hotspot> portals;
  final List<Structure> structures;
  final List<Note> notes;
  final NoteLinkGraph noteGraph;
  final List<String> pendingTitles;
}
