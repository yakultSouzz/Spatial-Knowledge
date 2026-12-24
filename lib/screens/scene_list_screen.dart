import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/room_screen.dart';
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

  @override
  void initState() {
    super.initState();
    _hubFuture = _loadHub();
  }

  Future<_HubData> _loadHub() async {
    final results = await Future.wait<Object>([
      DatabaseHelper.instance.getAllScenes(),
      DatabaseHelper.instance.getAllStructures(),
      DatabaseHelper.instance.getAllStructureBlocks(),
    ]);
    final scenes = results[0] as List<Scene>;
    final structures = results[1] as List<Structure>;
    final blocks = results[2] as List<StructureBlock>;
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
    return _HubData(
      environments: environments,
      structures: structures,
      blockCounts: blockCounts,
    );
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
      Structure(name: finalName, kind: kind, createdAt: now, updatedAt: now),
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
    if (action == 'rename') {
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
    if (action == 'rename') {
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

          return ListView(
            key: const Key('scene_list'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (data.structures.isNotEmpty) ...[
                const _HubSectionTitle('Estruturas'),
                for (final structure in data.structures) ...[
                  IsekaiPlaceCard(
                    key: Key('structure_tile_${structure.id}'),
                    icon: Icons.domain,
                    title: structure.name,
                    detail: _structureDetail(
                      structure,
                      data.blockCounts[structure.id] ?? 0,
                    ),
                    onTap: () => _openStructure(structure),
                    onLongPress: () => _showStructureActions(structure),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              if (data.environments.isNotEmpty) ...[
                const _HubSectionTitle('Ambientes'),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    key: const Key('scene_carousel'),
                    scrollDirection: Axis.horizontal,
                    itemCount: data.environments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final scene = data.environments[index];
                      return SizedBox(
                        width: 264,
                        child: IsekaiPlaceCard(
                          key: Key('scene_tile_${scene.id}'),
                          icon: Icons.meeting_room,
                          title: scene.name,
                          detail: _environmentMeasureLabel(scene),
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

class _HubData {
  final List<Scene> environments;
  final List<Structure> structures;
  final Map<int, int> blockCounts;

  const _HubData({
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
