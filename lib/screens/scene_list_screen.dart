import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:ske/services/backup_service.dart';
import 'package:ske/services/file_service.dart';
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

const String _photoDetail = 'Cena com foto';

class SceneListScreen extends StatefulWidget {
  const SceneListScreen({super.key});

  @override
  State<SceneListScreen> createState() => _SceneListScreenState();
}

class _SceneListScreenState extends State<SceneListScreen> {
  late Future<List<Scene>> _scenesFuture;

  @override
  void initState() {
    super.initState();
    _scenesFuture = DatabaseHelper.instance.getAllScenes();
  }

  void _reloadScenes() {
    setState(() {
      _scenesFuture = DatabaseHelper.instance.getAllScenes();
    });
  }

  Future<void> _openScene(Scene scene) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => SceneViewer(scene: scene)),
    );
    if (!mounted) {
      return;
    }
    _reloadScenes();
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

  Future<void> _openUniverseMap() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => const UniverseMapScreen()),
    );
    if (!mounted) {
      return;
    }
    _reloadScenes();
  }

  void _showCreateSceneDialog() {
    final nameController = TextEditingController();
    String? selectedImagePath;
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Nova cena com foto'),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      key: const Key('new_scene_name_field'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome da Nova Cena',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      key: const Key('pick_new_scene_image_button'),
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Escolher Imagem da Galeria'),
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
                        setDialogState(() => selectedImagePath = savedPath);
                      },
                    ),
                    if (selectedImagePath != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        selectedImagePath!,
                        key: const Key('new_scene_image_path'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  key: const Key('cancel_scene_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_scene_button'),
                  onPressed: () => _createScene(
                    dialogContext,
                    nameController.text.trim(),
                    selectedImagePath,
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

  Future<void> _createScene(
    BuildContext dialogContext,
    String name,
    String? imagePath,
  ) async {
    if (name.isEmpty) {
      showIsekaiMessage(dialogContext, 'Informe o nome do lugar');
      return;
    }

    await DatabaseHelper.instance.insertScene(
      Scene(
        name: name,
        imagePath: imagePath?.isNotEmpty == true
            ? imagePath!
            : 'assets/salar.jpg',
        createdAt: DateTime.now(),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_environment_dialog'),
          title: const Text('Excluir lugar'),
          content: Text(
            "Deseja excluir o ambiente '${scene.name}'? As peças e as memórias das peças serão removidas.",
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

  Future<void> _confirmDeleteScene(Scene scene) async {
    final sceneId = scene.id;
    if (sceneId == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_scene_dialog'),
          title: const Text('Excluir lugar'),
          content: Text(
            "Deseja excluir o lugar '${scene.name}'? Todos os pontos de interesse e portais deste lugar serão removidos.",
          ),
          actions: [
            TextButton(
              key: const Key('cancel_delete_scene_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_scene_button'),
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
                  key: const Key('new_photo_place_option'),
                  icon: Icons.photo_camera,
                  title: 'Cena com foto',
                  description:
                      'Use uma imagem da galeria como pano de fundo do lugar.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _showCreateSceneDialog();
                  },
                ),
                const SizedBox(height: 10),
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
              ],
            ),
          ),
        );
      },
    );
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
      body: FutureBuilder<List<Scene>>(
        future: _scenesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Erro ao carregar lugares: ${snapshot.error}'),
            );
          }

          final scenes = snapshot.data ?? const <Scene>[];
          if (scenes.isEmpty) {
            return _EmptyPlacesState(onCreate: _showNewPlaceSheet);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(
                  'Lugares',
                  style: TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 15,
                    letterSpacing: 1.5,
                    color: IsekaiColors.gold.withValues(alpha: 0.9),
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  key: const Key('scene_list'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: scenes.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final scene = scenes[index];
                    final isEnvironment = scene.type == 'environment';
                    return IsekaiPlaceCard(
                      key: Key('scene_tile_${scene.id}'),
                      icon: isEnvironment
                          ? Icons.meeting_room
                          : Icons.photo_camera,
                      title: scene.name,
                      detail: isEnvironment
                          ? _environmentMeasureLabel(scene)
                          : _photoDetail,
                      onTap: () => isEnvironment
                          ? _openEnvironment(scene)
                          : _openScene(scene),
                      onLongPress: () => isEnvironment
                          ? _showEnvironmentActions(scene)
                          : _confirmDeleteScene(scene),
                    );
                  },
                ),
              ),
            ],
          );
        },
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
