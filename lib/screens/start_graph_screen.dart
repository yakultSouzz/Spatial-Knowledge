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

const Color _startBackground = Color(0xFF040710);
const Color _startPanelHigh = Color(0xFF121D35);
const Color _startNote = Color(0xFFC792FF);
const Color _startViolet = Color(0xFF7C4DFF);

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
      final radius = math.sqrt((i + 0.5) / count) * 0.84;
      nodes[i].nx = (math.cos(angle) * radius).clamp(-0.9, 0.9);
      nodes[i].ny = (math.sin(angle) * radius * 0.76).clamp(-0.72, 0.72);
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
    final positions = <String, Offset>{
      for (final node in data.nodes)
        node.key: _graphPoint(viewport, node.nx, node.ny, _scale, _offset),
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
          for (final entry in labels.entries)
            Positioned(
              left: entry.value.rect.left,
              top: entry.value.rect.top,
              width: entry.value.rect.width,
              height: entry.value.rect.height,
              child: IgnorePointer(
                child: Container(
                  key: Key('start_graph_label_${entry.key}'),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: _startBackground.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: entry.value.color.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    entry.value.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: entry.value.color.withValues(alpha: 0.92),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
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
  final radiusX = viewport.width * 0.40 * scale;
  final radiusY = viewport.height * 0.36 * scale;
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

class _NodeLabelLayout {
  const _NodeLabelLayout({
    required this.text,
    required this.rect,
    required this.color,
  });

  final String text;
  final Rect rect;
  final Color color;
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
  for (final node in ordered) {
    final position = positions[node.key];
    if (position == null) continue;
    final forced = node.key == selectedKey || node.key == focusedKey;
    if (scale < 0.86 && !forced) continue;
    final text = _shortNodeLabel(node.name);
    final style = TextStyle(
      color: _nodeColor(node.type),
      fontSize: 9.5,
      fontWeight: FontWeight.w600,
    );
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 78);
    final width = math.min(painter.width + 10, 88.0);
    final height = 18.0;
    var left = position.dx - width / 2;
    left = left.clamp(4.0, math.max(4.0, viewport.width - width - 4));
    var top = position.dy + 11;
    if (top + height > viewport.height - 4) {
      top = position.dy - 11 - height;
    }
    top = top.clamp(4.0, math.max(4.0, viewport.height - height - 4));
    final rect = Rect.fromLTWH(left, top, width, height);
    final collides = placed.any((other) => other.inflate(2).overlaps(rect));
    if (collides && !forced) continue;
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

Path _curvedConnection(Offset a, Offset b, double bendFactor) {
  final delta = b - a;
  final length = delta.distance;
  if (length == 0) {
    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
  }
  final normal = Offset(-delta.dy / length, delta.dx / length);
  final midpoint = Offset(
    (a.dx + b.dx) / 2 + normal.dx * length * bendFactor,
    (a.dy + b.dy) / 2 + normal.dy * length * bendFactor,
  );
  return Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(midpoint.dx, midpoint.dy, b.dx, b.dy);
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
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _paintHalo(canvas, size);
    _paintOrbitals(canvas);
    _paintBrain(canvas);
    _paintMesh(canvas);
    _paintEdges(canvas);
    _paintNodes(canvas, pulseValue);
    canvas.restore();
  }

  void _paintHalo(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.46;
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

  void _paintOrbitals(Canvas canvas) {
    final center = _point(0, 0);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = IsekaiColors.cyan.withValues(alpha: 0.075);
    for (final ring in const [
      [0.96, 0.78],
      [1.12, 0.90],
      [1.28, 1.02],
    ]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: ring[0] * 2 * viewport.width * 0.40 * scale,
          height: ring[1] * 2 * viewport.height * 0.36 * scale,
        ),
        ringPaint,
      );
    }
    final linkPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = IsekaiColors.cyan.withValues(alpha: 0.055);
    for (var i = 0; i < 9; i++) {
      final angleA = i * 2.399963229728653 + 0.7;
      final angleB = angleA + 0.92;
      final a = _point(math.cos(angleA) * 1.05, math.sin(angleA) * 0.87 * 0.9);
      final b = _point(math.cos(angleB) * 1.13, math.sin(angleB) * 0.95 * 0.9);
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 - 7 * scale);
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
      canvas.drawPath(path, linkPaint);
    }
    final dotPaint = Paint();
    final haloPaint = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 26; i++) {
      final angle = i * 2.399963229728653 + 0.7;
      final ring = i % 3;
      final rx = ring == 0
          ? 0.98
          : ring == 1
          ? 1.10
          : 1.22;
      final ry = ring == 0
          ? 0.80
          : ring == 1
          ? 0.92
          : 1.04;
      final position = _point(math.cos(angle) * rx, math.sin(angle) * ry * 0.9);
      if (position.dx < -12 ||
          position.dx > viewport.width + 12 ||
          position.dy < -12 ||
          position.dy > viewport.height + 12) {
        continue;
      }
      final color = i % 5 == 0
          ? IsekaiColors.gold
          : i % 3 == 0
          ? _startNote
          : IsekaiColors.cyan;
      final radius = 1.1 + (i % 4) * 0.35;
      canvas.drawCircle(
        position,
        radius,
        dotPaint..color = color.withValues(alpha: 0.16 + (i % 3) * 0.04),
      );
      if (i % 4 == 0) {
        canvas.drawCircle(
          position,
          radius + 2.5,
          haloPaint
            ..strokeWidth = 0.6
            ..color = color.withValues(alpha: 0.10),
        );
      }
    }
  }

  void _paintBrain(Canvas canvas) {
    final brainstem = _smoothClosedPath(const [
      [0.04, 0.42],
      [0.19, 0.48],
      [0.13, 0.64],
      [0.03, 0.85],
      [-0.11, 0.82],
      [-0.07, 0.62],
      [-0.09, 0.44],
    ]);
    canvas.drawPath(
      brainstem,
      Paint()..color = IsekaiColors.cyan.withValues(alpha: 0.035),
    );
    canvas.drawPath(
      brainstem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = IsekaiColors.cyan.withValues(alpha: 0.16),
    );
    final cerebrum = _smoothClosedPath(const [
      [-0.88, 0.00],
      [-0.86, -0.24],
      [-0.74, -0.45],
      [-0.52, -0.61],
      [-0.24, -0.68],
      [0.06, -0.66],
      [0.34, -0.58],
      [0.58, -0.44],
      [0.78, -0.24],
      [0.88, -0.02],
      [0.84, 0.20],
      [0.68, 0.36],
      [0.48, 0.44],
      [0.28, 0.46],
      [0.10, 0.42],
      [-0.08, 0.46],
      [-0.30, 0.48],
      [-0.52, 0.44],
      [-0.72, 0.34],
      [-0.84, 0.18],
    ]);
    final bounds = cerebrum.getBounds();
    canvas.drawPath(
      cerebrum,
      Paint()
        ..shader = RadialGradient(
          colors: [
            IsekaiColors.cyan.withValues(alpha: 0.10),
            IsekaiColors.gold.withValues(alpha: 0.035),
            Colors.transparent,
          ],
          stops: const [0, 0.56, 1],
        ).createShader(bounds),
    );
    canvas.drawPath(
      cerebrum,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = IsekaiColors.cyan.withValues(alpha: 0.035),
    );
    canvas.drawPath(
      cerebrum,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = IsekaiColors.cyan.withValues(alpha: 0.27),
    );
    final cerebellum = _smoothClosedPath(const [
      [0.20, 0.44],
      [0.38, 0.40],
      [0.58, 0.44],
      [0.68, 0.54],
      [0.58, 0.63],
      [0.38, 0.65],
      [0.22, 0.57],
    ]);
    canvas.drawPath(
      cerebellum,
      Paint()..color = IsekaiColors.cyan.withValues(alpha: 0.045),
    );
    canvas.drawPath(
      cerebellum,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = IsekaiColors.cyan.withValues(alpha: 0.20),
    );
    final sulcusPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..strokeCap = StrokeCap.round
      ..color = IsekaiColors.cyan.withValues(alpha: 0.13);
    final warmSulcusPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round
      ..color = IsekaiColors.goldSoft.withValues(alpha: 0.10);
    for (var i = 0; i < _brainSulci.length; i++) {
      final path = _smoothOpenPath(_brainSulci[i]);
      canvas.drawPath(path, i % 4 == 0 ? warmSulcusPaint : sulcusPaint);
    }
    for (var i = 0; i < _cerebellumFolds.length; i++) {
      canvas.drawPath(
        _smoothOpenPath(_cerebellumFolds[i]),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..strokeCap = StrokeCap.round
          ..color = IsekaiColors.cyan.withValues(alpha: 0.12),
      );
    }
    final fissure = _smoothOpenPath(const [
      [-0.82, 0.08],
      [-0.58, -0.04],
      [-0.32, 0.02],
      [-0.08, 0.14],
      [0.10, 0.22],
    ]);
    canvas.drawPath(
      fissure,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..color = IsekaiColors.goldSoft.withValues(alpha: 0.16),
    );
  }

  Path _smoothClosedPath(List<List<double>> points) {
    final mapped = [for (final point in points) _point(point[0], point[1])];
    final path = Path()..moveTo(mapped.first.dx, mapped.first.dy);
    for (var i = 0; i < mapped.length; i++) {
      final p0 = mapped[(i - 1 + mapped.length) % mapped.length];
      final p1 = mapped[i];
      final p2 = mapped[(i + 1) % mapped.length];
      final p3 = mapped[(i + 2) % mapped.length];
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    path.close();
    return path;
  }

  Path _smoothOpenPath(List<List<double>> points) {
    final mapped = [for (final point in points) _point(point[0], point[1])];
    final path = Path()..moveTo(mapped.first.dx, mapped.first.dy);
    for (var i = 0; i < mapped.length - 1; i++) {
      final p0 = i == 0 ? mapped[0] : mapped[i - 1];
      final p1 = mapped[i];
      final p2 = mapped[i + 1];
      final p3 = i + 2 < mapped.length ? mapped[i + 2] : mapped.last;
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  void _paintMesh(Canvas canvas) {
    if (nodes.length < 2) return;
    final meshPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..strokeCap = StrokeCap.round
      ..color = IsekaiColors.cyan.withValues(alpha: 0.07);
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
        final bend = ((i * 7 + j * 13) % 9 - 4) * 0.018;
        canvas.drawPath(_curvedConnection(a, b, bend), meshPaint);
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
          : edge.from.startsWith('note_') || edge.to.startsWith('note_')
          ? _startNote
          : IsekaiColors.cyan;
      final path = _curvedConnection(a, b, _edgeBend(edge.from, edge.to));
      final alpha = focusedKey == null
          ? 0.34
          : active
          ? 0.62
          : 0.07;
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 5.5 : 2.4
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: alpha * 0.16),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 1.35 : 0.75
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: alpha),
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
        'structure' => 8.5,
        'scene' => 7.2,
        _ => 6.2,
      };
      final glow = node.highlighted ? 0.18 + pulseValue * 0.08 : 0.11;
      canvas.drawCircle(
        position,
        radius + (node.highlighted ? 11 + pulseValue * 4 : 9),
        Paint()..color = color.withValues(alpha: glow * 0.55 * alpha),
      );
      canvas.drawCircle(
        position,
        radius + 4.5,
        Paint()..color = color.withValues(alpha: glow * alpha),
      );
      if (node.highlighted && inFocus) {
        canvas.drawCircle(
          position,
          radius + 4 + pulseValue * 1.6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = color.withValues(alpha: 0.34 + pulseValue * 0.22),
        );
      }
      if (isSelected || isFocused) {
        canvas.drawCircle(
          position,
          radius + 7.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = IsekaiColors.goldSoft.withValues(alpha: 0.88),
        );
        canvas.drawCircle(
          position,
          radius + 10.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.7
            ..color = IsekaiColors.goldSoft.withValues(alpha: 0.28),
        );
      }
      canvas.drawCircle(
        position,
        radius + 2.2,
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
        oldDelegate.positions != positions ||
        oldDelegate.viewport != viewport ||
        oldDelegate.scale != scale ||
        oldDelegate.pan != pan ||
        oldDelegate.selectedKey != selectedKey ||
        oldDelegate.focusedKey != focusedKey;
  }
}

const List<List<List<double>>> _brainSulci = [
  [
    [-0.70, -0.14],
    [-0.50, -0.34],
    [-0.22, -0.36],
    [-0.04, -0.18],
  ],
  [
    [-0.78, 0.04],
    [-0.54, -0.12],
    [-0.30, -0.04],
    [-0.16, 0.16],
  ],
  [
    [-0.58, 0.24],
    [-0.36, 0.14],
    [-0.18, 0.26],
    [-0.06, 0.42],
  ],
  [
    [-0.42, -0.48],
    [-0.28, -0.32],
    [-0.06, -0.38],
    [0.10, -0.54],
  ],
  [
    [0.10, -0.52],
    [0.22, -0.34],
    [0.44, -0.30],
    [0.58, -0.42],
  ],
  [
    [0.50, -0.20],
    [0.36, -0.10],
    [0.40, 0.08],
    [0.58, 0.18],
  ],
  [
    [0.68, 0.02],
    [0.56, 0.08],
    [0.50, 0.24],
    [0.54, 0.38],
  ],
  [
    [0.22, 0.06],
    [0.10, 0.16],
    [0.06, 0.32],
    [0.12, 0.42],
  ],
  [
    [-0.66, -0.28],
    [-0.50, -0.44],
    [-0.32, -0.46],
    [-0.20, -0.58],
  ],
  [
    [0.24, 0.34],
    [0.32, 0.42],
    [0.42, 0.44],
    [0.50, 0.40],
  ],
  [
    [0.34, 0.54],
    [0.44, 0.58],
    [0.54, 0.54],
    [0.60, 0.46],
  ],
  [
    [-0.60, -0.02],
    [-0.44, 0.08],
    [-0.30, 0.06],
    [-0.20, -0.06],
  ],
];

const List<List<List<double>>> _cerebellumFolds = [
  [
    [0.26, 0.48],
    [0.40, 0.47],
    [0.56, 0.48],
  ],
  [
    [0.24, 0.53],
    [0.40, 0.54],
    [0.62, 0.53],
  ],
  [
    [0.28, 0.58],
    [0.42, 0.60],
    [0.56, 0.58],
  ],
];
