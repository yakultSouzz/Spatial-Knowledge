import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:ske/services/file_service.dart';
import 'package:ske/services/import_service.dart';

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
              backgroundColor: const Color(0xFF1E1E1E),
              title: const Text('Nova cena'),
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
      ScaffoldMessenger.of(
        dialogContext,
      ).showSnackBar(const SnackBar(content: Text('Informe o nome da cena')));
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
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Cena criada com sucesso')));
  }

  Future<void> _confirmExportBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('export_backup_dialog'),
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Exportar backup'),
          content: const Text(
            'O backup inclui todas as cenas, objetos e memórias. Imagens da galeria não serão incluídas neste arquivo, apenas os textos e caminhos.',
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
      final path = await DatabaseHelper.instance.exportDatabaseToJson();
      await Share.shareXFiles([XFile(path)], text: 'Backup do SKE');
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao exportar backup: $e')),
      );
    }
  }

  Future<void> _confirmImportBackup() async {
    try {
      final pickResult = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (pickResult == null || pickResult.files.isEmpty) {
        return;
      }
      final path = pickResult.files.single.path;
      if (path == null) {
        return;
      }
      final content = await File(path).readAsString();
      final parsed = await ImportService().parse(content);

      if (!mounted) {
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            key: const Key('import_backup_preview_dialog'),
            backgroundColor: const Color(0xFF1E1E1E),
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

      await ImportService().execute(parsed);

      if (!mounted) {
        return;
      }
      _reloadScenes();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Universo substituído com sucesso')),
      );
    } on ImportException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha na importação: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro inesperado ao importar: $e')),
      );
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
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Excluir cena'),
          content: Text(
            "Deseja excluir a cena '${scene.name}'? Todos os pontos de interesse e portais desta cena serão removidos.",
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Cena excluída')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Universo Mental'),
        backgroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('open_universe_map_button'),
            icon: const Icon(Icons.hub),
            tooltip: 'Mapa do Universo',
            onPressed: _openUniverseMap,
          ),
          IconButton(
            key: const Key('export_backup_button'),
            icon: const Icon(Icons.share),
            tooltip: 'Exportar backup',
            onPressed: _confirmExportBackup,
          ),
          IconButton(
            key: const Key('import_backup_button'),
            icon: const Icon(Icons.file_download),
            tooltip: 'Importar backup',
            onPressed: _confirmImportBackup,
          ),
          IconButton(
            icon: const Icon(Icons.meeting_room),
            tooltip: 'Quarto (protótipo)',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const RoomScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_scene_button'),
        backgroundColor: Colors.amber,
        foregroundColor: Colors.black,
        tooltip: 'Adicionar cena',
        onPressed: _showCreateSceneDialog,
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
              child: Text('Erro ao carregar cenas: ${snapshot.error}'),
            );
          }

          final scenes = snapshot.data ?? const <Scene>[];
          if (scenes.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.public_off,
                      size: 72,
                      color: Colors.amber,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Seu Universo Mental está vazio',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Crie sua primeira cena para começar a construir seu mundo.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      key: const Key('empty_create_scene_button'),
                      onPressed: _showCreateSceneDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Criar Minha Primeira Cena'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            key: const Key('scene_list'),
            padding: const EdgeInsets.all(16),
            itemCount: scenes.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final scene = scenes[index];
              return Card(
                color: const Color(0xFF1E1E1E),
                child: ListTile(
                  key: Key('scene_tile_${scene.id}'),
                  leading: const Icon(Icons.public, color: Colors.amber),
                  title: Text(scene.name),
                  subtitle: Text(
                    scene.imagePath,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openScene(scene),
                  onLongPress: () => _confirmDeleteScene(scene),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
