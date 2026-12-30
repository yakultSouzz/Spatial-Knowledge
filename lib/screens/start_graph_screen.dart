import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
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

const Color _startBackground = Color(0xFF050912);
const Color _startPanel = Color(0xFF0C1426);
const Color _startPanelHigh = Color(0xFF121D35);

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
  double _gestureStartScale = 1.0;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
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
        continue;
      }
      final angle = i * 2.399963229728653 - math.pi / 2;
      final radius = math.sqrt((i + 0.5) / count) * 0.78;
      nodes[i].nx = (math.cos(angle) * radius).clamp(-0.9, 0.9);
      nodes[i].ny = (math.sin(angle) * radius * 0.78).clamp(-0.72, 0.72);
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
      final base = _graphPoint(
        _viewport,
        node.nx,
        node.ny,
        newScale,
        Offset.zero,
      );
      offset = Offset(
        _viewport.width / 2 - base.dx,
        _viewport.height / 2 - base.dy,
      );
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
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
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
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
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
                    icon: const Icon(Icons.refresh, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              child: _SummaryRow(
                structures: data?.structures ?? 0,
                environments: data?.environments ?? 0,
                connected: data?.neighbors.length ?? 0,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  decoration: BoxDecoration(
                    color: _startPanel,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: IsekaiColors.cyan.withValues(alpha: 0.16),
                    ),
                    gradient: const RadialGradient(
                      colors: [Color(0xFF0D1930), _startPanel],
                      radius: 0.9,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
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
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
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
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          side: BorderSide(
                            color: IsekaiColors.gold.withValues(alpha: 0.55),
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
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          side: BorderSide(
                            color: IsekaiColors.cyan.withValues(alpha: 0.55),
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
    );
  }

  Widget _buildGraph(Size viewport, _StartGraphData data) {
    final positions = <String, Offset>{
      for (final node in data.nodes)
        node.key: _graphPoint(viewport, node.nx, node.ny, _scale, _offset),
    };
    return GestureDetector(
      key: const Key('start_graph_canvas'),
      behavior: HitTestBehavior.translucent,
      onScaleStart: (details) {
        _gestureStartScale = _scale;
        _gestureStartOffset = _offset;
        _gestureStartFocal = details.localFocalPoint;
      },
      onScaleUpdate: (details) {
        setState(() {
          _scale = (_gestureStartScale * details.scale).clamp(0.65, 2.4);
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
                positions: positions,
                viewport: viewport,
                scale: _scale,
                pan: _offset,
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
        ],
      ),
    );
  }
}

Offset _graphPoint(
  Size viewport,
  double nx,
  double ny,
  double scale,
  Offset pan,
) {
  final center = Offset(viewport.width / 2, viewport.height / 2);
  final radiusX = viewport.width * 0.42 * scale;
  final radiusY = viewport.height * 0.39 * scale;
  return Offset(
    center.dx + nx * radiusX + pan.dx,
    center.dy + ny * radiusY + pan.dy,
  );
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
      spacing: 6,
      runSpacing: 4,
      children: [
        _SummaryChip(
          key: const Key('start_graph_count_structures'),
          label: '$structures ${structures == 1 ? 'estrutura' : 'estruturas'}',
          color: IsekaiColors.gold,
        ),
        _SummaryChip(
          key: const Key('start_graph_count_environments'),
          label:
              '$environments ${environments == 1 ? 'ambiente' : 'ambientes'}',
          color: IsekaiColors.cyan,
        ),
        _SummaryChip(
          key: const Key('start_graph_count_connected'),
          label: '$connected conectados',
          color: IsekaiColors.goldSoft,
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _startPanelHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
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
      return IsekaiColors.goldSoft;
  }
}

class _StartGraphPainter extends CustomPainter {
  _StartGraphPainter({
    required this.nodes,
    required this.edges,
    required this.neighbors,
    required this.positions,
    required this.viewport,
    required this.scale,
    required this.pan,
    required this.selectedKey,
    required this.focusedKey,
    required this.pulse,
  }) : super(repaint: pulse);

  final List<_GraphNode> nodes;
  final List<_GraphEdge> edges;
  final Map<String, Set<String>> neighbors;
  final Map<String, Offset> positions;
  final Size viewport;
  final double scale;
  final Offset pan;
  final String? selectedKey;
  final String? focusedKey;
  final Animation<double> pulse;

  Offset _point(double nx, double ny) =>
      _graphPoint(viewport, nx, ny, scale, pan);

  @override
  void paint(Canvas canvas, Size size) {
    final pulseValue = pulse.value;
    _paintBrain(canvas);
    _paintMesh(canvas);
    _paintEdges(canvas);
    _paintNodes(canvas, pulseValue);
  }

  void _paintBrain(Canvas canvas) {
    final contour = <Offset>[
      _point(-0.92, 0.04),
      _point(-0.84, -0.32),
      _point(-0.55, -0.62),
      _point(-0.18, -0.72),
      _point(0, -0.56),
      _point(0.18, -0.72),
      _point(0.55, -0.62),
      _point(0.84, -0.32),
      _point(0.92, 0.04),
      _point(0.76, 0.4),
      _point(0.48, 0.62),
      _point(0.18, 0.66),
      _point(0, 0.54),
      _point(-0.18, 0.66),
      _point(-0.48, 0.62),
      _point(-0.76, 0.4),
    ];
    final path = Path()..moveTo(contour.first.dx, contour.first.dy);
    for (var i = 1; i < contour.length; i++) {
      final previous = contour[i - 1];
      final current = contour[i];
      final mid = Offset(
        (previous.dx + current.dx) / 2,
        (previous.dy + current.dy) / 2,
      );
      path.quadraticBezierTo(previous.dx, previous.dy, mid.dx, mid.dy);
    }
    path.close();
    final bounds = path.getBounds();
    final brainFill = Paint()
      ..shader = RadialGradient(
        colors: [
          IsekaiColors.cyan.withValues(alpha: 0.11),
          IsekaiColors.gold.withValues(alpha: 0.04),
          Colors.transparent,
        ],
        stops: const [0, 0.58, 1],
      ).createShader(bounds);
    canvas.drawPath(path, brainFill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = IsekaiColors.cyan.withValues(alpha: 0.22),
    );
    final fissure = Path()
      ..moveTo(_point(0, -0.55).dx, _point(0, -0.55).dy)
      ..quadraticBezierTo(
        _point(0.06, 0).dx,
        _point(0.06, 0).dy,
        _point(0, 0.53).dx,
        _point(0, 0.53).dy,
      );
    canvas.drawPath(
      fissure,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = IsekaiColors.goldSoft.withValues(alpha: 0.14),
    );
    final foldPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = IsekaiColors.cyan.withValues(alpha: 0.11);
    for (final fold in const [
      [-0.72, -0.18, -0.48, -0.42, -0.28, -0.22],
      [-0.78, 0.14, -0.52, -0.02, -0.34, 0.2],
      [-0.55, 0.44, -0.32, 0.3, -0.16, 0.46],
      [0.72, -0.18, 0.48, -0.42, 0.28, -0.22],
      [0.78, 0.14, 0.52, -0.02, 0.34, 0.2],
      [0.55, 0.44, 0.32, 0.3, 0.16, 0.46],
    ]) {
      final a = _point(fold[0], fold[1]);
      final b = _point(fold[2], fold[3]);
      final c = _point(fold[4], fold[5]);
      final foldPath = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(b.dx, b.dy, c.dx, c.dy);
      canvas.drawPath(foldPath, foldPaint);
    }
  }

  void _paintMesh(Canvas canvas) {
    if (nodes.length < 2) return;
    final meshPaint = Paint()
      ..strokeWidth = 0.7
      ..color = IsekaiColors.cyan.withValues(alpha: 0.055);
    for (var i = 0; i < nodes.length; i++) {
      final a = positions[nodes[i].key];
      if (a == null) continue;
      final distances = <MapEntry<int, double>>[];
      for (var j = 0; j < nodes.length; j++) {
        if (i == j) continue;
        final b = positions[nodes[j].key];
        if (b == null) continue;
        distances.add(MapEntry(j, (a - b).distanceSquared));
      }
      distances.sort((first, second) => first.value.compareTo(second.value));
      final limit = math.min(2, distances.length);
      for (var k = 0; k < limit; k++) {
        final j = distances[k].key;
        if (j < i) continue;
        final b = positions[nodes[j].key];
        if (b == null) continue;
        canvas.drawLine(a, b, meshPaint);
      }
    }
  }

  void _paintEdges(Canvas canvas) {
    final activeNeighbors = focusedKey == null
        ? const <String>{}
        : (neighbors[focusedKey] ?? const <String>{});
    for (final edge in edges) {
      final a = positions[edge.from];
      final b = positions[edge.to];
      if (a == null || b == null) continue;
      final active =
          focusedKey == null ||
          edge.from == focusedKey ||
          edge.to == focusedKey ||
          (activeNeighbors.contains(edge.from) &&
              activeNeighbors.contains(edge.to));
      final color =
          edge.from.startsWith('structure_') || edge.to.startsWith('structure_')
          ? IsekaiColors.gold
          : IsekaiColors.cyan;
      canvas.drawLine(
        a,
        b,
        Paint()
          ..strokeWidth = active ? 1.25 : 0.7
          ..color = color.withValues(
            alpha: focusedKey == null
                ? 0.28
                : active
                ? 0.55
                : 0.07,
          ),
      );
    }
  }

  void _paintNodes(Canvas canvas, double pulseValue) {
    final focusedNeighbors = focusedKey == null
        ? const <String>{}
        : (neighbors[focusedKey] ?? const <String>{});
    for (final node in nodes) {
      final position = positions[node.key];
      if (position == null) continue;
      final isSelected = node.key == selectedKey;
      final isFocused = node.key == focusedKey;
      final inFocus =
          focusedKey == null ||
          isFocused ||
          focusedNeighbors.contains(node.key);
      final alpha = inFocus ? 1.0 : 0.22;
      final color = _nodeColor(node.type);
      final radius = switch (node.type) {
        'structure' => 8.0,
        'scene' => 6.8,
        _ => 5.8,
      };
      if (node.highlighted && inFocus) {
        final glowRadius = radius + 6 + pulseValue * 4;
        canvas.drawCircle(
          position,
          glowRadius,
          Paint()..color = color.withValues(alpha: 0.12 + pulseValue * 0.08),
        );
        canvas.drawCircle(
          position,
          radius + 3.5 + pulseValue * 1.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = color.withValues(alpha: 0.35 + pulseValue * 0.25),
        );
      }
      if (isSelected || isFocused) {
        canvas.drawCircle(
          position,
          radius + 7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = IsekaiColors.goldSoft.withValues(alpha: 0.85),
        );
      }
      canvas.drawCircle(
        position,
        radius,
        Paint()..color = color.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        position,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = IsekaiColors.background.withValues(alpha: 0.8 * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StartGraphPainter oldDelegate) {
    return oldDelegate.nodes != nodes ||
        oldDelegate.edges != edges ||
        oldDelegate.neighbors != neighbors ||
        oldDelegate.positions != positions ||
        oldDelegate.viewport != viewport ||
        oldDelegate.scale != scale ||
        oldDelegate.pan != pan ||
        oldDelegate.selectedKey != selectedKey ||
        oldDelegate.focusedKey != focusedKey;
  }
}
