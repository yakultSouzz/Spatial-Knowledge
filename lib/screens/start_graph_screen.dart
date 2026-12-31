import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/note_editor_screen.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_list_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/utils/note_links.dart';

const Color _startBackground = Color(0xFF040710);
const Color _startPanelHigh = Color(0xFF121D35);
const Color _startNote = Color(0xFFC792FF);
const Color _startViolet = Color(0xFF7C4DFF);
const double _startDefaultYaw = 0;
const double _startDefaultPitch = 14;
const double _startMinPitch = -4;
const double _startMaxPitch = 34;
const double _startMinScale = 0.82;
const double _startMaxScale = 2.4;
const double _startFullLabelScale = 1.35;
const double _startMicroLabelScale = 0.86;

class StartGraphScreen extends StatefulWidget {
  const StartGraphScreen({super.key});

  @override
  State<StartGraphScreen> createState() => _StartGraphScreenState();
}

class _StartGraphScreenState extends State<StartGraphScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  _StartGraphData? _data;
  bool _loading = true;
  String? _selectedKey;
  String? _focusedKey;
  double _scale = 1.0;
  Offset _offset = Offset.zero;
  double _yaw = _startDefaultYaw;
  double _pitch = _startDefaultPitch;
  double _gestureStartScale = 1.0;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
  double _gestureStartYaw = _startDefaultYaw;
  double _gestureStartPitch = _startDefaultPitch;
  Size _viewport = Size.zero;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _load();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final data = await _loadGraphData();
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
      if (_selectedKey != null &&
          !data.nodes.any((node) => node.key == _selectedKey)) {
        _selectedKey = null;
        _focusedKey = null;
      }
    });
  }

  void _zoomBy(double factor) {
    setState(() {
      _scale = (_scale * factor).clamp(_startMinScale, _startMaxScale);
    });
  }

  void _resetView() {
    setState(() {
      _scale = 1.0;
      _offset = Offset.zero;
      _yaw = _startDefaultYaw;
      _pitch = _startDefaultPitch;
    });
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _loading = true;
    });
    _load();
  }

  Future<_StartGraphData> _loadGraphData() async {
    final db = DatabaseHelper.instance;
    final results = await Future.wait<Object>([
      db.getAllScenes(),
      db.getAllStructures(),
      db.getAllNotes(),
      db.getAllPortals(),
      db.getAllStructureBlocks(),
    ]);
    final allScenes = results[0] as List<Scene>;
    final structures = results[1] as List<Structure>;
    final notes = results[2] as List<Note>;
    final portals = results[3] as List<Hotspot>;
    final blocks = results[4] as List<StructureBlock>;
    final environments = allScenes
        .where((scene) => scene.type == 'environment')
        .toList();
    final nodes = <_GraphNode>[];
    for (final scene in environments) {
      final id = scene.id;
      if (id == null) continue;
      nodes.add(
        _GraphNode(
          key: _nodeKey('scene', id),
          type: 'scene',
          id: id,
          name: scene.name.trim().isEmpty ? 'Ambiente' : scene.name,
          subtitle: 'Ambiente',
          favorite: scene.favorite,
          recent: scene.lastOpenedAt != null,
        ),
      );
    }
    for (final structure in structures) {
      final id = structure.id;
      if (id == null) continue;
      nodes.add(
        _GraphNode(
          key: _nodeKey('structure', id),
          type: 'structure',
          id: id,
          name: structure.name.trim().isEmpty ? 'Estrutura' : structure.name,
          subtitle: 'Estrutura',
          favorite: structure.favorite,
          recent: structure.lastOpenedAt != null,
        ),
      );
    }
    for (final note in notes) {
      final id = note.id;
      if (id == null) continue;
      nodes.add(
        _GraphNode(
          key: _nodeKey('note', id),
          type: 'note',
          id: id,
          name: note.title.trim().isEmpty ? 'Nota' : note.title,
          subtitle: 'Nota',
          favorite: note.favorite,
          recent: false,
        ),
      );
    }
    final nodeKeys = nodes.map((node) => node.key).toSet();
    final edges = <_GraphEdge>[];
    final edgeKeys = <String>{};
    void addEdge(String from, String to) {
      if (from == to || !nodeKeys.contains(from) || !nodeKeys.contains(to)) {
        return;
      }
      final pair = from.compareTo(to) < 0 ? '$from|$to' : '$to|$from';
      if (!edgeKeys.add(pair)) return;
      edges.add(_GraphEdge(from: from, to: to));
    }

    for (final portal in portals) {
      final target = portal.targetSceneId;
      if (target == null) continue;
      addEdge(_nodeKey('scene', portal.sceneId), _nodeKey('scene', target));
    }
    for (final block in blocks) {
      final structureId = block.structureId;
      final linkedId = block.linkedStructureId;
      if (linkedId != null) {
        addEdge(
          _nodeKey('structure', structureId),
          _nodeKey('structure', linkedId),
        );
      }
      final sceneId = block.sceneId;
      if (sceneId != null) {
        addEdge(_nodeKey('structure', structureId), _nodeKey('scene', sceneId));
      }
    }
    final noteGraph = NoteLinkGraph.fromNotes(notes);
    for (final link in noteGraph.links) {
      final targetId = link.targetNoteId;
      if (targetId == null) continue;
      addEdge(_nodeKey('note', link.fromNoteId), _nodeKey('note', targetId));
    }
    final neighbors = <String, Set<String>>{};
    for (final edge in edges) {
      neighbors.putIfAbsent(edge.from, () => <String>{}).add(edge.to);
      neighbors.putIfAbsent(edge.to, () => <String>{}).add(edge.from);
    }
    final count = nodes.length;
    for (var i = 0; i < count; i++) {
      if (count == 1) {
        nodes[i].nx = 0;
        nodes[i].ny = 0;
        nodes[i].nz = 0;
        continue;
      }
      final angle = i * 2.399963229728653 - math.pi / 2;
      final radius = math.sqrt((i + 0.5) / count) * 0.84;
      nodes[i].nx = (math.cos(angle) * radius).clamp(-0.9, 0.9);
      nodes[i].ny = (math.sin(angle) * radius * 0.76).clamp(-0.72, 0.72);
      final hash = _stableHash(nodes[i].key);
      nodes[i].nz = ((hash % 2001) / 1000 - 1) * 0.55;
    }
    for (final node in nodes) {
      node.meshIndex = _BrainMesh.instance.nearestPoint(
        node.nx,
        node.ny,
        node.nz,
      );
    }
    final latestScene = _latestOpenedScene(allScenes);
    return _StartGraphData(
      nodes: nodes,
      edges: edges,
      neighbors: neighbors,
      environments: environments.length,
      structures: structures.length,
      latestScene: latestScene,
    );
  }

  Scene? _latestOpenedScene(List<Scene> scenes) {
    Scene? latest;
    for (final scene in scenes) {
      final opened = scene.lastOpenedAt;
      if (opened == null) continue;
      if (latest?.lastOpenedAt == null ||
          opened.isAfter(latest!.lastOpenedAt!)) {
        latest = scene;
      }
    }
    return latest;
  }

  String _nodeKey(String type, int id) => '${type}_$id';

  _GraphNode? _nodeByKey(String? key) {
    if (key == null) return null;
    for (final node in _data?.nodes ?? const <_GraphNode>[]) {
      if (node.key == key) return node;
    }
    return null;
  }

  void _selectNode(String key) {
    setState(() {
      _selectedKey = key;
      _focusedKey = null;
    });
  }

  void _focusConnections() {
    final key = _selectedKey;
    final node = _nodeByKey(key);
    if (key == null || node == null) return;
    final newScale = math.max(_scale, 1.25);
    var offset = _offset;
    if (!_viewport.isEmpty) {
      final view = _GraphView(
        viewport: _viewport,
        scale: newScale,
        pan: Offset.zero,
        yaw: _yaw,
        pitch: _pitch,
      );
      final base = view.project(node.nx, node.ny, node.nz);
      if (base != null) {
        offset = Offset(
          _viewport.width / 2 - base.offset.dx,
          _viewport.height / 2 - base.offset.dy,
        );
      }
    }
    setState(() {
      _focusedKey = _focusedKey == key ? null : key;
      if (_focusedKey != null) {
        _scale = newScale;
        _offset = offset;
      }
    });
  }

  Future<void> _openHub() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const SceneListScreen()),
    );
    _reload();
  }

  Future<void> _openMap() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const UniverseMapScreen()),
    );
    _reload();
  }

  Future<void> _openStart() async {
    final latest = _data?.latestScene;
    final id = latest?.id;
    if (latest != null && id != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => latest.type == 'environment'
              ? RoomScreen(sceneId: id)
              : SceneViewer(scene: latest),
        ),
      );
      _reload();
      return;
    }
    await _openHub();
  }

  Future<void> _openNode(_GraphNode node) async {
    switch (node.type) {
      case 'structure':
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => StructureScreen(structureId: node.id),
          ),
        );
        break;
      case 'scene':
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => RoomScreen(sceneId: node.id)),
        );
        break;
      case 'note':
        final note = await DatabaseHelper.instance.getNoteById(node.id);
        if (!mounted || note == null) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => NoteEditorScreen(note: note)),
        );
        break;
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final selected = _nodeByKey(_selectedKey);
    final selectedConnections = selected == null
        ? 0
        : (_data?.neighbors[selected.key]?.length ?? 0);
    final focused = _focusedKey != null && _focusedKey == _selectedKey;
    return Scaffold(
      backgroundColor: _startBackground,
      body: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _StartBackdropPainter()),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 8, 0),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Universo Mental',
                          key: Key('start_graph_title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: isekaiSerif,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                            color: IsekaiColors.goldSoft,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('start_graph_refresh'),
                        tooltip: 'Atualizar grafo',
                        onPressed: _reload,
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: const Icon(Icons.refresh, size: 18),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(
                            key: Key('start_graph_loading'),
                            strokeWidth: 2,
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final viewport = constraints.biggest;
                            _viewport = viewport;
                            return _buildGraph(viewport, data!);
                          },
                        ),
                ),
                if (selected != null)
                  _MiniCard(
                    node: selected,
                    connections: selectedConnections,
                    focused: focused,
                    onClose: () => setState(() {
                      _selectedKey = null;
                      _focusedKey = null;
                    }),
                    onOpen: () => _openNode(selected),
                    onFocus: _focusConnections,
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                  child: _SummaryRow(
                    structures: data?.structures ?? 0,
                    environments: data?.environments ?? 0,
                    connected: data?.neighbors.length ?? 0,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      key: const Key('start_graph_enter_button'),
                      onPressed: _openStart,
                      style: FilledButton.styleFrom(
                        backgroundColor: IsekaiColors.goldSoft,
                        foregroundColor: _startBackground,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      child: const Text(
                        'ENTRAR / START',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton(
                            key: const Key('start_graph_open_hub'),
                            onPressed: _openHub,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              side: BorderSide(
                                color: IsekaiColors.gold.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Abrir Hub',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton(
                            key: const Key('start_graph_open_map'),
                            onPressed: _openMap,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              side: BorderSide(
                                color: IsekaiColors.cyan.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Mapa Livre',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGraph(Size viewport, _StartGraphData data) {
    final view = _GraphView(
      viewport: viewport,
      scale: _scale,
      pan: _offset,
      yaw: _yaw,
      pitch: _pitch,
    );
    final projected = <String, _ProjectedPoint>{};
    for (final node in data.nodes) {
      final point = view.project(node.nx, node.ny, node.nz);
      if (point != null) projected[node.key] = point;
    }
    final positions = <String, Offset>{
      for (final entry in projected.entries) entry.key: entry.value.offset,
    };
    final labels = _layoutNodeLabels(
      viewport: viewport,
      nodes: data.nodes,
      positions: positions,
      scale: _scale,
      selectedKey: _selectedKey,
      focusedKey: _focusedKey,
    );
    return GestureDetector(
      key: const Key('start_graph_canvas'),
      behavior: HitTestBehavior.translucent,
      onScaleStart: (details) {
        _gestureStartScale = _scale;
        _gestureStartOffset = _offset;
        _gestureStartFocal = details.localFocalPoint;
        _gestureStartYaw = _yaw;
        _gestureStartPitch = _pitch;
      },
      onScaleUpdate: (details) {
        if (details.pointerCount <= 1) {
          final delta = details.localFocalPoint - _gestureStartFocal;
          setState(() {
            _yaw = _gestureStartYaw + delta.dx * 0.35;
            _pitch = (_gestureStartPitch - delta.dy * 0.25).clamp(
              _startMinPitch,
              _startMaxPitch,
            );
          });
          return;
        }
        setState(() {
          _scale = (_gestureStartScale * details.scale).clamp(
            _startMinScale,
            _startMaxScale,
          );
          _offset =
              _gestureStartOffset +
              (details.localFocalPoint - _gestureStartFocal);
        });
      },
      onTap: () {
        if (_selectedKey != null) {
          setState(() {
            _selectedKey = null;
            _focusedKey = null;
          });
        }
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _StartGraphPainter(
                nodes: data.nodes,
                edges: data.edges,
                neighbors: data.neighbors,
                projected: projected,
                view: view,
                selectedKey: _selectedKey,
                focusedKey: _focusedKey,
                pulse: _pulseController,
              ),
            ),
          ),
          if (data.nodes.isEmpty)
            const Center(
              child: Text(
                'Nenhum nó ainda. Entre para começar.',
                key: Key('start_graph_empty'),
                textAlign: TextAlign.center,
                style: TextStyle(color: IsekaiColors.textMuted, fontSize: 13),
              ),
            ),
          for (final entry in labels.entries)
            Positioned(
              left: entry.value.rect.left,
              top: entry.value.rect.top,
              width: entry.value.rect.width,
              height: entry.value.rect.height,
              child: IgnorePointer(
                child: Opacity(
                  opacity: entry.value.opacity,
                  child: entry.value.compact
                      ? Container(
                          key: Key('start_graph_label_${entry.key}'),
                          decoration: BoxDecoration(
                            color: entry.value.color.withValues(alpha: 0.78),
                            shape: BoxShape.circle,
                          ),
                        )
                      : Container(
                          key: Key('start_graph_label_${entry.key}'),
                          alignment: Alignment.center,
                          padding: EdgeInsets.symmetric(
                            horizontal: entry.value.micro ? 3 : 4,
                          ),
                          decoration: BoxDecoration(
                            color: _startBackground.withValues(
                              alpha: entry.value.micro ? 0.52 : 0.78,
                            ),
                            borderRadius: BorderRadius.circular(
                              entry.value.micro ? 5 : 6,
                            ),
                            border: Border.all(
                              color: entry.value.color.withValues(
                                alpha: entry.value.micro ? 0.12 : 0.25,
                              ),
                            ),
                          ),
                          child: Text(
                            entry.value.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: entry.value.color.withValues(alpha: 0.92),
                              fontSize: entry.value.micro ? 8.0 : 9.5,
                              fontWeight: entry.value.micro
                                  ? FontWeight.w500
                                  : FontWeight.w600,
                              height: entry.value.micro ? 1.05 : 1.1,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          for (final node in data.nodes)
            if (positions[node.key] != null)
              Positioned(
                left: positions[node.key]!.dx - 22,
                top: positions[node.key]!.dy - 22,
                width: 44,
                height: 44,
                child: Semantics(
                  label: '${node.subtitle}: ${node.name}',
                  button: true,
                  child: GestureDetector(
                    key: Key('start_graph_node_${node.key}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _selectNode(node.key),
                  ),
                ),
              ),
          Positioned(
            right: 6,
            top: 6,
            child: _GraphZoomControls(
              onZoomIn: () => _zoomBy(1.18),
              onZoomOut: () => _zoomBy(1 / 1.18),
              onReset: _resetView,
            ),
          ),
        ],
      ),
    );
  }
}

class _GraphZoomControls extends StatelessWidget {
  const _GraphZoomControls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _startPanelHigh.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: IsekaiColors.cyan.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(
            const Key('start_graph_zoom_in'),
            'Expandir diagrama',
            Icons.zoom_in,
            onZoomIn,
          ),
          _button(
            const Key('start_graph_zoom_out'),
            'Diminuir diagrama',
            Icons.zoom_out,
            onZoomOut,
          ),
          _button(
            const Key('start_graph_zoom_reset'),
            'Redefinir visão',
            Icons.center_focus_strong,
            onReset,
          ),
        ],
      ),
    );
  }

  Widget _button(
    Key key,
    String tooltip,
    IconData icon,
    VoidCallback onPressed,
  ) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        iconSize: 18,
        color: IsekaiColors.goldSoft,
        icon: Icon(icon),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.structures,
    required this.environments,
    required this.connected,
  });

  final int structures;
  final int environments;
  final int connected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 2,
      children: [
        Text(
          '$structures ${structures == 1 ? 'estrutura' : 'estruturas'}',
          key: const Key('start_graph_count_structures'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: IsekaiColors.gold,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
        const Text(
          '  ·  ',
          style: TextStyle(
            color: IsekaiColors.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          '$environments ${environments == 1 ? 'ambiente' : 'ambientes'}',
          key: const Key('start_graph_count_environments'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: IsekaiColors.cyan,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
        const Text(
          '  ·  ',
          style: TextStyle(
            color: IsekaiColors.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          '$connected conectados',
          key: const Key('start_graph_count_connected'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: IsekaiColors.goldSoft,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({
    required this.node,
    required this.connections,
    required this.focused,
    required this.onClose,
    required this.onOpen,
    required this.onFocus,
  });

  final _GraphNode node;
  final int connections;
  final bool focused;
  final VoidCallback onClose;
  final VoidCallback onOpen;
  final VoidCallback onFocus;

  @override
  Widget build(BuildContext context) {
    final color = _nodeColor(node.type);
    return Container(
      key: const Key('start_graph_mini_card'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: _startPanelHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                node.type == 'structure'
                    ? Icons.apartment
                    : node.type == 'scene'
                    ? Icons.meeting_room_outlined
                    : Icons.description_outlined,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: IsekaiColors.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${node.subtitle} • $connections ${connections == 1 ? 'conexão' : 'conexões'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: IsekaiColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('start_graph_card_close'),
                tooltip: 'Fechar cartão',
                onPressed: onClose,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          if (focused)
            const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 4),
              child: Text(
                'Conexões destacadas',
                key: Key('start_graph_focused_indicator'),
                style: TextStyle(
                  color: IsekaiColors.cyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: FilledButton(
                    key: const Key('start_graph_card_open'),
                    onPressed: onOpen,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      backgroundColor: color.withValues(alpha: 0.85),
                      foregroundColor: _startBackground,
                    ),
                    child: const Text(
                      'Abrir',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    key: const Key('start_graph_card_focus'),
                    onPressed: onFocus,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      side: BorderSide(color: color.withValues(alpha: 0.55)),
                    ),
                    child: Text(
                      focused ? 'Ver tudo' : 'Focar conexões',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ],
      ),
    );
  }
}

class _GraphNode {
  _GraphNode({
    required this.key,
    required this.type,
    required this.id,
    required this.name,
    required this.subtitle,
    required this.favorite,
    required this.recent,
  });

  final String key;
  final String type;
  final int id;
  final String name;
  final String subtitle;
  final bool favorite;
  final bool recent;
  double nx = 0;
  double ny = 0;
  double nz = 0;
  int meshIndex = 0;

  bool get highlighted => favorite || recent;
}

class _GraphEdge {
  const _GraphEdge({required this.from, required this.to});

  final String from;
  final String to;
}

class _StartGraphData {
  const _StartGraphData({
    required this.nodes,
    required this.edges,
    required this.neighbors,
    required this.environments,
    required this.structures,
    required this.latestScene,
  });

  final List<_GraphNode> nodes;
  final List<_GraphEdge> edges;
  final Map<String, Set<String>> neighbors;
  final int environments;
  final int structures;
  final Scene? latestScene;
}

Color _nodeColor(String type) {
  switch (type) {
    case 'structure':
      return IsekaiColors.gold;
    case 'scene':
      return IsekaiColors.cyan;
    default:
      return _startNote;
  }
}

class _ProjectedPoint {
  const _ProjectedPoint({
    required this.offset,
    required this.depth,
    required this.fade,
  });

  final Offset offset;
  final double depth;
  final double fade;
}

class _GraphView {
  _GraphView({
    required this.viewport,
    required this.scale,
    required this.pan,
    required this.yaw,
    required this.pitch,
  }) : focal = math.max(1.0, viewport.width * 0.40 * _cameraDistance),
       yStretch =
           ((viewport.height * 0.36) / math.max(viewport.width * 0.40, 1.0))
               .clamp(0.55, 2.2)
               .toDouble(),
       camera = OrbitCamera(
         yaw: yaw,
         pitch: pitch,
         distance: _cameraDistance,
         target: Vec3.zero,
         bounds: const OrbitBounds(Vec3(-1, -1, -1), Vec3(1, 1, 1)),
         near: 0.25,
       );

  static const double _cameraDistance = 3.6;

  final Size viewport;
  final double scale;
  final Offset pan;
  final double yaw;
  final double pitch;
  final OrbitCamera camera;
  final double focal;
  final double yStretch;

  _ProjectedPoint? project(
    double nx,
    double ny,
    double nz, {
    double radialBoost = 1.0,
  }) {
    final world = Vec3(
      nx * scale * radialBoost,
      -ny * yStretch * scale * radialBoost,
      nz * scale,
    );
    final offset = camera.project(world, viewport, focal);
    if (offset == null) return null;
    final depth = camera.viewPoint(world).z;
    return _ProjectedPoint(
      offset: offset + pan,
      depth: depth,
      fade: _fadeForDepth(depth),
    );
  }

  double _fadeForDepth(double depth) {
    final t = ((depth - 2.4) / 2.8).clamp(0.0, 1.0).toDouble();
    return 1.0 - t * 0.45;
  }

  double fadeForDepth(double depth) => _fadeForDepth(depth);

  double sizeForDepth(double depth) =>
      (_cameraDistance / math.max(depth, 0.5)).clamp(0.72, 1.38).toDouble();
}

class _NodeLabelLayout {
  const _NodeLabelLayout({
    required this.text,
    required this.rect,
    required this.color,
    this.compact = false,
    this.micro = false,
    this.opacity = 1.0,
  });

  final String text;
  final Rect rect;
  final Color color;
  final bool compact;
  final bool micro;
  final double opacity;
}

String _shortNodeLabel(String name, {int maxChars = 13}) {
  final normalized = name.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (normalized.length <= maxChars) return normalized;
  return '${normalized.substring(0, maxChars - 1).trimRight()}…';
}

Map<String, _NodeLabelLayout> _layoutNodeLabels({
  required Size viewport,
  required List<_GraphNode> nodes,
  required Map<String, Offset> positions,
  required double scale,
  required String? selectedKey,
  required String? focusedKey,
}) {
  final result = <String, _NodeLabelLayout>{};
  final ordered = [...nodes]
    ..sort((a, b) {
      int score(_GraphNode node) {
        if (node.key == selectedKey || node.key == focusedKey) return 100;
        if (node.highlighted) return 50;
        return 0;
      }

      final byScore = score(b).compareTo(score(a));
      if (byScore != 0) return byScore;
      const typeOrder = {'structure': 0, 'scene': 1, 'note': 2};
      return (typeOrder[a.type] ?? 3).compareTo(typeOrder[b.type] ?? 3);
    });
  final placed = <Rect>[];
  Rect clampRect(double left, double top, double width, double height) {
    final clampedLeft = left
        .clamp(4.0, math.max(4.0, viewport.width - width - 4))
        .toDouble();
    final clampedTop = top
        .clamp(4.0, math.max(4.0, viewport.height - height - 4))
        .toDouble();
    return Rect.fromLTWH(clampedLeft, clampedTop, width, height);
  }

  bool collides(Rect rect) =>
      placed.any((other) => other.inflate(1.5).overlaps(rect));
  for (final node in ordered) {
    final position = positions[node.key];
    if (position == null) continue;
    final forced = node.key == selectedKey || node.key == focusedKey;
    final useFullLabel = forced || scale >= _startFullLabelScale;
    final isMainNode =
        node.type == 'structure' || node.type == 'scene' || node.highlighted;
    if (!useFullLabel) {
      if (scale < _startMicroLabelScale) continue;
      if (isMainNode) {
        final text = _shortNodeLabel(node.name, maxChars: 14);
        final style = TextStyle(
          color: _nodeColor(node.type),
          fontSize: 8.0,
          fontWeight: FontWeight.w500,
          height: 1.05,
        );
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: 80);
        final width = math.min(painter.width + 7, 86.0);
        const height = 14.0;
        final belowTop = position.dy + 10;
        final aboveTop = position.dy - 10 - height;
        var rect = clampRect(position.dx - width / 2, belowTop, width, height);
        if (collides(rect)) {
          final alternate = clampRect(
            position.dx - width / 2,
            belowTop == position.dy + 10 ? aboveTop : belowTop,
            width,
            height,
          );
          if (!collides(alternate)) {
            rect = alternate;
          } else {
            continue;
          }
        }
        placed.add(rect);
        result[node.key] = _NodeLabelLayout(
          text: text,
          rect: rect,
          color: _nodeColor(node.type),
          micro: true,
          opacity: 0.46,
        );
        continue;
      }
      final center = Offset(
        position.dx.clamp(4.0, math.max(4.0, viewport.width - 4)),
        (position.dy + 13).clamp(4.0, math.max(4.0, viewport.height - 4)),
      );
      final rect = Rect.fromCenter(center: center, width: 7, height: 7);
      placed.add(rect);
      result[node.key] = _NodeLabelLayout(
        text: '',
        rect: rect,
        color: _nodeColor(node.type),
        compact: true,
        opacity: 0.50,
      );
      continue;
    }
    final text = _shortNodeLabel(node.name, maxChars: forced ? 28 : 16);
    final style = TextStyle(
      color: _nodeColor(node.type),
      fontSize: 9.5,
      fontWeight: FontWeight.w600,
    );
    final maxTextWidth = forced
        ? math.max(40.0, math.min(200.0, viewport.width - 24))
        : 96.0;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxTextWidth);
    final width = math.min(
      painter.width + 10,
      forced ? viewport.width - 12 : 106.0,
    );
    const height = 18.0;
    final belowTop = position.dy + 11;
    final aboveTop = position.dy - 11 - height;
    var top = belowTop;
    if (top + height > viewport.height - 4) top = aboveTop;
    var rect = clampRect(position.dx - width / 2, top, width, height);
    if (collides(rect)) {
      final alternateTop = top == belowTop ? aboveTop : belowTop;
      final alternate = clampRect(
        position.dx - width / 2,
        alternateTop,
        width,
        height,
      );
      if (!collides(alternate)) {
        rect = alternate;
      } else if (!forced) {
        continue;
      }
    }
    placed.add(rect);
    result[node.key] = _NodeLabelLayout(
      text: text,
      rect: rect,
      color: _nodeColor(node.type),
    );
  }
  return result;
}

class _StartBackdropPainter extends CustomPainter {
  const _StartBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF070D1A), _startBackground, Color(0xFF02040A)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    final center = Offset(size.width / 2, size.height * 0.42);
    final glowRadius = math.max(size.width, size.height) * 0.62;
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            IsekaiColors.cyan.withValues(alpha: 0.10),
            _startViolet.withValues(alpha: 0.05),
            Colors.transparent,
          ],
          stops: const [0, 0.48, 1],
        ).createShader(Rect.fromCircle(center: center, radius: glowRadius)),
    );
    final vignetteRadius = math.max(size.width, size.height) * 0.86;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.transparent,
            Colors.transparent,
            Colors.black.withValues(alpha: 0.52),
          ],
          stops: const [0, 0.56, 1],
        ).createShader(Rect.fromCircle(center: center, radius: vignetteRadius)),
    );
  }

  @override
  bool shouldRepaint(covariant _StartBackdropPainter oldDelegate) => false;
}

int _stableHash(String value) {
  var hash = 0;
  for (final unit in value.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash;
}

double _edgeBend(String from, String to) {
  final hash = _stableHash('$from|$to');
  return ((hash % 17) - 8) / 8 * 0.10;
}

class _StartGraphPainter extends CustomPainter {
  _StartGraphPainter({
    required this.nodes,
    required this.edges,
    required this.neighbors,
    required this.projected,
    required this.view,
    required this.selectedKey,
    required this.focusedKey,
    required this.pulse,
  }) : super(repaint: pulse);

  final List<_GraphNode> nodes;
  final List<_GraphEdge> edges;
  final Map<String, Set<String>> neighbors;
  final Map<String, _ProjectedPoint> projected;
  final _GraphView view;
  final String? selectedKey;
  final String? focusedKey;
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final pulseValue = pulse.value;
    final nodeByKey = {for (final node in nodes) node.key: node};
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _paintHalo(canvas, size);
    _paintBrain(canvas);
    _paintBrainMesh(canvas, pulseValue);
    _paintNodeConnectors(canvas);
    _paintMesh(canvas, nodeByKey);
    _paintEdges(canvas, nodeByKey);
    _paintNodes(canvas, pulseValue);
    canvas.restore();
  }

  void _paintHalo(Canvas canvas, Size size) {
    final center =
        view.project(0, 0, 0)?.offset ??
        Offset(size.width / 2, size.height / 2);
    final radius =
        math.min(size.width, size.height) * 0.46 * view.scale.clamp(0.7, 1.6);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            IsekaiColors.cyan.withValues(alpha: 0.11),
            _startViolet.withValues(alpha: 0.045),
            Colors.transparent,
          ],
          stops: const [0, 0.52, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final coreRadius = radius * 0.54;
    canvas.drawCircle(
      center,
      coreRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            IsekaiColors.goldSoft.withValues(alpha: 0.11),
            IsekaiColors.cyan.withValues(alpha: 0.045),
            Colors.transparent,
          ],
          stops: const [0, 0.42, 1],
        ).createShader(Rect.fromCircle(center: center, radius: coreRadius)),
    );
  }

  ({Path path, double fade})? _curve3D(
    double ax,
    double ay,
    double az,
    double bx,
    double by,
    double bz, {
    double bend = 0,
    double lift = 0,
    double radialBoost = 1,
  }) {
    final a = view.project(ax, ay, az, radialBoost: radialBoost);
    final b = view.project(bx, by, bz, radialBoost: radialBoost);
    if (a == null || b == null) return null;
    final delta = Offset(bx - ax, by - ay);
    final length = delta.distance;
    var controlX = (ax + bx) / 2;
    var controlY = (ay + by) / 2;
    if (length > 0 && bend != 0) {
      final normal = Offset(-delta.dy / length, delta.dx / length);
      controlX += normal.dx * length * bend;
      controlY += normal.dy * length * bend;
    }
    final control = view.project(
      controlX,
      controlY,
      (az + bz) / 2 + lift,
      radialBoost: radialBoost,
    );
    if (control == null) return null;
    final path = Path()
      ..moveTo(a.offset.dx, a.offset.dy)
      ..quadraticBezierTo(
        control.offset.dx,
        control.offset.dy,
        b.offset.dx,
        b.offset.dy,
      );
    final fade = view.fadeForDepth((a.depth + b.depth + control.depth) / 3);
    return (path: path, fade: fade);
  }

  void _paintBrainMesh(Canvas canvas, double pulseValue) {
    final mesh = _BrainMesh.instance;
    final points = mesh.points;
    final projectedPoints = <_ProjectedPoint?>[
      for (final point in points) view.project(point.x, point.y, point.z),
    ];
    final core = view.project(
      _BrainMesh.coreX,
      _BrainMesh.coreY,
      _BrainMesh.coreZ,
    );
    if (core != null) {
      final fiberEntries =
          <({Path path, double depth, double fade, int index})>[];
      for (var i = 0; i < mesh.fibers.length; i++) {
        final targetIndex = mesh.fibers[i];
        final target = points[targetIndex];
        final projected = projectedPoints[targetIndex];
        if (projected == null) continue;
        final curve = _curve3D(
          _BrainMesh.coreX,
          _BrainMesh.coreY,
          _BrainMesh.coreZ,
          target.x,
          target.y,
          target.z,
          bend: ((i % 5) - 2) * 0.018,
          lift: 0.03,
          radialBoost: 0.9,
        );
        if (curve == null) continue;
        fiberEntries.add((
          path: curve.path,
          depth: projected.depth,
          fade: curve.fade,
          index: i,
        ));
      }
      fiberEntries.sort((a, b) => b.depth.compareTo(a.depth));
      final fiberPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.50
        ..strokeCap = StrokeCap.round;
      for (final fiber in fiberEntries) {
        final color = fiber.index % 3 == 0
            ? IsekaiColors.goldSoft
            : IsekaiColors.cyan;
        canvas.drawPath(
          fiber.path,
          fiberPaint..color = color.withValues(alpha: 0.085 * fiber.fade),
        );
      }
    }
    final edges = <({int a, int b, double depth, double fade})>[];
    for (final edge in mesh.edges) {
      final a = projectedPoints[edge.a];
      final b = projectedPoints[edge.b];
      if (a == null || b == null) continue;
      final depth = (a.depth + b.depth) / 2;
      edges.add((
        a: edge.a,
        b: edge.b,
        depth: depth,
        fade: view.fadeForDepth(depth),
      ));
    }
    edges.sort((a, b) => b.depth.compareTo(a.depth));
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.50
      ..strokeCap = StrokeCap.round;
    for (final edge in edges) {
      final a = projectedPoints[edge.a]!;
      final b = projectedPoints[edge.b]!;
      final kindA = points[edge.a].kind;
      final kindB = points[edge.b].kind;
      final kind = kindA == 1 || kindB == 1
          ? 1
          : kindA == 2 || kindB == 2
          ? 2
          : 0;
      final color = kind == 1
          ? _startNote
          : kind == 2
          ? IsekaiColors.goldSoft
          : IsekaiColors.cyan;
      final baseAlpha = kind == 1
          ? 0.075
          : kind == 2
          ? 0.070
          : 0.085;
      canvas.drawLine(
        a.offset,
        b.offset,
        edgePaint..color = color.withValues(alpha: baseAlpha * edge.fade),
      );
    }
    final order = List<int>.generate(points.length, (i) => i)
      ..sort((a, b) {
        final pa = projectedPoints[a];
        final pb = projectedPoints[b];
        if (pa == null && pb == null) return 0;
        if (pa == null) return 1;
        if (pb == null) return -1;
        return pb.depth.compareTo(pa.depth);
      });
    final dotPaint = Paint();
    final haloPaint = Paint()..style = PaintingStyle.stroke;
    for (final index in order) {
      final p = projectedPoints[index];
      if (p == null) continue;
      final point = points[index];
      final color = point.kind == 1
          ? _startNote
          : point.kind == 2
          ? IsekaiColors.goldSoft
          : IsekaiColors.cyan;
      final sizeFactor = view.sizeForDepth(p.depth);
      final radius = (point.kind == 0 ? 1.3 : 1.1) * sizeFactor;
      final alpha = p.fade;
      if (index % 6 == 0) {
        canvas.drawCircle(
          p.offset,
          radius + 2.0,
          haloPaint
            ..strokeWidth = 0.5
            ..color = color.withValues(alpha: 0.075 * alpha),
        );
      }
      canvas.drawCircle(
        p.offset,
        radius + 1.6,
        dotPaint..color = color.withValues(alpha: 0.055 * alpha),
      );
      canvas.drawCircle(
        p.offset,
        radius,
        dotPaint..color = color.withValues(alpha: 0.30 * alpha),
      );
    }
    if (core != null) {
      final sizeFactor = view.sizeForDepth(core.depth);
      final glowRadius = 18 * sizeFactor;
      canvas.drawCircle(
        core.offset,
        glowRadius,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  IsekaiColors.goldSoft.withValues(
                    alpha: 0.08 + pulseValue * 0.03,
                  ),
                  IsekaiColors.cyan.withValues(alpha: 0.03),
                  Colors.transparent,
                ],
                stops: const [0, 0.45, 1],
              ).createShader(
                Rect.fromCircle(center: core.offset, radius: glowRadius),
              ),
      );
      canvas.drawCircle(
        core.offset,
        1.7 * sizeFactor,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.42 + pulseValue * 0.12),
      );
    }
  }

  void _paintNodeConnectors(Canvas canvas) {
    final meshPoints = _BrainMesh.instance.points;
    for (final node in nodes) {
      if (projected[node.key] == null) continue;
      final meshPoint = meshPoints[node.meshIndex];
      final curve = _curve3D(
        node.nx,
        node.ny,
        node.nz,
        meshPoint.x,
        meshPoint.y,
        meshPoint.z,
        bend: 0.03,
        lift: 0.05,
      );
      if (curve == null) continue;
      final active = node.key == selectedKey || node.key == focusedKey;
      final color = _nodeColor(node.type);
      final alpha = (active ? 0.42 : 0.12) * curve.fade;
      canvas.drawPath(
        curve.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 3.2 : 1.5
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: alpha * 0.16),
      );
      canvas.drawPath(
        curve.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 0.95 : 0.55
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  void _paintBrain(Canvas canvas) {
    final size = view.viewport;
    final origin =
        view.project(0, 0, 0)?.offset ??
        Offset(size.width / 2, size.height / 2);
    final unit = math.min(size.width * 0.27, size.height * 0.30) * view.scale;
    if (unit <= 0) return;
    final center = origin + Offset(0, -0.02 * unit);
    final yawRad = view.yaw * math.pi / 180;
    final pitchRad = view.pitch * math.pi / 180;
    final turn = math.sin(yawRad);
    final tilt = math.sin(pitchRad);
    final horizontal = 1 - 0.11 * turn.abs();
    final vertical = 1 + 0.025 * tilt;
    final rotation = -0.028 * tilt + 0.012 * turn;

    final cerebrum = _buildCerebrumSilhouette(size, center, unit);
    final sulci = _buildCortexSulci(
      size,
      center + Offset(-turn * unit * 0.028, tilt * unit * 0.018),
      unit,
    );
    final cerebellumCenter =
        center + Offset(-turn * unit * 0.045, tilt * unit * 0.012);
    final cerebellum = _buildCerebellumPath(size, cerebellumCenter, unit);
    final striations = _buildCerebellumStriations(size, cerebellumCenter, unit);
    final brainstem = _buildBrainstemPath(
      size,
      center + Offset(-turn * unit * 0.018, 0),
      unit,
    );
    if (cerebrum.getBounds().isEmpty) return;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(horizontal, vertical);
    canvas.translate(-center.dx, -center.dy);

    final cerebrumBounds = cerebrum.getBounds();
    canvas.drawPath(
      cerebrum,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            IsekaiColors.cyan.withValues(alpha: 0.11),
            _startViolet.withValues(alpha: 0.07),
            IsekaiColors.goldSoft.withValues(alpha: 0.035),
          ],
          stops: const [0, 0.56, 1],
        ).createShader(cerebrumBounds),
    );

    canvas.save();
    canvas.clipPath(cerebrum);
    for (final sulcus in sulci) {
      canvas.drawPath(
        sulcus.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = sulcus.haloWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = sulcus.color.withValues(alpha: sulcus.haloAlpha),
      );
      canvas.drawPath(
        sulcus.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = sulcus.width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = sulcus.color.withValues(alpha: sulcus.alpha),
      );
    }
    canvas.restore();

    canvas.drawPath(
      cerebrum,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = IsekaiColors.cyan.withValues(alpha: 0.10),
    );
    canvas.drawPath(
      cerebrum,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = IsekaiColors.cyan.withValues(alpha: 0.62),
    );

    final cerebellumBounds = cerebellum.getBounds();
    if (!cerebellumBounds.isEmpty) {
      canvas.drawPath(
        cerebellum,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              IsekaiColors.cyan.withValues(alpha: 0.12),
              _startNote.withValues(alpha: 0.10),
              _startViolet.withValues(alpha: 0.04),
            ],
            stops: const [0, 0.52, 1],
          ).createShader(cerebellumBounds),
      );
      canvas.save();
      canvas.clipPath(cerebellum);
      for (var i = 0; i < striations.length; i++) {
        final stripe = striations[i].path;
        final alpha = 0.28 + i * 0.033;
        final color = Color.lerp(
          IsekaiColors.cyan,
          _startViolet,
          0.25 + (i % 2) * 0.22,
        )!;
        canvas.drawPath(
          stripe,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: alpha),
        );
      }
      canvas.restore();
      canvas.drawPath(
        cerebellum,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = _startNote.withValues(alpha: 0.08),
      );
      canvas.drawPath(
        cerebellum,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.90
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Color.lerp(
            IsekaiColors.cyan,
            _startNote,
            0.45,
          )!.withValues(alpha: 0.40),
      );
    }

    final brainstemBounds = brainstem.getBounds();
    if (!brainstemBounds.isEmpty) {
      canvas.drawPath(
        brainstem,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              IsekaiColors.goldSoft.withValues(alpha: 0.16),
              IsekaiColors.cyan.withValues(alpha: 0.06),
              _startViolet.withValues(alpha: 0.02),
            ],
            stops: const [0, 0.46, 1],
          ).createShader(brainstemBounds),
      );
      canvas.drawPath(
        brainstem,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = IsekaiColors.goldSoft.withValues(alpha: 0.10),
      );
      canvas.drawPath(
        brainstem,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = IsekaiColors.goldSoft.withValues(alpha: 0.45),
      );
    }

    canvas.restore();
  }

  Path _buildCerebrumSilhouette(Size s, Offset center, double unit) {
    if (s.isEmpty) return Path();
    Offset p(double x, double y) =>
        Offset(center.dx + x * unit, center.dy + y * unit);
    final path = Path()..moveTo(p(-0.92, 0.08).dx, p(-0.92, 0.08).dy);
    void cubic(
      double c1x,
      double c1y,
      double c2x,
      double c2y,
      double ex,
      double ey,
    ) {
      final c1 = p(c1x, c1y);
      final c2 = p(c2x, c2y);
      final end = p(ex, ey);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
    }

    cubic(-1.02, -0.12, -0.88, -0.48, -0.62, -0.58);
    cubic(-0.53, -0.65, -0.46, -0.60, -0.38, -0.66);
    cubic(-0.29, -0.70, -0.21, -0.64, -0.12, -0.67);
    cubic(0.00, -0.69, 0.07, -0.61, 0.14, -0.63);
    cubic(0.23, -0.66, 0.30, -0.58, 0.38, -0.56);
    cubic(0.62, -0.56, 0.86, -0.34, 0.90, -0.02);
    cubic(0.93, 0.14, 0.80, 0.28, 0.62, 0.34);
    cubic(0.48, 0.23, 0.24, 0.22, 0.10, 0.32);
    cubic(-0.05, 0.37, -0.25, 0.43, -0.42, 0.42);
    cubic(-0.62, 0.42, -0.88, 0.28, -0.92, 0.08);
    return path..close();
  }

  Path _buildCerebellumPath(Size s, Offset center, double unit) {
    if (s.isEmpty) return Path();
    Offset p(double x, double y) =>
        Offset(center.dx + x * unit, center.dy + y * unit);
    final path = Path()..moveTo(p(0.10, 0.28).dx, p(0.10, 0.28).dy);
    void cubic(
      double c1x,
      double c1y,
      double c2x,
      double c2y,
      double ex,
      double ey,
    ) {
      final c1 = p(c1x, c1y);
      final c2 = p(c2x, c2y);
      final end = p(ex, ey);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
    }

    cubic(0.24, 0.22, 0.50, 0.22, 0.64, 0.30);
    cubic(0.70, 0.35, 0.69, 0.50, 0.60, 0.55);
    cubic(0.50, 0.68, 0.32, 0.68, 0.22, 0.63);
    cubic(0.08, 0.54, 0.06, 0.38, 0.10, 0.28);
    return path..close();
  }

  List<({Path path})> _buildCerebellumStriations(
    Size s,
    Offset center,
    double unit,
  ) {
    if (s.isEmpty) return const <({Path path})>[];
    Offset p(double x, double y) =>
        Offset(center.dx + x * unit, center.dy + y * unit);
    final result = <({Path path})>[];
    for (var i = 0; i < 7; i++) {
      final y = 0.335 + i * 0.041;
      final start = p(0.14, y + 0.008);
      final c1 = p(0.27, y + 0.055);
      final c2 = p(0.47, y + 0.060);
      final end = p(0.64, y + 0.018);
      result.add((
        path: Path()
          ..moveTo(start.dx, start.dy)
          ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy),
      ));
    }
    return result;
  }

  Path _buildBrainstemPath(Size s, Offset center, double unit) {
    if (s.isEmpty) return Path();
    Offset p(double x, double y) =>
        Offset(center.dx + x * unit, center.dy + y * unit);
    final path = Path()..moveTo(p(-0.04, 0.28).dx, p(-0.04, 0.28).dy);
    void cubic(
      double c1x,
      double c1y,
      double c2x,
      double c2y,
      double ex,
      double ey,
    ) {
      final c1 = p(c1x, c1y);
      final c2 = p(c2x, c2y);
      final end = p(ex, ey);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
    }

    cubic(-0.10, 0.34, -0.09, 0.43, -0.07, 0.50);
    cubic(-0.06, 0.60, -0.04, 0.71, -0.02, 0.79);
    cubic(0.00, 0.82, 0.06, 0.82, 0.09, 0.78);
    cubic(0.12, 0.69, 0.13, 0.56, 0.14, 0.46);
    cubic(0.15, 0.40, 0.15, 0.32, 0.08, 0.27);
    cubic(0.04, 0.24, 0.00, 0.24, -0.04, 0.28);
    return path..close();
  }

  List<_BrainSulcus> _buildCortexSulci(Size s, Offset center, double unit) {
    if (s.isEmpty) return const <_BrainSulcus>[];
    Offset p(double x, double y) =>
        Offset(center.dx + x * unit, center.dy + y * unit);

    Path cubicPath(List<Offset> normalized) {
      final first = p(normalized.first.dx, normalized.first.dy);
      final path = Path()..moveTo(first.dx, first.dy);
      for (var i = 1; i + 2 < normalized.length; i += 3) {
        final c1 = p(normalized[i].dx, normalized[i].dy);
        final c2 = p(normalized[i + 1].dx, normalized[i + 1].dy);
        final end = p(normalized[i + 2].dx, normalized[i + 2].dy);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
      }
      return path;
    }

    final result = <_BrainSulcus>[
      _BrainSulcus(
        path: cubicPath(const [
          Offset(-0.78, 0.14),
          Offset(-0.58, 0.04),
          Offset(-0.32, 0.10),
          Offset(-0.08, 0.02),
          Offset(0.00, -0.02),
          Offset(0.07, -0.03),
          Offset(0.12, -0.02),
        ]),
        color: IsekaiColors.cyan,
        width: 1.4,
        alpha: 0.55,
        haloWidth: 4.2,
        haloAlpha: 0.08,
      ),
      _BrainSulcus(
        path: cubicPath(const [
          Offset(-0.04, -0.58),
          Offset(-0.11, -0.42),
          Offset(-0.03, -0.28),
          Offset(-0.10, -0.16),
          Offset(-0.15, -0.10),
          Offset(-0.15, -0.05),
          Offset(-0.18, -0.02),
        ]),
        color: IsekaiColors.goldSoft,
        width: 1.2,
        alpha: 0.42,
        haloWidth: 3.8,
        haloAlpha: 0.07,
      ),
    ];

    const gyri = <List<Offset>>[
      [
        Offset(-0.86, -0.32),
        Offset(-0.80, -0.46),
        Offset(-0.66, -0.46),
        Offset(-0.58, -0.36),
        Offset(-0.50, -0.26),
        Offset(-0.56, -0.14),
        Offset(-0.48, -0.04),
      ],
      [
        Offset(-0.84, -0.10),
        Offset(-0.72, -0.22),
        Offset(-0.62, -0.16),
        Offset(-0.56, -0.06),
        Offset(-0.50, 0.04),
        Offset(-0.58, 0.14),
        Offset(-0.52, 0.20),
      ],
      [
        Offset(-0.74, 0.06),
        Offset(-0.66, -0.02),
        Offset(-0.58, 0.04),
        Offset(-0.52, 0.12),
      ],
      [
        Offset(-0.50, -0.52),
        Offset(-0.42, -0.38),
        Offset(-0.34, -0.42),
        Offset(-0.28, -0.28),
        Offset(-0.22, -0.16),
        Offset(-0.30, -0.10),
        Offset(-0.22, -0.02),
      ],
      [
        Offset(-0.30, -0.58),
        Offset(-0.24, -0.44),
        Offset(-0.16, -0.46),
        Offset(-0.12, -0.34),
        Offset(-0.08, -0.22),
        Offset(-0.16, -0.16),
        Offset(-0.10, -0.06),
      ],
      [
        Offset(-0.02, -0.56),
        Offset(0.04, -0.42),
        Offset(0.12, -0.44),
        Offset(0.18, -0.32),
        Offset(0.22, -0.22),
        Offset(0.16, -0.14),
        Offset(0.22, -0.08),
      ],
      [
        Offset(0.32, -0.46),
        Offset(0.40, -0.34),
        Offset(0.48, -0.38),
        Offset(0.56, -0.26),
        Offset(0.62, -0.18),
        Offset(0.56, -0.08),
        Offset(0.64, 0.02),
      ],
      [
        Offset(0.46, -0.16),
        Offset(0.54, -0.08),
        Offset(0.62, -0.12),
        Offset(0.70, -0.02),
        Offset(0.76, 0.06),
        Offset(0.70, 0.16),
        Offset(0.74, 0.24),
      ],
      [
        Offset(0.30, -0.02),
        Offset(0.38, -0.10),
        Offset(0.46, -0.04),
        Offset(0.54, 0.04),
        Offset(0.62, 0.12),
        Offset(0.56, 0.22),
        Offset(0.60, 0.28),
      ],
      [
        Offset(-0.68, 0.22),
        Offset(-0.54, 0.28),
        Offset(-0.46, 0.20),
        Offset(-0.32, 0.28),
        Offset(-0.18, 0.34),
        Offset(-0.06, 0.26),
        Offset(0.10, 0.32),
      ],
      [
        Offset(-0.52, 0.34),
        Offset(-0.40, 0.30),
        Offset(-0.32, 0.38),
        Offset(-0.18, 0.34),
        Offset(-0.06, 0.30),
        Offset(0.04, 0.38),
        Offset(0.20, 0.34),
      ],
      [
        Offset(-0.26, 0.16),
        Offset(-0.18, 0.24),
        Offset(-0.10, 0.18),
        Offset(0.00, 0.24),
        Offset(0.10, 0.30),
        Offset(0.18, 0.22),
        Offset(0.28, 0.28),
      ],
    ];
    for (var i = 0; i < gyri.length; i++) {
      result.add(
        _BrainSulcus(
          path: cubicPath(gyri[i]),
          color: i.isEven
              ? IsekaiColors.cyan
              : Color.lerp(IsekaiColors.cyan, _startViolet, 0.45)!,
          width: 0.85,
          alpha: 0.22 + (i % 5) * 0.04,
          haloWidth: 3.5,
          haloAlpha: 0.08,
        ),
      );
    }
    return result;
  }

  void _paintMesh(Canvas canvas, Map<String, _GraphNode> nodeByKey) {
    if (nodes.length < 2) return;
    final meshPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.55
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < nodes.length; i++) {
      final a = nodes[i];
      if (projected[a.key] == null) continue;
      final distances = <MapEntry<int, double>>[];
      for (var j = 0; j < nodes.length; j++) {
        if (i == j) continue;
        final b = nodes[j];
        if (projected[b.key] == null) continue;
        final dx = a.nx - b.nx;
        final dy = (a.ny - b.ny) * view.yStretch;
        final dz = a.nz - b.nz;
        distances.add(MapEntry(j, dx * dx + dy * dy + dz * dz));
      }
      distances.sort((first, second) => first.value.compareTo(second.value));
      final limit = math.min(2, distances.length);
      for (var k = 0; k < limit; k++) {
        final j = distances[k].key;
        if (j < i) continue;
        final b = nodeByKey[nodes[j].key];
        if (b == null) continue;
        final bend = ((i * 7 + j * 13) % 9 - 4) * 0.018;
        final curve = _curve3D(
          a.nx,
          a.ny,
          a.nz,
          b.nx,
          b.ny,
          b.nz,
          bend: bend,
          lift: 0.04,
        );
        if (curve == null) continue;
        canvas.drawPath(
          curve.path,
          meshPaint
            ..color = IsekaiColors.cyan.withValues(alpha: 0.055 * curve.fade),
        );
      }
    }
  }

  void _paintEdges(Canvas canvas, Map<String, _GraphNode> nodeByKey) {
    final emphasisKey = focusedKey ?? selectedKey;
    final activeNeighbors = emphasisKey == null
        ? const <String>{}
        : (neighbors[emphasisKey] ?? const <String>{});
    final resting = emphasisKey == null && view.scale < _startFullLabelScale;
    for (final edge in edges) {
      final from = nodeByKey[edge.from];
      final to = nodeByKey[edge.to];
      if (from == null || to == null) continue;
      final curve = _curve3D(
        from.nx,
        from.ny,
        from.nz,
        to.nx,
        to.ny,
        to.nz,
        bend: _edgeBend(edge.from, edge.to),
        lift: 0.06,
      );
      if (curve == null) continue;
      final active =
          emphasisKey == null ||
          edge.from == emphasisKey ||
          edge.to == emphasisKey ||
          (activeNeighbors.contains(edge.from) &&
              activeNeighbors.contains(edge.to));
      final color =
          edge.from.startsWith('structure_') || edge.to.startsWith('structure_')
          ? IsekaiColors.gold
          : edge.from.startsWith('note_') || edge.to.startsWith('note_')
          ? _startNote
          : IsekaiColors.cyan;
      final alpha =
          (emphasisKey == null
              ? (resting ? 0.12 : 0.32)
              : active
              ? 0.62
              : 0.07) *
          curve.fade;
      final glowWidth = emphasisKey == null
          ? (resting ? 2.0 : 3.2)
          : active
          ? 5.5
          : 2.4;
      final mainWidth = emphasisKey == null
          ? (resting ? 0.72 : 1.0)
          : active
          ? 1.35
          : 0.75;
      canvas.drawPath(
        curve.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = glowWidth
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: alpha * 0.16),
      );
      canvas.drawPath(
        curve.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = mainWidth
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  void _paintNodes(Canvas canvas, double pulseValue) {
    final emphasisKey = focusedKey ?? selectedKey;
    final resting = emphasisKey == null && view.scale < _startFullLabelScale;
    final focusedNeighbors = focusedKey == null
        ? const <String>{}
        : (neighbors[focusedKey] ?? const <String>{});
    final visible = <({_GraphNode node, _ProjectedPoint point})>[];
    for (final node in nodes) {
      final point = projected[node.key];
      if (point == null) continue;
      visible.add((node: node, point: point));
    }
    visible.sort((a, b) {
      final byDepth = b.point.depth.compareTo(a.point.depth);
      if (byDepth != 0) return byDepth;
      int priority(_GraphNode node) =>
          node.key == selectedKey || node.key == focusedKey ? 1 : 0;
      return priority(a.node).compareTo(priority(b.node));
    });
    for (final entry in visible) {
      final node = entry.node;
      final point = entry.point;
      final position = point.offset;
      final fade = point.fade;
      final sizeFactor = view.sizeForDepth(point.depth);
      final isSelected = node.key == selectedKey;
      final isFocused = node.key == focusedKey;
      final inFocus =
          focusedKey == null ||
          isFocused ||
          focusedNeighbors.contains(node.key);
      final alpha = (inFocus ? (resting ? 0.82 : 1.0) : 0.22) * fade;
      final color = _nodeColor(node.type);
      final radius =
          switch (node.type) {
            'structure' => 8.5,
            'scene' => 7.2,
            _ => 6.2,
          } *
          sizeFactor *
          (resting ? 0.90 : 1.0);
      final glow = resting
          ? (node.highlighted ? 0.065 + pulseValue * 0.025 : 0.035)
          : (node.highlighted ? 0.18 + pulseValue * 0.08 : 0.11);
      final outerExtra = resting
          ? (node.highlighted ? 5.2 : 3.8)
          : (node.highlighted ? 11 + pulseValue * 4 : 9);
      final innerExtra = resting ? 2.1 : 4.5;
      canvas.drawCircle(
        position,
        radius + outerExtra * sizeFactor,
        Paint()..color = color.withValues(alpha: glow * 0.55 * alpha),
      );
      canvas.drawCircle(
        position,
        radius + innerExtra * sizeFactor,
        Paint()..color = color.withValues(alpha: glow * alpha),
      );
      if (node.highlighted && inFocus) {
        canvas.drawCircle(
          position,
          radius + (resting ? 2.6 : 4 + pulseValue * 1.6) * sizeFactor,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = resting ? 0.7 : 1
            ..color = color.withValues(
              alpha: resting
                  ? 0.18 + pulseValue * 0.08
                  : 0.34 + pulseValue * 0.22,
            ),
        );
      }
      if (isSelected || isFocused) {
        canvas.drawCircle(
          position,
          radius + 7.5 * sizeFactor,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = IsekaiColors.goldSoft.withValues(alpha: 0.88 * fade),
        );
        canvas.drawCircle(
          position,
          radius + 10.5 * sizeFactor,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.7
            ..color = IsekaiColors.goldSoft.withValues(alpha: 0.28 * fade),
        );
      }
      canvas.drawCircle(
        position,
        radius + 2.2 * sizeFactor,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = color.withValues(alpha: 0.45 * alpha),
      );
      canvas.drawCircle(
        position,
        radius,
        Paint()..color = color.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        position + Offset(-radius * 0.28, -radius * 0.28),
        radius * 0.32,
        Paint()..color = Colors.white.withValues(alpha: 0.45 * alpha),
      );
      canvas.drawCircle(
        position,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _startBackground.withValues(alpha: 0.85 * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StartGraphPainter oldDelegate) {
    return oldDelegate.nodes != nodes ||
        oldDelegate.edges != edges ||
        oldDelegate.neighbors != neighbors ||
        oldDelegate.projected != projected ||
        oldDelegate.view.viewport != view.viewport ||
        oldDelegate.view.scale != view.scale ||
        oldDelegate.view.pan != view.pan ||
        oldDelegate.view.yaw != view.yaw ||
        oldDelegate.view.pitch != view.pitch ||
        oldDelegate.selectedKey != selectedKey ||
        oldDelegate.focusedKey != focusedKey;
  }
}

class _BrainPoint {
  const _BrainPoint(this.x, this.y, this.z, {this.kind = 0});

  final double x;
  final double y;
  final double z;
  final int kind;
}

class _BrainSulcus {
  const _BrainSulcus({
    required this.path,
    required this.color,
    required this.width,
    required this.alpha,
    required this.haloWidth,
    required this.haloAlpha,
  });

  final Path path;
  final Color color;
  final double width;
  final double alpha;
  final double haloWidth;
  final double haloAlpha;
}

class _BrainMesh {
  _BrainMesh._(this.points, this.edges, this.fibers);

  static final _BrainMesh instance = _create();

  static const double coreX = 0;
  static const double coreY = -0.06;
  static const double coreZ = 0;

  final List<_BrainPoint> points;
  final List<({int a, int b})> edges;
  final List<int> fibers;

  static _BrainMesh _create() {
    final points = _buildPoints();
    return _BrainMesh._(points, _buildEdges(points), _buildFibers(points));
  }

  static List<_BrainPoint> _buildPoints() {
    const goldenAngle = 2.399963229728653;
    final points = <_BrainPoint>[];
    for (final side in const [-1.0, 1.0]) {
      const cortexCount = 64;
      for (var i = 0; i < cortexCount; i++) {
        final t = (i + 0.5) / cortexCount;
        final u = 1 - 2 * t;
        final s = math.sqrt(math.max(0.0, 1 - u * u));
        final theta = i * goldenAngle + (side > 0 ? 0.65 : 0);
        final dx = s * math.cos(theta);
        final dy = u;
        final dz = s * math.sin(theta);
        final gyri =
            1 +
            0.05 * math.sin(u * 9 + side * 1.4) +
            0.045 * math.cos(theta * 5 + side * 0.8);
        points.add(
          _BrainPoint(
            side * 0.27 + dx * 0.37 * gyri,
            -0.10 + dy * 0.44 * gyri,
            dz * 0.48 * gyri,
          ),
        );
      }
      for (var i = 0; i < 10; i++) {
        final theta = (i + 0.5) / 10 * math.pi * 2;
        final u = i.isEven ? -0.25 : 0.25;
        final s = math.sqrt(math.max(0.0, 1 - u * u));
        points.add(
          _BrainPoint(
            side * 0.41 + s * math.cos(theta) * 0.16,
            0.10 + u * 0.18,
            0.08 + s * math.sin(theta) * 0.24,
          ),
        );
      }
      for (var band = 0; band < 3; band++) {
        final y = 0.34 + band * 0.065;
        for (var j = 0; j < 4; j++) {
          final theta = j * math.pi / 2 + (band.isOdd ? 0.35 : 0.0);
          final radius = band == 1 ? 1.0 : 0.86;
          points.add(
            _BrainPoint(
              side * 0.15 + math.cos(theta) * 0.16 * radius,
              y,
              0.22 + math.sin(theta) * 0.17 * radius,
              kind: 1,
            ),
          );
        }
      }
    }
    for (var i = 0; i < 10; i++) {
      final t = i / 9;
      final angle = i * goldenAngle;
      final radius = 0.075 * (1 - t * 0.35);
      points.add(
        _BrainPoint(
          math.cos(angle) * radius,
          0.30 + t * 0.44,
          math.sin(angle) * radius * 0.8 - 0.02,
          kind: 2,
        ),
      );
    }
    return points;
  }

  static List<({int a, int b})> _buildEdges(List<_BrainPoint> points) {
    final seen = <int>{};
    final edges = <({int a, int b})>[];
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final candidates = <MapEntry<int, double>>[];
      for (var j = 0; j < points.length; j++) {
        if (i == j) continue;
        final b = points[j];
        final dx = a.x - b.x;
        final dy = a.y - b.y;
        final dz = a.z - b.z;
        candidates.add(MapEntry(j, dx * dx + dy * dy + dz * dz));
      }
      candidates.sort((first, second) => first.value.compareTo(second.value));
      final limit = math.min(3, candidates.length);
      for (var k = 0; k < limit; k++) {
        final j = candidates[k].key;
        if (math.sqrt(candidates[k].value) > 0.30) continue;
        final lo = math.min(i, j);
        final hi = math.max(i, j);
        final key = lo * 100000 + hi;
        if (!seen.add(key)) continue;
        edges.add((a: lo, b: hi));
      }
    }
    return edges;
  }

  static List<int> _buildFibers(List<_BrainPoint> points) {
    final fibers = <int>[];
    for (var i = 0; i < points.length; i += 4) {
      if (points[i].kind != 2) fibers.add(i);
    }
    return fibers;
  }

  int nearestPoint(double x, double y, double z) {
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final dx = x - point.x;
      final dy = y - point.y;
      final dz = z - point.z;
      final distance = dx * dx + dy * dy + dz * dz;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return best;
  }
}
