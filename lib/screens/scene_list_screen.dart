import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/folder.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/models/world.dart';
import 'package:ske/screens/global_search_screen.dart';
import 'package:ske/screens/grimorio_screen.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/route_planner_screen.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:ske/services/backup_service.dart';
import 'package:ske/services/import_service.dart';
import 'package:ske/theme/isekai_theme.dart';

const Map<String, List<double>> _environmentPresets = {
  'Quarto': [3, 3, 2.7],
  'Garagem': [3, 6, 2.5],
  'Salão': [10, 15, 4],
};

String _formatMeasure(double? value, double fallback) {
  final v = value ?? fallback;
  if (v == v.roundToDouble()) return '${v.round()}';
  return v.toStringAsFixed(1).replaceAll('.', ',');
}

String _environmentMeasureLabel(Scene scene) =>
    '${_formatMeasure(scene.width, 3)} × '
    '${_formatMeasure(scene.depth, 3)} × '
    '${_formatMeasure(scene.height, 2.7)} m';

const Map<String, String> _structureKindLabels = {
  'building': 'Prédio',
  'city': 'Cidade',
  'planet': 'Planeta',
  'other': 'Outro',
};

class SceneListScreen extends StatefulWidget {
  const SceneListScreen({super.key});

  @override
  State<SceneListScreen> createState() => _SceneListScreenState();
}

class _SceneListScreenState extends State<SceneListScreen> {
  late Future<_HubData> _hubFuture;
  int? _selectedWorldId;
  int? _selectedFolderId;
  _HubFilter _filter = _HubFilter.all;

  @override
  void initState() {
    super.initState();
    _hubFuture = _loadHub();
  }

  Future<_HubData> _loadHub() async {
    final results = await Future.wait<Object>([
      DatabaseHelper.instance.getAllWorlds(),
      DatabaseHelper.instance.getAllFolders(),
      DatabaseHelper.instance.getAllScenes(),
      DatabaseHelper.instance.getAllStructures(),
      DatabaseHelper.instance.getAllStructureBlocks(),
    ]);
    final worlds = results[0] as List<World>;
    final folders = results[1] as List<Folder>;
    final scenes = results[2] as List<Scene>;
    final structures = results[3] as List<Structure>;
    final blocks = results[4] as List<StructureBlock>;
    final environments = scenes
        .where((scene) => scene.type == 'environment')
        .toList();
    final blockCounts = <int, int>{};
    for (final block in blocks) {
      blockCounts.update(
        block.structureId,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final data = _HubData(
      worlds: worlds,
      folders: folders,
      environments: environments,
      structures: structures,
      blockCounts: blockCounts,
    );
    final worldIds = worlds.map((world) => world.id).whereType<int>().toSet();
    if (_selectedWorldId == null || !worldIds.contains(_selectedWorldId)) {
      _selectedWorldId = worlds.isEmpty ? null : worlds.first.id;
    }
    final folderStillValid = folders.any(
      (folder) =>
          folder.id == _selectedFolderId && folder.worldId == _selectedWorldId,
    );
    if (!folderStillValid) {
      _selectedFolderId = null;
    }
    return data;
  }

  void _reloadScenes() {
    setState(() {
      _hubFuture = _loadHub();
    });
  }

  Future<void> _openEnvironment(Scene scene) async {
    final sceneId = scene.id;
    if (sceneId == null) {
      return;
    }
    await DatabaseHelper.instance.markSceneOpened(sceneId);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => RoomScreen(sceneId: sceneId)),
    );
    if (!mounted) {
      return;
    }
    _reloadScenes();
  }

