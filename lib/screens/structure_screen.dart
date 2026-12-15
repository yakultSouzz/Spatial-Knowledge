import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/widgets/structure_3d_view.dart';

String _formatMeasure(double value) {
  if (value == value.roundToDouble()) return '${value.round()}';
  return value.toStringAsFixed(1).replaceAll('.', ',');
}

String _andarLabel(int count) => count == 1 ? '1 andar' : '$count andares';

class StructureScreen extends StatefulWidget {
  const StructureScreen({super.key, required this.structureId});

  final int structureId;

  @override
  State<StructureScreen> createState() => _StructureScreenState();
}

class _StructureScreenState extends State<StructureScreen> {
  late Future<_StructureData> _future;
  StructureViewMode? _viewMode;
  OrbitCamera? _camera;
  int? _selectedBlockId;
  Size _viewportSize = const Size(800, 600);

  @override
  void initState() {
    super.initState();
    _future = _prepare();
  }

  Future<_StructureData> _prepare() => _load().then((data) {
        if (!mounted) return data;
        final bounds = boundsForBlocks(data.blocks);
        final camera = OrbitCamera(
          yaw: 30,
          pitch: 20,
          distance: 1,
          target: bounds.center,
          bounds: bounds,
        ).fitTo(bounds);
        setState(() {
          _camera ??= camera;
          _viewMode ??= data.blocks.any(
                  (block) =>
                      block.sceneId != null &&
                      data.scenes.containsKey(block.sceneId),
                )
              ? StructureViewMode.outside
              : StructureViewMode.list;
        });
        return data;
      });

