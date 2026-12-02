import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/memory_viewer.dart';

class SceneViewer extends StatefulWidget {
  const SceneViewer({super.key, required this.scene});

  final Scene scene;

  @override
  State<SceneViewer> createState() => _SceneViewerState();
}

class _SceneViewerState extends State<SceneViewer> {
  late Future<_SceneData> _sceneDataFuture;
  bool isCreatingMode = false;

  @override
  void initState() {
    super.initState();
    _sceneDataFuture = _loadSceneData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.scene.name),
        backgroundColor: Colors.black.withValues(alpha: 0.5),
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_hotspot_button'),
        backgroundColor: Colors.amber,
        foregroundColor: Colors.black,
        tooltip: 'Adicionar hotspot',
        onPressed: _enableCreatingMode,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<_SceneData>(
        future: _sceneDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Erro ao carregar a cena: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: Text('Nenhuma cena encontrada.'));
          }

          final sceneData = snapshot.data!;
          return LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      key: const Key('image_tap_area'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: isCreatingMode
                          ? (details) => _handleImageTap(
                              details,
                              constraints,
                              sceneData.scene,
                            )
                          : null,
                      child: sceneData.scene.imagePath.startsWith('http')
                          ? Image.network(
                              sceneData.scene.imagePath,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: double.infinity,
                            )
                          : Image.asset(
                              sceneData.scene.imagePath,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: double.infinity,
                            ),
                    ),
                  ),
                  ...sceneData.hotspots.map(
                    (hotspot) => _buildHotspot(context, hotspot, constraints),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<_SceneData> _loadSceneData() async {
    final helper = DatabaseHelper.instance;
    final scene = widget.scene;
    final sceneId = scene.id;
    if (sceneId == null) {
      throw StateError('A cena selecionada não possui um ID válido.');
    }
    final hotspots = await helper.getHotspotsForScene(sceneId);
    return _SceneData(scene, hotspots);
  }

  void _enableCreatingMode() {
    setState(() {
      isCreatingMode = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Toque na imagem para adicionar um ponto')),
    );
  }

  void _handleImageTap(
    TapDownDetails details,
    BoxConstraints constraints,
    Scene scene,
  ) {
    final sceneId = scene.id;
    if (sceneId == null) {
      return;
    }
    final x = constraints.maxWidth == 0
        ? 0.0
        : (details.localPosition.dx / constraints.maxWidth)
              .clamp(0.0, 1.0)
              .toDouble();
    final y = constraints.maxHeight == 0
        ? 0.0
        : (details.localPosition.dy / constraints.maxHeight)
              .clamp(0.0, 1.0)
              .toDouble();
    _showCreateHotspotDialog(sceneId, x, y);
  }

  void _showCreateHotspotDialog(int sceneId, double x, double y) {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Novo hotspot'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('new_memory_title_field'),
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Título da Memória',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('new_memory_content_field'),
                  controller: contentController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Conteúdo Inicial',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('cancel_hotspot_button'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('save_hotspot_button'),
              onPressed: () => _createHotspotAndMemory(
                dialogContext,
                sceneId,
                x,
                y,
                titleController.text.trim(),
                contentController.text.trim(),
              ),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      titleController.dispose();
      contentController.dispose();
    });
  }

  Future<void> _createHotspotAndMemory(
    BuildContext dialogContext,
    int sceneId,
    double x,
    double y,
    String title,
    String content,
  ) async {
    if (title.isEmpty) {
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        const SnackBar(content: Text('Informe o título da memória')),
      );
      return;
    }

    final now = DateTime.now();
    final memoryId = await DatabaseHelper.instance.insertMemory(
      Memory(
        title: title,
        contentMarkdown: jsonEncode([
          {'insert': content},
          {'insert': '\n'},
        ]),
        createdAt: now,
        updatedAt: now,
      ),
    );
    final hotspotId = await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: x,
        yCoord: y,
        type: 'memory',
        label: title,
      ),
    );
    await DatabaseHelper.instance.insertAssociation(
      Association(
        hotspotId: hotspotId,
        memoryId: memoryId,
        relationType: 'reference',
      ),
    );

    if (!dialogContext.mounted) {
      return;
    }
    Navigator.of(dialogContext).pop();
    if (!mounted) {
      return;
    }
    setState(() {
      isCreatingMode = false;
      _sceneDataFuture = _loadSceneData();
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Hotspot criado com sucesso')));
  }

  Widget _buildHotspot(
    BuildContext context,
    Hotspot hotspot,
    BoxConstraints constraints,
  ) {
    return Positioned(
      left: hotspot.xCoord * constraints.maxWidth,
      top: hotspot.yCoord * constraints.maxHeight,
      child: GestureDetector(
        key: Key('hotspot_${hotspot.id}'),
        onTap: hotspot.id == null
            ? null
            : () => _openMemory(context, hotspot.id!),
        onLongPress: hotspot.id == null
            ? null
            : () => _confirmDeleteHotspot(hotspot.id!),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.amber.withValues(alpha: 0.5),
                border: Border.all(color: Colors.amber, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withValues(alpha: 0.6),
                    blurRadius: 12,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Container(
              constraints: const BoxConstraints(maxWidth: 140),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                hotspot.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteHotspot(int hotspotId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Excluir ponto'),
          content: const Text(
            'Deseja excluir este ponto e sua memória associada?',
          ),
          actions: [
            TextButton(
              key: const Key('cancel_delete_hotspot_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_hotspot_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }

    final memory = await DatabaseHelper.instance.getMemoryByHotspotId(
      hotspotId,
    );
    await DatabaseHelper.instance.deleteHotspot(hotspotId);
    final memoryId = memory?.id;
    if (memoryId != null) {
      await DatabaseHelper.instance.deleteMemory(memoryId);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _sceneDataFuture = _loadSceneData();
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Ponto excluído')));
  }

  Future<void> _openMemory(BuildContext context, int hotspotId) async {
    final memory = await DatabaseHelper.instance.getMemoryByHotspotId(
      hotspotId,
    );
    if (!context.mounted) {
      return;
    }
    if (memory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhuma memória associada')),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => MemoryViewerScreen(memory: memory),
      ),
    );
  }
}

class _SceneData {
  const _SceneData(this.scene, this.hotspots);

  final Scene scene;
  final List<Hotspot> hotspots;
}