  Future<void> _openStructure(Structure structure) async {
    final structureId = structure.id;
    if (structureId == null) {
      return;
    }
    await DatabaseHelper.instance.markStructureOpened(structureId);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => StructureScreen(structureId: structureId),
      ),
    );
    if (!mounted) {
      return;
    }
    _reloadScenes();
  }

  Future<void> _openUniverseMap() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => const UniverseMapScreen()),
    );
    if (!mounted) {
      return;
    }
    _reloadScenes();
  }

  Future<void> _openGrimoire() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GrimorioScreen(
          initialWorldId: _selectedWorldId,
          initialFolderId: _selectedFolderId,
        ),
      ),
    );
    if (!mounted) return;
    _reloadScenes();
  }

  Future<void> _openGlobalSearch() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const GlobalSearchScreen()),
    );
    if (!mounted) return;
    _reloadScenes();
  }

  Future<void> _openRoutes() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RoutePlannerScreen(initialWorldId: _selectedWorldId),
      ),
    );
    if (!mounted) return;
    _reloadScenes();
  }

  Widget _measureSlider(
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
        Text('$label: ${_formatMeasure(value, value)} m'),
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

  void _showCreateEnvironmentDialog() {
    final nameController = TextEditingController();
    var width = 3.0;
    var depth = 3.0;
    var height = 2.7;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              key: const Key('create_environment_dialog'),
              title: const Text('Novo ambiente construído'),
              scrollable: true,
              content: SizedBox(
                width: 300,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      key: const Key('new_environment_name_field'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do ambiente',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final e in _environmentPresets.entries)
                          ActionChip(
                            label: Text(e.key),
                            onPressed: () => setDialogState(() {
                              width = e.value[0];
                              depth = e.value[1];
                              height = e.value[2];
                            }),
                          ),
                      ],
                    ),
                    _measureSlider('Largura', width, 2, 20, 0.5, (v) {
                      setDialogState(() => width = v);
                    }),
                    _measureSlider('Comprimento', depth, 2, 20, 0.5, (v) {
                      setDialogState(() => depth = v);
                    }),
                    _measureSlider('Altura', height, 2, 6, 0.1, (v) {
                      setDialogState(() => height = v);
                    }),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  key: const Key('cancel_environment_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_environment_button'),
                  onPressed: () => _createEnvironment(
                    dialogContext,
                    nameController.text.trim(),
                    width,
                    depth,
                    height,
                  ),
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    ).then((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameController.dispose();
      });
    });
  }

  Future<void> _createEnvironment(
    BuildContext dialogContext,
    String name,
    double width,
    double depth,
    double height,
  ) async {
    var finalName = name;
    if (finalName.isEmpty) {
      final scenes = await DatabaseHelper.instance.getAllScenes();
      final count = scenes.where((s) => s.type == 'environment').length;
      finalName = 'Ambiente ${count + 1}';
    }

    await DatabaseHelper.instance.insertScene(
      Scene(
        name: finalName,
        imagePath: '',
        createdAt: DateTime.now(),
        type: 'environment',
        width: width,
        depth: depth,
        height: height,
        worldId: _selectedWorldId,
        folderId: _selectedFolderId,
      ),
    );

    if (!dialogContext.mounted) {
      return;
    }
    Navigator.of(dialogContext).pop();
    if (!mounted) {
      return;
    }
    _reloadScenes();
    showIsekaiMessage(context, 'Lugar criado');
  }

  void _showCreateStructureDialog() {
    final nameController = TextEditingController();
    var kind = 'building';
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              key: const Key('create_structure_dialog'),
              title: const Text('Nova estrutura'),
              scrollable: true,
              content: SizedBox(
                width: 300,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('new_structure_name_field'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome da estrutura',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Tipo'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final entry in _structureKindLabels.entries)
                          ChoiceChip(
                            key: Key('structure_kind_${entry.key}'),
                            label: Text(entry.value),
                            selected: kind == entry.key,
                            onSelected: (_) =>
                                setDialogState(() => kind = entry.key),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  key: const Key('cancel_structure_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_structure_button'),
                  onPressed: () => _createStructure(
                    dialogContext,
                    nameController.text.trim(),
                    kind,
                  ),
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    ).then((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameController.dispose();
      });
    });
  }

  Future<void> _createStructure(
    BuildContext dialogContext,
    String name,
    String kind,
  ) async {
    var finalName = name;
    if (finalName.isEmpty) {
      final structures = await DatabaseHelper.instance.getAllStructures();
      finalName = 'Estrutura ${structures.length + 1}';
    }
    final now = DateTime.now();
    await DatabaseHelper.instance.insertStructure(
      Structure(
        name: finalName,
        kind: kind,
        createdAt: now,
        updatedAt: now,
        worldId: _selectedWorldId,
        folderId: _selectedFolderId,
      ),
    );
    if (!dialogContext.mounted) {
      return;
    }
    Navigator.of(dialogContext).pop();
    if (!mounted) {
      return;
    }
    _reloadScenes();
    showIsekaiMessage(context, 'Estrutura criada');
  }

  Future<void> _showStructureActions(Structure structure) async {
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('structure_actions_dialog'),
          title: Text(structure.name),
          content: const Text('O que deseja fazer com esta estrutura?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('favorite_structure_button'),
              onPressed: () => Navigator.of(dialogContext).pop('favorite'),
              child: Text(
                structure.favorite ? 'Remover dos favoritos' : 'Favoritar',
              ),
            ),
            TextButton(
              key: const Key('move_structure_button'),
              onPressed: () => Navigator.of(dialogContext).pop('move'),
              child: const Text('Mover'),
            ),
            TextButton(
              key: const Key('rename_structure_button'),
              onPressed: () => Navigator.of(dialogContext).pop('rename'),
              child: const Text('Renomear'),
            ),
            TextButton(
              key: const Key('delete_structure_button'),
              onPressed: () => Navigator.of(dialogContext).pop('delete'),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (!mounted || action == null) {
      return;
    }
    if (action == 'favorite') {
      await _toggleStructureFavorite(structure);
    } else if (action == 'move') {
      await _showMoveItemSheet(structure: structure);
    } else if (action == 'rename') {
      await _renameStructure(structure);
    } else if (action == 'delete') {
      await _confirmDeleteStructure(structure);
    }
  }

  Future<void> _renameStructure(Structure structure) async {
    final controller = TextEditingController(text: structure.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('rename_structure_dialog'),
          title: const Text('Renomear estrutura'),
          content: TextField(
            key: const Key('rename_structure_field'),
            controller: controller,
            decoration: const InputDecoration(labelText: 'Nome'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('rename_structure_save_button'),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    final structureId = structure.id;
    if (!mounted || structureId == null || newName == null || newName.isEmpty) {
      return;
    }
    await DatabaseHelper.instance.renameStructure(structureId, newName);
    if (!mounted) {
      return;
    }
    _reloadScenes();
    showIsekaiMessage(context, 'Estrutura renomeada');
  }

  Future<void> _confirmDeleteStructure(Structure structure) async {
    final structureId = structure.id;
    if (structureId == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_structure_dialog'),
          title: const Text('Excluir estrutura'),
          content: Text(
            "Deseja excluir a estrutura '${structure.name}'? "
            'Os blocos serão removidos, mas os ambientes continuarão no mundo.',
          ),
          actions: [
            TextButton(
              key: const Key('cancel_delete_structure_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_structure_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await DatabaseHelper.instance.deleteStructure(structureId);
    if (!mounted) {
      return;
    }
    _reloadScenes();
    showIsekaiMessage(context, 'Estrutura excluída');
  }

  Future<void> _showEnvironmentActions(Scene scene) async {
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('environment_actions_dialog'),
          title: Text(scene.name),
          content: const Text('O que deseja fazer com este ambiente?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('favorite_environment_button'),
              onPressed: () => Navigator.of(dialogContext).pop('favorite'),
              child: Text(
                scene.favorite ? 'Remover dos favoritos' : 'Favoritar',
              ),
            ),
            TextButton(
              key: const Key('move_environment_button'),
              onPressed: () => Navigator.of(dialogContext).pop('move'),
              child: const Text('Mover'),
            ),
            TextButton(
              key: const Key('rename_environment_button'),
              onPressed: () => Navigator.of(dialogContext).pop('rename'),
              child: const Text('Renomear'),
            ),
            TextButton(
              key: const Key('delete_environment_button'),
              onPressed: () => Navigator.of(dialogContext).pop('delete'),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (!mounted || action == null) {
      return;
    }
    if (action == 'favorite') {
      await _toggleEnvironmentFavorite(scene);
    } else if (action == 'move') {
      await _showMoveItemSheet(scene: scene);
    } else if (action == 'rename') {
      await _renameEnvironment(scene);
    } else if (action == 'delete') {
      await _confirmDeleteEnvironment(scene);
    }
  }

  Future<void> _renameEnvironment(Scene scene) async {
    final controller = TextEditingController(text: scene.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('rename_environment_dialog'),
          title: const Text('Renomear lugar'),
          content: TextField(
            key: const Key('rename_environment_field'),
            controller: controller,
            decoration: const InputDecoration(labelText: 'Nome'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('rename_environment_save_button'),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || newName == null || newName.isEmpty) {
      return;
    }
    await DatabaseHelper.instance.updateScene(scene.copyWith(name: newName));
    if (!mounted) {
      return;
    }
    _reloadScenes();
    showIsekaiMessage(context, 'Lugar renomeado');
  }

  Future<void> _confirmDeleteEnvironment(Scene scene) async {
    final sceneId = scene.id;
    if (sceneId == null) {
      return;
    }
    final usedBy = await DatabaseHelper.instance.getStructuresUsingScene(
      sceneId,
    );
    if (!mounted) {
      return;
    }
    final warning = usedBy.isEmpty
        ? ''
        : ' Ele aparece em ${usedBy.length} estrutura(s); '
              'os blocos continuarão como órfãos.';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_environment_dialog'),
          title: const Text('Excluir lugar'),
          content: Text(
            "Deseja excluir o ambiente '${scene.name}'?$warning "
            'As peças e as memórias das peças serão removidas.',
          ),
          actions: [
            TextButton(
              key: const Key('cancel_delete_environment_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_environment_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await DatabaseHelper.instance.deleteScene(sceneId);
    if (!mounted) {
      return;
    }
    _reloadScenes();
    showIsekaiMessage(context, 'Lugar excluído');
  }

  Future<void> _confirmExportBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('export_backup_dialog'),
          title: const Text('Exportar backup'),
          content: const Text(
            'O backup .zip inclui cenas, objetos, memórias e imagens da galeria. O arquivo pode ser grande, mas preserva as fotos para restaurar tudo depois.',
          ),
          actions: [
            TextButton(
              key: const Key('cancel_export_backup_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_export_backup_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Exportar'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }

    try {
      final path = await BackupService().exportZip();
      await Share.shareXFiles([XFile(path)], text: 'Backup do SKE (zip)');
      if (!mounted) {
        return;
      }
      showIsekaiMessage(context, 'Backup exportado');
    } catch (e) {
      if (!mounted) {
        return;
      }
      showIsekaiMessage(context, 'Erro ao exportar backup: $e');
    }
  }

  Future<void> _confirmImportBackup() async {
    try {
      final pickResult = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'zip'],
      );
      if (pickResult == null || pickResult.files.isEmpty) {
        return;
      }
      final path = pickResult.files.single.path;
      if (path == null) {
        return;
      }
      final prepared = await BackupService().prepare(path);
      try {
        if (!mounted) {
          return;
        }
        final parsed = prepared.parsed;

        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              key: const Key('import_backup_preview_dialog'),
              title: const Text('Importar backup'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Substituir todo o universo por:\n'
                      '• ${parsed.preview.sceneCount} cena(s)\n'
                      '• ${parsed.preview.hotspotCount} objeto(s)\n'
                      '• ${parsed.preview.memoryCount} memória(s)\n'
                      '• ${parsed.preview.associationCount} associação(ões)',
                    ),
                    if (parsed.preview.exportedAt != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Exportado em: '
                        '${parsed.preview.exportedAt!.toIso8601String()}',
                      ),
                    ],
                    if (parsed.preview.warnings.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...parsed.preview.warnings.map(
                        (w) => Text(
                          'Atenção: $w',
                          style: const TextStyle(color: Colors.amber),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'Essa operação apaga os dados atuais. '
                      'Não pode ser desfeita.',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  key: const Key('cancel_import_backup_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('confirm_import_backup_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Substituir Tudo'),
                ),
              ],
            );
          },
        );

        if (confirmed != true || !mounted) {
          return;
        }

        await prepared.execute();

        if (!mounted) {
          return;
        }
        _reloadScenes();
        showIsekaiMessage(context, 'Universo substituído');
      } finally {
        await prepared.dispose();
      }
    } on ImportException catch (e) {
      if (!mounted) {
        return;
      }
      showIsekaiMessage(context, 'Falha na importação: ${e.message}');
    } catch (e) {
      if (!mounted) {
        return;
      }
      showIsekaiMessage(context, 'Erro inesperado ao importar: $e');
    }
  }

  Future<void> _toggleEnvironmentFavorite(Scene scene) async {
    final id = scene.id;
    if (id == null) return;
    await DatabaseHelper.instance.setSceneFavorite(id, !scene.favorite);
    if (!mounted) return;
    _reloadScenes();
    showIsekaiMessage(
      context,
      scene.favorite ? 'Removido dos favoritos' : 'Adicionado aos favoritos',
    );
  }

  Future<void> _toggleStructureFavorite(Structure structure) async {
    final id = structure.id;
    if (id == null) return;
    await DatabaseHelper.instance.setStructureFavorite(id, !structure.favorite);
    if (!mounted) return;
    _reloadScenes();
    showIsekaiMessage(
      context,
      structure.favorite
          ? 'Removido dos favoritos'
          : 'Adicionado aos favoritos',
    );
  }

  String _folderPathLabel(List<Folder> folders, int? folderId) {
    if (folderId == null) return 'Raiz do mundo';
    final byId = {for (final folder in folders) folder.id: folder};
    final names = <String>[];
    var current = byId[folderId];
    final visited = <int>{};
    while (current != null && visited.add(current.id!)) {
      names.add(current.name);
      current = current.parentId == null ? null : byId[current.parentId];
    }
    if (names.isEmpty) return 'Raiz do mundo';
    return names.reversed.join(' / ');
  }

  List<({Folder folder, int depth})> _folderTree(
    List<Folder> folders,
    int? worldId,
  ) {
    final inWorld =
        folders.where((folder) => folder.worldId == worldId).toList()
          ..sort((a, b) {
            final order = a.sortOrder.compareTo(b.sortOrder);
            if (order != 0) return order;
            return (a.id ?? 0).compareTo(b.id ?? 0);
          });
    final children = <int?, List<Folder>>{};
    for (final folder in inWorld) {
      final parent = folder.parentId;
      final safeParent = inWorld.any((f) => f.id == parent) ? parent : null;
      children.putIfAbsent(safeParent, () => []).add(folder);
    }
    final result = <({Folder folder, int depth})>[];
    final visited = <int>{};
    void visit(int? parentId, int depth) {
      for (final folder in children[parentId] ?? const <Folder>[]) {
        final id = folder.id;
        if (id == null || !visited.add(id)) continue;
        result.add((folder: folder, depth: depth));
        visit(id, depth + 1);
      }
    }

    visit(null, 0);
    return result;
  }

  Future<void> _showWorldManager() async {
    final worlds = await DatabaseHelper.instance.getAllWorlds();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          key: const Key('world_manager_sheet'),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
          ),
          decoration: BoxDecoration(
            color: IsekaiColors.surfaceHigh,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.6)),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Seus mundos',
                        style: TextStyle(
                          fontFamily: isekaiSerif,
                          fontSize: 20,
                          color: IsekaiColors.goldSoft,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('create_world_button'),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _showCreateWorldDialog();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Novo mundo'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: Material(
                    color: Colors.transparent,
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final world in worlds)
                          ListTile(
                            key: Key('world_manage_row_${world.id}'),
                            selected: world.id == _selectedWorldId,
                            leading: const Icon(
                              Icons.public,
                              color: IsekaiColors.gold,
                            ),
                            title: Text(
                              world.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              setState(() {
                                _selectedWorldId = world.id;
                                _selectedFolderId = null;
                                _filter = _HubFilter.all;
                              });
                              _reloadScenes();
                            },
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  key: Key('rename_world_button_${world.id}'),
                                  tooltip: 'Renomear mundo',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    _showRenameWorldDialog(world);
                                  },
                                ),
                                IconButton(
                                  key: Key('delete_world_button_${world.id}'),
                                  tooltip: 'Excluir mundo',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    _confirmDeleteWorld(world);
                                  },
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCreateWorldDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('create_world_dialog'),
          title: const Text('Novo mundo'),
          content: TextField(
            key: const Key('new_world_name_field'),
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nome do mundo'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('save_world_button'),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || name == null) return;
    final finalName = name.isEmpty ? 'Novo mundo' : name;
    final now = DateTime.now();
    final id = await DatabaseHelper.instance.insertWorld(
      World(name: finalName, createdAt: now, updatedAt: now),
    );
    if (!mounted) return;
    setState(() {
      _selectedWorldId = id;
      _selectedFolderId = null;
      _filter = _HubFilter.all;
    });
    _reloadScenes();
    showIsekaiMessage(context, 'Mundo criado');
  }

  Future<void> _showRenameWorldDialog(World world) async {
    final id = world.id;
    if (id == null) return;
    final controller = TextEditingController(text: world.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('rename_world_dialog'),
          title: const Text('Renomear mundo'),
          content: TextField(
            key: const Key('rename_world_field'),
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nome do mundo'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('save_rename_world_button'),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || name == null || name.isEmpty) return;
    await DatabaseHelper.instance.renameWorld(id, name);
    if (!mounted) return;
    _reloadScenes();
    showIsekaiMessage(context, 'Mundo renomeado');
  }

  Future<void> _confirmDeleteWorld(World world) async {
    final id = world.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_world_dialog'),
          title: const Text('Excluir mundo'),
          content: Text(
            "Excluir o mundo '${world.name}'? Só é possível excluir um mundo "
            'vazio e nunca o último mundo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_world_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    final deleted = await DatabaseHelper.instance.deleteWorld(id);
    if (!mounted) return;
    if (deleted == 0) {
      showIsekaiMessage(
        context,
        'Não foi possível excluir: o mundo precisa estar vazio e não pode ser o último.',
      );
      return;
    }
    _reloadScenes();
    showIsekaiMessage(context, 'Mundo excluído');
  }

  Future<void> _showFolderBrowser() async {
    final worlds = await DatabaseHelper.instance.getAllWorlds();
    final folders = await DatabaseHelper.instance.getAllFolders();
    if (!mounted) return;
    final worldId =
        _selectedWorldId ?? (worlds.isEmpty ? null : worlds.first.id);
    if (worldId == null) return;
    World? world;
    for (final candidate in worlds) {
      if (candidate.id == worldId) {
        world = candidate;
        break;
      }
    }
    final tree = _folderTree(folders, worldId);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          key: const Key('folder_browser_sheet'),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
          ),
          decoration: BoxDecoration(
            color: IsekaiColors.surfaceHigh,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.6)),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pastas de ${world?.name ?? 'Meu mundo'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: isekaiSerif,
                          fontSize: 20,
                          color: IsekaiColors.goldSoft,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('browser_create_folder_button'),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _showCreateFolderDialog(parentId: _selectedFolderId);
                      },
                      icon: const Icon(Icons.create_new_folder_outlined),
                      label: const Text('Nova pasta'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: Material(
                    color: Colors.transparent,
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ListTile(
                          key: const Key('folder_option_root'),
                          selected: _selectedFolderId == null,
                          leading: const Icon(Icons.home_outlined),
                          title: const Text('Raiz do mundo'),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            setState(() => _selectedFolderId = null);
                            _reloadScenes();
                          },
                        ),
                        for (final entry in tree)
                          ListTile(
                            key: Key('folder_option_${entry.folder.id}'),
                            selected: entry.folder.id == _selectedFolderId,
                            contentPadding: EdgeInsets.only(
                              left: 16 + entry.depth * 18.0,
                              right: 0,
                            ),
                            leading: Icon(
                              entry.depth == 0
                                  ? Icons.folder_outlined
                                  : Icons.subdirectory_arrow_right,
                              color: IsekaiColors.gold,
                            ),
                            title: Text(
                              entry.folder.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              setState(
                                () => _selectedFolderId = entry.folder.id,
                              );
                              _reloadScenes();
                            },
                            trailing: PopupMenuButton<String>(
                              key: Key('folder_menu_${entry.folder.id}'),
                              tooltip: 'Opções da pasta',
                              onSelected: (action) {
                                Navigator.of(sheetContext).pop();
                                if (action == 'rename') {
                                  _showRenameFolderDialog(entry.folder);
                                } else if (action == 'move') {
                                  _showMoveFolderDialog(entry.folder);
                                } else if (action == 'delete') {
                                  _confirmDeleteFolder(entry.folder);
                                }
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem<String>(
                                  key: Key('rename_folder_${entry.folder.id}'),
                                  value: 'rename',
                                  child: const Text('Renomear'),
                                ),
                                PopupMenuItem<String>(
                                  key: Key('move_folder_${entry.folder.id}'),
                                  value: 'move',
                                  child: const Text('Mover pasta'),
                                ),
                                PopupMenuItem<String>(
                                  key: Key('delete_folder_${entry.folder.id}'),
                                  value: 'delete',
                                  child: const Text('Excluir pasta'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCreateFolderDialog({int? parentId}) async {
    final worldId =
        _selectedWorldId ??
        await DatabaseHelper.instance.getOrCreateDefaultWorld();
    if (!mounted) return;
    final folders = await DatabaseHelper.instance.getFoldersForWorld(worldId);
    if (!mounted) return;
    final controller = TextEditingController();
    var selectedParent = parentId ?? 0;
    final tree = _folderTree(folders, worldId);
    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              key: const Key('create_folder_dialog'),
              title: const Text('Nova pasta'),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('new_folder_name_field'),
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Nome da pasta',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Dentro de'),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      key: const Key('folder_parent_selector'),
                      initialValue: selectedParent,
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem<int>(
                          value: 0,
                          child: Text('Raiz do mundo'),
                        ),
                        for (final entry in tree)
                          DropdownMenuItem<int>(
                            value: entry.folder.id,
                            child: Text(
                              '${'  ' * entry.depth}${entry.folder.name}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedParent = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_folder_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || created != true) return;
    final name = controller.text.trim().isEmpty
        ? 'Nova pasta'
        : controller.text.trim();
    final now = DateTime.now();
    final folder = Folder(
      worldId: worldId,
      parentId: selectedParent == 0 ? null : selectedParent,
      name: name,
      sortOrder: folders.length,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await DatabaseHelper.instance.insertFolder(folder);
    } catch (e) {
      if (!mounted) return;
      showIsekaiMessage(context, 'Erro ao criar pasta: $e');
      return;
    }
    if (!mounted) return;
    _reloadScenes();
    showIsekaiMessage(context, 'Pasta criada');
  }

  Future<void> _showRenameFolderDialog(Folder folder) async {
    final id = folder.id;
    if (id == null) return;
    final controller = TextEditingController(text: folder.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('rename_folder_dialog'),
          title: const Text('Renomear pasta'),
          content: TextField(
            key: const Key('rename_folder_field'),
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nome da pasta'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('save_rename_folder_button'),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || name == null || name.isEmpty) return;
    await DatabaseHelper.instance.renameFolder(id, name);
    if (!mounted) return;
    _reloadScenes();
    showIsekaiMessage(context, 'Pasta renomeada');
  }

  Future<void> _showMoveFolderDialog(Folder folder) async {
    final id = folder.id;
    if (id == null) return;
    final folders = await DatabaseHelper.instance.getFoldersForWorld(
      folder.worldId,
    );
    if (!mounted) return;
    final descendants = <int>{};
    void markChildren(int parentId) {
      for (final child in folders) {
        if (child.parentId == parentId && child.id != null) {
          if (descendants.add(child.id!)) {
            markChildren(child.id!);
          }
        }
      }
    }

    markChildren(id);
    final tree = _folderTree(folders, folder.worldId);
    var selectedParent = folder.parentId ?? 0;
    final moved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              key: const Key('move_folder_dialog'),
              title: const Text('Mover pasta'),
              content: SizedBox(
                width: double.maxFinite,
                child: DropdownButtonFormField<int>(
                  key: const Key('move_folder_parent_selector'),
                  initialValue: selectedParent,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<int>(
                      value: 0,
                      child: Text('Raiz do mundo'),
                    ),
                    for (final entry in tree)
                      if (entry.folder.id != id &&
                          !descendants.contains(entry.folder.id))
                        DropdownMenuItem<int>(
                          value: entry.folder.id,
                          child: Text(
                            '${'  ' * entry.depth}${entry.folder.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedParent = value);
                    }
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_move_folder_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Mover'),
                ),
              ],
            );
          },
        );
      },
    );
    if (!mounted || moved != true) return;
    try {
      await DatabaseHelper.instance.reparentFolder(
        id,
        selectedParent == 0 ? null : selectedParent,
      );
    } catch (e) {
      if (!mounted) return;
      showIsekaiMessage(context, 'Não foi possível mover: $e');
      return;
    }
    if (!mounted) return;
    _reloadScenes();
    showIsekaiMessage(context, 'Pasta movida');
  }

  Future<void> _confirmDeleteFolder(Folder folder) async {
    final id = folder.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_folder_dialog'),
          title: const Text('Excluir pasta'),
          content: Text(
            "Excluir a pasta '${folder.name}'? As subpastas e os lugares "
            'dentro dela serão movidos para a pasta acima, sem apagar itens.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_folder_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await DatabaseHelper.instance.deleteFolder(id);
    if (!mounted) return;
    if (_selectedFolderId == id) _selectedFolderId = folder.parentId;
    _reloadScenes();
    showIsekaiMessage(context, 'Pasta excluída; itens preservados');
  }

  Future<void> _showMoveItemSheet({Scene? scene, Structure? structure}) async {
    final worlds = await DatabaseHelper.instance.getAllWorlds();
    final folders = await DatabaseHelper.instance.getAllFolders();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          key: const Key('move_item_sheet'),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
          ),
          decoration: BoxDecoration(
            color: IsekaiColors.surfaceHigh,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.6)),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Mover ${scene?.name ?? structure?.name ?? 'item'} para',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 20,
                    color: IsekaiColors.goldSoft,
                  ),
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: Material(
                    color: Colors.transparent,
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final world in worlds) ...[
                          ListTile(
                            key: Key('move_target_world_${world.id}'),
                            leading: const Icon(
                              Icons.public,
                              color: IsekaiColors.gold,
                            ),
                            title: Text('${world.name} • raiz'),
                            onTap: () => _moveItemTo(
                              sheetContext,
                              worldId: world.id!,
                              folderId: null,
                              scene: scene,
                              structure: structure,
                            ),
                          ),
                          for (final entry in _folderTree(folders, world.id))
                            ListTile(
                              key: Key('move_target_folder_${entry.folder.id}'),
                              contentPadding: EdgeInsets.only(
                                left: 16 + entry.depth * 18.0,
                                right: 16,
                              ),
                              leading: const Icon(
                                Icons.folder_outlined,
                                color: IsekaiColors.gold,
                              ),
                              title: Text(
                                entry.folder.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _moveItemTo(
                                sheetContext,
                                worldId: world.id!,
                                folderId: entry.folder.id,
                                scene: scene,
                                structure: structure,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _moveItemTo(
    BuildContext sheetContext, {
    required int worldId,
    required int? folderId,
    Scene? scene,
    Structure? structure,
  }) async {
    try {
      if (scene?.id != null) {
        await DatabaseHelper.instance.moveSceneToFolder(
          scene!.id!,
          worldId: worldId,
          folderId: folderId,
        );
      } else if (structure?.id != null) {
        await DatabaseHelper.instance.moveStructureToFolder(
          structure!.id!,
          worldId: worldId,
          folderId: folderId,
        );
      }
    } catch (e) {
      if (mounted) {
        showIsekaiMessage(context, 'Não foi possível mover: $e');
      }
      return;
    }
    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
    if (!mounted) return;
    setState(() {
      _selectedWorldId = worldId;
      _selectedFolderId = folderId;
      _filter = _HubFilter.all;
    });
    _reloadScenes();
    showIsekaiMessage(context, 'Item movido');
  }

  void _showNewPlaceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: IsekaiColors.surfaceHigh,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.6)),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Novo lugar',
                  style: TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: IsekaiColors.goldSoft,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Escolha como este lugar entra no seu mundo.',
                  style: TextStyle(fontSize: 13, color: IsekaiColors.textMuted),
                ),
                const SizedBox(height: 16),
                IsekaiOptionTile(
                  key: const Key('add_environment_button'),
                  icon: Icons.meeting_room,
                  title: 'Ambiente construído',
                  description:
                      'Monte um espaço com nome, medidas e presets de cômodo.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _showCreateEnvironmentDialog();
                  },
                ),
                const SizedBox(height: 10),
                IsekaiOptionTile(
                  key: const Key('new_structure_button'),
                  icon: Icons.domain,
                  title: 'Nova estrutura',
                  description:
                      'Crie um prédio, cidade ou planeta e empilhe ambientes.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _showCreateStructureDialog();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrganizationHeader({
    required List<World> worlds,
    required int? selectedWorldId,
    required String pathLabel,
    required int? selectedFolderId,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: IsekaiColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: IsekaiColors.gold.withValues(alpha: 0.35),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    key: const Key('world_selector'),
                    value: selectedWorldId,
                    isExpanded: true,
                    isDense: true,
                    dropdownColor: IsekaiColors.surfaceHigh,
                    icon: const Icon(
                      Icons.expand_more,
                      color: IsekaiColors.gold,
                    ),
                    style: const TextStyle(
                      color: IsekaiColors.text,
                      fontSize: 14,
                    ),
                    items: [
                      for (final world in worlds)
                        if (world.id != null)
                          DropdownMenuItem<int>(
                            value: world.id,
                            child: Text(
                              world.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _selectedWorldId = value;
                        _selectedFolderId = null;
                        _filter = _HubFilter.all;
                      });
                      _reloadScenes();
                    },
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('world_manage_button'),
              tooltip: 'Gerenciar mundos',
              icon: const Icon(Icons.language),
              onPressed: _showWorldManager,
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('folder_browser_button'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  visualDensity: VisualDensity.compact,
                  alignment: Alignment.centerLeft,
                  side: BorderSide(
                    color: IsekaiColors.gold.withValues(alpha: 0.35),
                  ),
                ),
                onPressed: _showFolderBrowser,
                icon: const Icon(Icons.folder_outlined, size: 18),
                label: Text(
                  'Pasta: $pathLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            IconButton(
              key: const Key('create_folder_button'),
              tooltip: 'Nova pasta',
              icon: const Icon(Icons.create_new_folder_outlined),
              onPressed: () =>
                  _showCreateFolderDialog(parentId: selectedFolderId),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ChoiceChip(
              key: const Key('hub_filter_all'),
              label: const Text('Todos'),
              selected: _filter == _HubFilter.all,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (_) => setState(() => _filter = _HubFilter.all),
            ),
            ChoiceChip(
              key: const Key('hub_filter_favorites'),
              label: const Text('Favoritos'),
              selected: _filter == _HubFilter.favorites,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (_) => setState(() => _filter = _HubFilter.favorites),
            ),
            ChoiceChip(
              key: const Key('hub_filter_recents'),
              label: const Text('Recentes'),
              selected: _filter == _HubFilter.recents,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (_) => setState(() => _filter = _HubFilter.recents),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ActionChip(
              key: const Key('hub_notes_button'),
              avatar: const Icon(Icons.menu_book, size: 16),
              label: const Text('Grimório'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onPressed: _openGrimoire,
            ),
            ActionChip(
              key: const Key('hub_search_button'),
              avatar: const Icon(Icons.search, size: 16),
              label: const Text('Busca'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onPressed: _openGlobalSearch,
            ),
            ActionChip(
              key: const Key('hub_routes_button'),
              avatar: const Icon(Icons.route, size: 16),
              label: const Text('Percursos'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onPressed: _openRoutes,
            ),
          ],
        ),
      ],
    );
  }

  String _structureDetail(Structure structure, int blockCount) {
    final kind = _structureKindLabels[structure.kind] ?? 'Estrutura';
    final floors = blockCount == 1 ? '1 andar' : '$blockCount andares';
    return '$kind • $floors';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Tooltip(
          message: 'Mundo atual',
          child: Text('Universo Mental'),
        ),
        actions: [
          IconButton(
            key: const Key('open_universe_map_button'),
            icon: const Icon(Icons.public),
            tooltip: 'Mapa-múndi',
            onPressed: _openUniverseMap,
          ),
          PopupMenuButton<String>(
            key: const Key('overflow_menu_button'),
            tooltip: 'Mais opções',
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'export') {
                _confirmExportBackup();
              } else if (value == 'import') {
                _confirmImportBackup();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                key: Key('export_backup_button'),
                value: 'export',
                child: _OverflowMenuRow(
                  icon: Icons.share,
                  label: 'Exportar backup',
                ),
              ),
              PopupMenuItem<String>(
                key: Key('import_backup_button'),
                value: 'import',
                child: _OverflowMenuRow(
                  icon: Icons.file_download,
                  label: 'Importar backup',
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_scene_button'),
        tooltip: 'Novo lugar',
        onPressed: _showNewPlaceSheet,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<_HubData>(
        future: _hubFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Erro ao carregar lugares: ${snapshot.error}'),
            );
          }

          final data = snapshot.data ?? const _HubData();
          if (data.isEmpty) {
            return _EmptyPlacesState(onCreate: _showNewPlaceSheet);
          }

          final worldIds = data.worlds
              .map((world) => world.id)
              .whereType<int>()
              .toSet();
          final selectedWorldId =
              (_selectedWorldId != null && worldIds.contains(_selectedWorldId))
              ? _selectedWorldId
              : (data.worlds.isEmpty ? null : data.worlds.first.id);
          final worldFolders = data.folders
              .where((folder) => folder.worldId == selectedWorldId)
              .toList();
          final selectedFolderId =
              worldFolders.any((folder) => folder.id == _selectedFolderId)
              ? _selectedFolderId
              : null;
          final pathLabel = _folderPathLabel(data.folders, selectedFolderId);

          bool inScope(Scene scene) {
            if (selectedWorldId != null &&
                (scene.worldId ?? selectedWorldId) != selectedWorldId) {
              return false;
            }
            if (selectedFolderId != null) {
              return scene.folderId == selectedFolderId;
            }
            return scene.folderId == null;
          }

          bool structureInScope(Structure structure) {
            if (selectedWorldId != null &&
                (structure.worldId ?? selectedWorldId) != selectedWorldId) {
              return false;
            }
            if (selectedFolderId != null) {
              return structure.folderId == selectedFolderId;
            }
            return structure.folderId == null;
          }

          var environments = data.environments.where(inScope).toList();
          var structures = data.structures.where(structureInScope).toList();
          if (_filter == _HubFilter.favorites) {
            environments = environments.where((s) => s.favorite).toList();
            structures = structures.where((s) => s.favorite).toList();
          } else if (_filter == _HubFilter.recents) {
            environments =
                environments.where((s) => s.lastOpenedAt != null).toList()
                  ..sort((a, b) => b.lastOpenedAt!.compareTo(a.lastOpenedAt!));
            structures =
                structures.where((s) => s.lastOpenedAt != null).toList()
                  ..sort((a, b) => b.lastOpenedAt!.compareTo(a.lastOpenedAt!));
          }

          String emptyMessage;
          if (_filter == _HubFilter.favorites) {
            emptyMessage = 'Nenhum favorito nesta pasta ou mundo.';
          } else if (_filter == _HubFilter.recents) {
            emptyMessage = 'Nenhum item recente nesta pasta ou mundo.';
          } else {
            emptyMessage = 'Esta pasta ainda está vazia.';
          }

          return ListView(
            key: const Key('scene_list'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _buildOrganizationHeader(
                worlds: data.worlds,
                selectedWorldId: selectedWorldId,
                pathLabel: pathLabel,
                selectedFolderId: selectedFolderId,
              ),
              const SizedBox(height: 4),
              if (environments.isEmpty && structures.isEmpty)
                Padding(
                  key: const Key('folder_empty_state'),
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Text(
                    emptyMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: IsekaiColors.textMuted),
                  ),
                ),
              if (structures.isNotEmpty) ...[
                const _HubSectionTitle('Estruturas'),
                for (final structure in structures) ...[
                  IsekaiPlaceCard(
                    key: Key('structure_tile_${structure.id}'),
                    icon: Icons.domain,
                    title: structure.name,
                    detail: structure.favorite
                        ? '★ ${_structureDetail(structure, data.blockCounts[structure.id] ?? 0)}'
                        : _structureDetail(
                            structure,
                            data.blockCounts[structure.id] ?? 0,
                          ),
                    onTap: () => _openStructure(structure),
                    onLongPress: () => _showStructureActions(structure),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              if (environments.isNotEmpty) ...[
                const _HubSectionTitle('Ambientes'),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    key: const Key('scene_carousel'),
                    scrollDirection: Axis.horizontal,
                    itemCount: environments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final scene = environments[index];
                      return SizedBox(
                        width: 264,
                        child: IsekaiPlaceCard(
                          key: Key('scene_tile_${scene.id}'),
                          icon: Icons.meeting_room,
                          title: scene.name,
                          detail: scene.favorite
                              ? '★ ${_environmentMeasureLabel(scene)}'
                              : _environmentMeasureLabel(scene),
                          onTap: () => _openEnvironment(scene),
                          onLongPress: () => _showEnvironmentActions(scene),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}

enum _HubFilter { all, favorites, recents }

class _HubData {
  final List<World> worlds;
  final List<Folder> folders;
  final List<Scene> environments;
  final List<Structure> structures;
  final Map<int, int> blockCounts;

  const _HubData({
    this.worlds = const [],
    this.folders = const [],
    this.environments = const [],
    this.structures = const [],
    this.blockCounts = const {},
  });

  bool get isEmpty => environments.isEmpty && structures.isEmpty;
}

class _HubSectionTitle extends StatelessWidget {
  const _HubSectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: isekaiSerif,
          fontSize: 15,
          letterSpacing: 1.5,
          color: IsekaiColors.gold.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}

class _EmptyPlacesState extends StatelessWidget {
  const _EmptyPlacesState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IsekaiIconFrame(
              icon: Icons.explore_outlined,
              size: 72,
              iconSize: 38,
            ),
            const SizedBox(height: 18),
            const Text(
              'Nenhum lugar neste mundo ainda',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: isekaiSerif,
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: IsekaiColors.text,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Crie seu primeiro lugar para começar a construir seu mundo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: IsekaiColors.textMuted, height: 1.35),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              key: const Key('empty_create_place_button'),
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('Criar primeiro lugar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverflowMenuRow extends StatelessWidget {
  const _OverflowMenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: IsekaiColors.gold),
        const SizedBox(width: 10),
        Text(label),
      ],
    );
  }
}