  Future<_StructureData> _load() async {
    final results = await Future.wait<Object?>([
      DatabaseHelper.instance.getStructureById(widget.structureId),
      DatabaseHelper.instance.getBlocksForStructure(widget.structureId),
      DatabaseHelper.instance.getAllScenes(),
      DatabaseHelper.instance.getAllSceneParts(),
    ]);
    final scenesAll = results[2] as List<Scene>;
    final partsAll = results[3] as List<ScenePart>;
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
    );
  }

  void _reload() {
    setState(() {
      _future = _prepare();
    });
  }

  void _toggleView() {
    setState(() {
      _viewMode = _viewMode == StructureViewMode.outside
          ? StructureViewMode.list
          : StructureViewMode.outside;
      _selectedBlockId = null;
    });
  }

  void _resetCamera() {
    final camera = _camera;
    if (camera == null) return;
    setState(
      () => _camera = camera.fitTo(
        camera.bounds,
        viewport: _viewportSize,
        focal: structureFocalFor(_viewportSize),
      ),
    );
  }

  Future<void> _openBlockSheet(
    StructureBlock block,
    _StructureData data,
  ) async {
    final scene = block.sceneId == null ? null : data.scenes[block.sceneId];
    final orphan = block.sceneId != null && scene == null;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          key: const Key('structure_block_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                orphan
                    ? '[Ambiente não encontrado]'
                    : block.label ?? scene?.name ?? 'Andar',
                style: const TextStyle(
                  fontFamily: isekaiSerif,
                  fontSize: 18,
                  color: IsekaiColors.goldSoft,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Andar ${block.sortOrder + 1} • '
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
              const SizedBox(height: 18),
              if (!orphan && scene?.id != null)
                FilledButton.icon(
                  key: const Key('structure_enter_button'),
                  onPressed: () => Navigator.of(sheetContext).pop('enter'),
                  icon: const Icon(Icons.meeting_room),
                  label: const Text('Entrar'),
                ),
              if (!orphan && scene?.id != null) const SizedBox(height: 8),
              OutlinedButton.icon(
                key: Key('structure_remove_block_${block.id}'),
                onPressed: () => Navigator.of(sheetContext).pop('remove'),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remover andar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'enter' && scene != null && scene.id != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RoomScreen(sceneId: scene.id),
        ),
      );
      if (mounted) _reload();
      return;
    }
    if (action == 'remove' && block.id != null) {
      await DatabaseHelper.instance.deleteStructureBlock(block.id!);
      if (!mounted) return;
      _selectedBlockId = null;
      _reload();
      showIsekaiMessage(context, 'Andar removido');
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
    await DatabaseHelper.instance.addFloorBlock(widget.structureId, sceneId);
    if (!mounted) {
      return;
    }
    _reload();
    showIsekaiMessage(context, 'Andar adicionado');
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
    await DatabaseHelper.instance.deleteStructureBlock(id);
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
        final totalHeight = ascending.fold<double>(
          0,
          (sum, block) => sum + block.sizeH,
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(structure.name),
            actions: [
              IconButton(
                key: const Key('structure_view_toggle'),
                icon: Icon(
                  _viewMode == StructureViewMode.outside
                      ? Icons.list_alt
                      : Icons.domain_outlined,
                ),
                tooltip: _viewMode == StructureViewMode.outside
                    ? 'Ver lista'
                    : 'Ver por fora',
                onPressed: _toggleView,
              ),
              if (_viewMode == StructureViewMode.outside &&
                  _camera != null)
                IconButton(
                  key: const Key('structure_reset_camera'),
                  icon: const Icon(Icons.filter_center_focus),
                  tooltip: 'Reenquadrar',
                  onPressed: _resetCamera,
                ),
              IconButton(
                key: const Key('add_floor_button'),
                icon: const Icon(Icons.add_box_outlined),
                tooltip: 'Adicionar andar',
                onPressed: () => _addFloor(data),
              ),
            ],
          ),
          body: _viewMode == StructureViewMode.outside && _camera != null
              ? Structure3DView(
                  blocks: data.blocks,
                  scenes: data.scenes,
                  parts: data.parts,
                  camera: _camera!,
                  selectedBlockId: _selectedBlockId,
                  onCameraChanged: (camera) {
                    setState(() => _camera = camera);
                  },
                  onSelectBlock: (block) {
                    setState(() => _selectedBlockId = block?.id);
                    if (block != null) _openBlockSheet(block, data);
                  },
                  onViewportChanged: (size) {
                    if (_viewportSize != size) {
                      setState(() => _viewportSize = size);
                    }
                  },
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
                    color: IsekaiColors.gold.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const IsekaiIconFrame(icon: Icons.domain),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${_andarLabel(ascending.length)} • '
                        'altura total ${_formatMeasure(totalHeight)} m',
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
                    'Use + para empilhar um ambiente.',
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
                      ascending.indexWhere((item) => item.id == block.id) <
                      ascending.length - 1,
                  canMoveDown:
                      ascending.indexWhere((item) => item.id == block.id) > 0,
                  onTap:
                      block.sceneId != null &&
                          data.scenes.containsKey(block.sceneId)
                      ? () => _openEnvironment(data.scenes[block.sceneId]!)
                      : null,
                  onMoveUp: () => _moveBlock(block, true),
                  onMoveDown: () => _moveBlock(block, false),
                  onRename: () => _renameBlock(block),
                  onRemove: () => _removeBlock(block),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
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

  @override
  Widget build(BuildContext context) {
    final orphan = scene == null;
    final title = block.label ?? scene?.name ?? '[Ambiente não encontrado]';
    final measures = '${_formatMeasure(block.sizeW)} × '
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
                icon: orphan ? Icons.warning_amber : Icons.layers,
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
                    if (!orphan && block.label != null)
                      Text(
                        scene!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: IsekaiColors.textMuted,
                        ),
                      ),
                    if (!orphan)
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
                tooltip: 'Opções do andar',
                onSelected: (value) {
                  if (value == 'rename') {
                    onRename();
                  } else if (value == 'remove') {
                    onRemove();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'rename',
                    child: Text('Renomear andar'),
                  ),
                  PopupMenuItem<String>(
                    key: Key('remove_block_${block.id}'),
                    value: 'remove',
                    child: const Text('Remover andar'),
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

class _StructureData {
  final Structure? structure;
  final List<StructureBlock> blocks;
  final Map<int, Scene> scenes;
  final Map<int, List<ScenePart>> parts;

  const _StructureData({
    required this.structure,
    required this.blocks,
    required this.scenes,
    required this.parts,
  });
}
