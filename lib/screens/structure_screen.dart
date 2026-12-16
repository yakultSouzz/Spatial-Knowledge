import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/services/file_service.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/widgets/structure_3d_view.dart';

String _formatMeasure(double value) {
  if (value == value.roundToDouble()) return '${value.round()}';
  return value.toStringAsFixed(1).replaceAll('.', ',');
}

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

class _StructureScreenState extends State<StructureScreen> {
  late Future<_StructureData> _future;
  StructureViewMode? _viewMode;
  OrbitCamera? _camera;
  int? _selectedBlockId;
  Size _viewportSize = const Size(800, 600);
  bool _buildMode = false;
  int? _highlightedBlockId;
  String? _highlightedFacePartType;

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
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
  }

  void _toggleBuildMode() {
    setState(() {
      _buildMode = !_buildMode;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
      if (_buildMode) {
        _viewMode = StructureViewMode.outside;
      }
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
                    onTap: () => Navigator.of(sheetContext).pop('shape:${entry.key}'),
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
    final environments = data.scenes.values
        .where((scene) => scene.type == 'environment')
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (environments.isEmpty) {
      showIsekaiMessage(context, 'Crie um ambiente antes de adicionar um andar.');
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
    final size = (w: scene.width ?? 4.0, d: scene.depth ?? 4.0, h: scene.height ?? 3.0);
    final snap = snapNewBlock(ofBlock: origin, face: face, newSize: size);
    if (snap == null) {
      showIsekaiMessage(context, '[Abaixo do chão não pode]');
      return;
    }
    final candidate = candidateBlock(
      structureId: widget.structureId,
      shape: 'box',
      snap: snap,
      sizeW: size.w,
      sizeD: size.d,
      sizeH: size.h,
    );
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(widget.structureId);
    if (overlapsAny(candidate, blocks)) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final newId = await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: widget.structureId,
        sceneId: sceneId,
        posX: snap.posX,
        posY: snap.posY,
        posZ: snap.posZ,
        rotY: snap.rotY,
        sizeW: size.w,
        sizeD: size.d,
        sizeH: size.h,
        sortOrder: blocks.length,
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
    final size = (w: result.sizeW, d: result.sizeD, h: result.sizeH);
    final snap = snapNewBlock(ofBlock: origin, face: face, newSize: size);
    if (snap == null) {
      showIsekaiMessage(context, '[Abaixo do chão não pode]');
      return;
    }
    final candidate = candidateBlock(
      structureId: widget.structureId,
      shape: shape,
      snap: snap,
      sizeW: size.w,
      sizeD: size.d,
      sizeH: size.h,
    );
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(widget.structureId);
    if (overlapsAny(candidate, blocks)) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final newId = await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: widget.structureId,
        shape: shape,
        label: result.label,
        posX: snap.posX,
        posY: snap.posY,
        posZ: snap.posZ,
        rotY: snap.rotY,
        sizeW: size.w,
        sizeD: size.d,
        sizeH: size.h,
        imagePath: result.imagePath,
        color: result.color,
        sortOrder: blocks.length,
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

  Future<void> _addSameSizeSnapped(StructureBlock origin, BlockFace face) async {
    final size = (w: origin.sizeW, d: origin.sizeD, h: origin.sizeH);
    final snap = snapNewBlock(ofBlock: origin, face: face, newSize: size);
    if (snap == null) {
      showIsekaiMessage(context, '[Abaixo do chão não pode]');
      return;
    }
    final candidate = candidateBlock(
      structureId: widget.structureId,
      shape: origin.shape,
      snap: snap,
      sizeW: size.w,
      sizeD: size.d,
      sizeH: size.h,
    );
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(widget.structureId);
    if (overlapsAny(candidate, blocks)) {
      if (!mounted) return;
      showIsekaiMessage(context, '[Espaço ocupado]');
      return;
    }
    final newId = await DatabaseHelper.instance.insertStructureBlock(
      origin.copyWith(
        id: null,
        posX: snap.posX,
        posY: snap.posY,
        posZ: snap.posZ,
        rotY: snap.rotY,
        sortOrder: blocks.length,
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedBlockId = newId;
      _highlightedBlockId = null;
      _highlightedFacePartType = null;
    });
    _reload();
    showIsekaiMessage(context, origin.sceneId == null ? 'Forma adicionada' : 'Andar adicionado');
  }

  Future<void> _openBlockSheet(
    StructureBlock block,
    _StructureData data,
  ) async {
    final scene = block.sceneId == null ? null : data.scenes[block.sceneId];
    final orphan = block.sceneId != null && scene == null;
    final decorative = block.sceneId == null;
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
              const SizedBox(height: 18),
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
                  style: TextStyle(fontSize: 12, color: IsekaiColors.textMuted),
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
                key: const Key('structure_remove_block_button'),
                onPressed: () => Navigator.of(sheetContext).pop('remove'),
                icon: const Icon(Icons.delete_outline),
                label: Text(decorative ? 'Remover forma' : 'Remover andar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'enter' && scene != null && scene.id != null) {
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
    if (action == 'remove' && block.id != null) {
      await DatabaseHelper.instance.deleteStructureBlock(block.id!);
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
    await DatabaseHelper.instance.addFloorBlock(widget.structureId, sceneId);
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

  Future<_ShapeFormResult?> _showShapeForm({
    required String shape,
    StructureBlock? block,
    bool includePosition = false,
  }) {
    return showModalBottomSheet<_ShapeFormResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ShapeFormSheet(
        shape: shape,
        block: block,
        pickImage: _pickShapeImage,
        includePosition: includePosition,
        decorative: block == null || block.sceneId == null,
      ),
    );
  }

  Future<void> _addShape(String shape) async {
    final result = await _showShapeForm(shape: shape);
    if (!mounted || result == null) return;
    await DatabaseHelper.instance.addShapeBlock(
      widget.structureId,
      shape,
      label: result.label,
      sizeW: result.sizeW,
      sizeD: result.sizeD,
      sizeH: result.sizeH,
      rotY: result.rotY,
      imagePath: result.imagePath,
      color: result.color,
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
    await DatabaseHelper.instance.updateStructureBlock(
      block.copyWith(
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
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(structure.name),
            ),
            actions: [
              IconButton(
                key: const Key('structure_build_toggle'),
                icon: Icon(_buildMode ? Icons.construction : Icons.construction_outlined),
                tooltip: 'Modo construir',
                color: _buildMode ? IsekaiColors.gold : null,
                onPressed: _toggleBuildMode,
              ),
              if (_viewMode == StructureViewMode.outside && _camera != null)
                IconButton(
                  key: const Key('structure_reset_camera'),
                  icon: const Icon(Icons.filter_center_focus),
                  tooltip: 'Reenquadrar',
                  onPressed: _resetCamera,
                ),
              IconButton(
                key: const Key('structure_add_button'),
                icon: const Icon(Icons.add),
                tooltip: 'Adicionar',
                onPressed: () => _showAddSheet(data),
              ),
              PopupMenuButton<String>(
                key: const Key('structure_view_toggle'),
                icon: const Icon(Icons.more_vert),
                tooltip: 'Mais opções',
                onSelected: (_) => _toggleView(),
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
                ],
              ),
            ],
          ),
          body: _viewMode == StructureViewMode.outside && _camera != null
              ? Column(
                  children: [
                    if (_buildMode)
                      Container(
                        key: const Key('build_mode_hint'),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        color: IsekaiColors.surface,
                        child: const Text(
                          '[Toque numa face para construir]',
                          style: TextStyle(fontSize: 12, color: IsekaiColors.goldSoft),
                        ),
                      ),
                    Expanded(
                      child: Structure3DView(
                        blocks: data.blocks,
                        scenes: data.scenes,
                        parts: data.parts,
                        camera: _camera!,
                        selectedBlockId: _selectedBlockId,
                        buildMode: _buildMode,
                        highlightedBlockId: _highlightedBlockId,
                        highlightedFacePartType: _highlightedFacePartType,
                        onCameraChanged: (camera) {
                          setState(() => _camera = camera);
                        },
                        onSelectBlock: (block) {
                          setState(() {
                            _selectedBlockId = block?.id;
                            _highlightedBlockId = null;
                            _highlightedFacePartType = null;
                                                });
                          if (block != null && !_buildMode) _openBlockSheet(block, data);
                        },
                        onFaceTap: (hit) => _onFaceTap(hit, data),
                        onViewportChanged: (size) {
                          if (_viewportSize != size) {
                            setState(() => _viewportSize = size);
                          }
                        },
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
                            ? () =>
                                  _openEnvironment(data.scenes[block.sceneId]!)
                            : null,
                        onMoveUp: () => _moveBlock(block, true),
                        onMoveDown: () => _moveBlock(block, false),
                        onRename: block.sceneId == null
                            ? () => _editBlock(block)
                            : () => _renameBlock(block),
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
}

class _ShapeFormSheet extends StatefulWidget {
  const _ShapeFormSheet({
    required this.shape,
    required this.pickImage,
    this.block,
    this.includePosition = false,
    this.decorative = true,
  });

  final String shape;
  final StructureBlock? block;
  final Future<String?> Function() pickImage;
  final bool includePosition;
  final bool decorative;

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
  String? _imagePath;
  int? _color;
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
    _imagePath = block?.imagePath;
    _color = block?.color;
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
              TextField(
                key: const Key('shape_label_field'),
                controller: _label,
                decoration: const InputDecoration(labelText: 'Rótulo opcional'),
              ),
              if (widget.includePosition) ...[
                const SizedBox(height: 12),
                const Text(
                  'Posição (m)',
                  style: TextStyle(color: IsekaiColors.textMuted),
                ),
                const SizedBox(height: 8),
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
              const SizedBox(height: 12),
              const Text(
                'Tamanho (m) e giro',
                style: TextStyle(color: IsekaiColors.textMuted),
              ),
              const SizedBox(height: 8),
              _StepperField(
                keyBase: 'shape_size_w',
                label: 'Largura',
                controller: _width,
                onMinus: () => _step(_width, -0.5),
                onPlus: () => _step(_width, 0.5),
              ),
              _StepperField(
                keyBase: 'shape_size_d',
                label: widget.shape == 'plane'
                    ? 'Prof. (ign.)'
                    : 'Profundidade',
                controller: _depth,
                onMinus: () => _step(_depth, -0.5),
                onPlus: () => _step(_depth, 0.5),
              ),
              _StepperField(
                keyBase: 'shape_size_h',
                label: 'Altura',
                controller: _height,
                onMinus: () => _step(_height, -0.5),
                onPlus: () => _step(_height, 0.5),
              ),
              _StepperField(
                keyBase: 'shape_rot_y',
                label: 'Giro (°)',
                controller: _rotation,
                onMinus: () => _step(_rotation, -15, min: -180, max: 180),
                onPlus: () => _step(_rotation, 15, min: -180, max: 180),
              ),
              if (widget.decorative) ...[
                const SizedBox(height: 16),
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
                      onSelected: (_) => setState(() => _clearColor = true),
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
                const SizedBox(height: 16),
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
                      icon: const Icon(Icons.image_not_supported_outlined),
                      onPressed: _clearImage || _imagePath == null
                          ? null
                          : () => setState(() {
                              _clearImage = true;
                            }),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 12),
                const Text(
                  '[A aparência do ambiente vem do cômodo]',
                  style: TextStyle(fontSize: 12, color: IsekaiColors.textMuted),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: const Key('shape_cancel_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('shape_save_button'),
                    onPressed: _save,
                    child: const Text('Salvar'),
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

class _StepperField extends StatelessWidget {
  const _StepperField({
    required this.keyBase,
    required this.label,
    required this.controller,
    required this.onMinus,
    required this.onPlus,
  });

  final String keyBase;
  final String label;
  final TextEditingController controller;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(width: 74, child: Text(label)),
          IconButton(
            key: Key('${keyBase}_minus'),
            tooltip: 'Diminuir',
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
            tooltip: 'Aumentar',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: onPlus,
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

  const _StructureData({
    required this.structure,
    required this.blocks,
    required this.scenes,
    required this.parts,
  });
}
