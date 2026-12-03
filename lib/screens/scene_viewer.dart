import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:panorama_viewer/panorama_viewer.dart' hide Hotspot;
import 'package:sensors_plus/sensors_plus.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/services/file_service.dart';

class SceneViewer extends StatefulWidget {
  const SceneViewer({super.key, required this.scene});

  final Scene scene;

  @override
  State<SceneViewer> createState() => _SceneViewerState();
}

class _SceneViewerState extends State<SceneViewer> {
  late Future<_SceneData> _sceneDataFuture;
  late Scene _scene;
  bool isCreatingMode = false;
  bool isBuilderMode = false;
  bool _isParallaxEnabled = true;
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  List<Hotspot> _hotspots = <Hotspot>[];
  int? _activeHotspotId;
  double? _gestureStartScale;
  double? _gestureStartRotation;

  @override
  void initState() {
    super.initState();
    _scene = widget.scene;
    _sceneDataFuture = _loadSceneData();
    _startParallaxListener();
  }

  @override
  void dispose() {
    _stopParallaxListener();
    super.dispose();
  }

  Offset get _parallaxOffset {
    if (!_isParallaxEnabled || isBuilderMode) {
      return Offset.zero;
    }
    return Offset(_tiltX * 20, _tiltY * 20);
  }

  void _startParallaxListener() {
    _stopParallaxListener();
    if (!Platform.isAndroid && !Platform.isIOS) {
      return;
    }
    try {
      _accelerometerSubscription = accelerometerEventStream().listen((
        AccelerometerEvent event,
      ) {
        if (!mounted || !_isParallaxEnabled || isBuilderMode) {
          return;
        }
        setState(() {
          _tiltX = event.x.clamp(-0.1, 0.1).toDouble();
          _tiltY = event.y.clamp(-0.1, 0.1).toDouble();
        });
      }, onError: (Object _) {});
    } catch (_) {
      _accelerometerSubscription = null;
    }
  }

  void _stopParallaxListener() {
    _accelerometerSubscription?.cancel();
    _accelerometerSubscription = null;
  }

  void _toggleParallax() {
    setState(() {
      _isParallaxEnabled = !_isParallaxEnabled;
      if (!_isParallaxEnabled) {
        _tiltX = 0.0;
        _tiltY = 0.0;
      }
    });
    if (_isParallaxEnabled) {
      _startParallaxListener();
    } else {
      _stopParallaxListener();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(_scene.name),
        backgroundColor: Colors.black.withValues(alpha: 0.5),
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('parallax_toggle_button'),
            icon: Icon(
              Icons.threed_rotation,
              color: _isParallaxEnabled ? Colors.amber : null,
            ),
            tooltip: _isParallaxEnabled
                ? 'Desativar efeito 2.5D'
                : 'Ativar efeito 2.5D',
            onPressed: _toggleParallax,
          ),
          IconButton(
            key: const Key('builder_mode_button'),
            icon: Icon(
              Icons.dashboard_customize,
              color: isBuilderMode ? Colors.amber : null,
            ),
            tooltip: isBuilderMode
                ? 'Sair do Modo Construtor'
                : 'Modo Construtor',
            onPressed: _toggleBuilderMode,
          ),
          IconButton(
            key: const Key('edit_scene_button'),
            icon: const Icon(Icons.edit),
            tooltip: 'Editar cena',
            onPressed: _showEditSceneDialog,
          ),
        ],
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
          if (sceneData.scene.is360) {
            return Stack(
              children: [
                Positioned.fill(
                  child: PanoramaViewer(
                    key: const Key('scene_panorama'),
                    child: _buildPanoramaImageWidget(sceneData.scene.imagePath),
                  ),
                ),
                if (sceneData.hotspots.isNotEmpty)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 16,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: sceneData.hotspots
                            .map(
                              (hotspot) =>
                                  _build360HotspotChip(context, hotspot),
                            )
                            .toList(),
                      ),
                    ),
                  ),
              ],
            );
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              return InteractiveViewer(
                key: const Key('scene_interactive_viewer'),
                minScale: 1.0,
                maxScale: 5.0,
                panEnabled: !isCreatingMode && !isBuilderMode,
                scaleEnabled: !isCreatingMode && !isBuilderMode,
                child: SizedBox(
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  child: Stack(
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
                          child: Transform.translate(
                            offset: _parallaxOffset,
                            child: _buildSceneImage(sceneData.scene.imagePath),
                          ),
                        ),
                      ),
                      ...sceneData.hotspots.map(
                        (hotspot) =>
                            _buildHotspot(context, hotspot, constraints),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<_SceneData> _loadSceneData() async {
    final helper = DatabaseHelper.instance;
    final sceneId = _scene.id;
    if (sceneId == null) {
      throw StateError('A cena selecionada não possui um ID válido.');
    }
    final hotspots = await helper.getHotspotsForScene(sceneId);
    hotspots.sort((a, b) {
      final byLayer = a.zIndex.compareTo(b.zIndex);
      if (byLayer != 0) {
        return byLayer;
      }
      return (a.id ?? 0).compareTo(b.id ?? 0);
    });
    _hotspots = hotspots;
    final currentScene = await helper.getSceneById(sceneId) ?? _scene;
    return _SceneData(currentScene, hotspots);
  }

  void _toggleBuilderMode() {
    setState(() {
      isBuilderMode = !isBuilderMode;
      if (isBuilderMode) {
        isCreatingMode = false;
        _tiltX = 0.0;
        _tiltY = 0.0;
      }
    });
    if (_isParallaxEnabled) {
      if (isBuilderMode) {
        _stopParallaxListener();
      } else {
        _startParallaxListener();
      }
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isBuilderMode
              ? 'Modo Construtor: Arraste e pinça os objetos. O zoom da imagem está desativado'
              : 'Modo Construtor desativado',
        ),
      ),
    );
  }

  Hotspot? _hotspotById(int? hotspotId) {
    if (hotspotId == null) {
      return null;
    }
    for (final hotspot in _hotspots) {
      if (hotspot.id == hotspotId) {
        return hotspot;
      }
    }
    return null;
  }

  Hotspot _withSpatial(
    Hotspot hotspot, {
    double? xCoord,
    double? yCoord,
    double? scale,
    double? rotation,
  }) {
    return Hotspot(
      id: hotspot.id,
      sceneId: hotspot.sceneId,
      xCoord: xCoord ?? hotspot.xCoord,
      yCoord: yCoord ?? hotspot.yCoord,
      type: hotspot.type,
      label: hotspot.label,
      targetSceneId: hotspot.targetSceneId,
      customIconPath: hotspot.customIconPath,
      scale: scale ?? hotspot.scale,
      rotation: rotation ?? hotspot.rotation,
      zIndex: hotspot.zIndex,
    );
  }

  void _updateHotspotLocally(Hotspot updated) {
    final index = _hotspots.indexWhere((hotspot) => hotspot.id == updated.id);
    if (index == -1) {
      return;
    }
    setState(() {
      _hotspots[index] = updated;
      _hotspots.sort((a, b) {
        final byLayer = a.zIndex.compareTo(b.zIndex);
        if (byLayer != 0) {
          return byLayer;
        }
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });
    });
  }

  void _onHotspotScaleStart(Hotspot hotspot) {
    final current = _hotspotById(hotspot.id) ?? hotspot;
    if (current.id == null) {
      return;
    }
    _activeHotspotId = current.id;
    _gestureStartScale = current.scale;
    _gestureStartRotation = current.rotation;
  }

  void _onHotspotScaleUpdate(
    ScaleUpdateDetails details,
    Hotspot hotspot,
    BoxConstraints constraints,
  ) {
    if (!isBuilderMode) {
      return;
    }
    final current = _hotspotById(hotspot.id);
    if (current == null) {
      return;
    }
    if (details.pointerCount == 1) {
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      if (width <= 0 || height <= 0) {
        return;
      }
      final nextX = (current.xCoord + details.focalPointDelta.dx / width)
          .clamp(0.0, 1.0)
          .toDouble();
      final nextY = (current.yCoord + details.focalPointDelta.dy / height)
          .clamp(0.0, 1.0)
          .toDouble();
      _updateHotspotLocally(
        _withSpatial(current, xCoord: nextX, yCoord: nextY),
      );
      return;
    }
    if (details.pointerCount == 2) {
      final baseScale = _gestureStartScale ?? current.scale;
      final baseRotation = _gestureStartRotation ?? current.rotation;
      _updateHotspotLocally(
        _withSpatial(
          current,
          scale: (baseScale * details.scale).clamp(0.1, 10.0).toDouble(),
          rotation: baseRotation + details.rotation,
        ),
      );
    }
  }

  Future<void> _onHotspotScaleEnd() async {
    final hotspotId = _activeHotspotId;
    _activeHotspotId = null;
    _gestureStartScale = null;
    _gestureStartRotation = null;
    final hotspot = _hotspotById(hotspotId);
    if (hotspot == null || hotspot.id == null) {
      return;
    }
    await DatabaseHelper.instance.updateHotspot(hotspot);
  }

  Widget _buildSceneImage(String imagePath) {
    if (imagePath.startsWith('http')) {
      return Image.network(
        imagePath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const Center(
          child: Text(
            'Imagem não encontrada',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    if (imagePath.startsWith('/')) {
      return Image.file(
        File(imagePath),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const Center(
          child: Text(
            'Imagem não encontrada',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    return Image.asset(
      imagePath,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => const Center(
        child: Text(
          'Imagem não encontrada',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  Image _buildPanoramaImageWidget(String imagePath) {
    if (imagePath.startsWith('http')) {
      return Image.network(
        imagePath,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    if (imagePath.startsWith('/')) {
      return Image.file(
        File(imagePath),
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    return Image.asset(
      imagePath,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }

  void _showEditSceneDialog() {
    final nameController = TextEditingController(text: _scene.name);
    final imagePathController = TextEditingController(text: _scene.imagePath);
    var is360 = _scene.is360;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E1E),
              title: const Text('Editar Cena'),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      key: const Key('edit_scene_name_field'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome da Cena',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('edit_scene_image_field'),
                      controller: imagePathController,
                      decoration: InputDecoration(
                        labelText: 'Caminho da Imagem',
                        suffixIcon: IconButton(
                          key: const Key('pick_scene_image_button'),
                          icon: const Icon(Icons.photo_library),
                          tooltip: 'Escolher da Galeria',
                          onPressed: () async {
                            final picker = ImagePicker();
                            final picked = await picker.pickImage(
                              source: ImageSource.gallery,
                            );
                            if (picked == null) {
                              return;
                            }
                            final savedPath = await FileService()
                                .saveImagePermanently(picked.path);
                            imagePathController.text = savedPath;
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      key: const Key('edit_scene_is360_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Modo 360° (Panorama)'),
                      value: is360,
                      onChanged: (value) => setDialogState(() => is360 = value),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_scene_edit_button'),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final imagePath = imagePathController.text.trim();
                    if (name.isEmpty || imagePath.isEmpty) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(content: Text('Preencha nome e imagem')),
                      );
                      return;
                    }
                    final updatedScene = Scene(
                      id: _scene.id,
                      name: name,
                      imagePath: imagePath,
                      createdAt: _scene.createdAt,
                      is360: is360,
                    );
                    await DatabaseHelper.instance.updateScene(updatedScene);
                    if (!dialogContext.mounted) {
                      return;
                    }
                    Navigator.of(dialogContext).pop();
                    if (!mounted) {
                      return;
                    }
                    setState(() {
                      _scene = updatedScene;
                      _sceneDataFuture = _loadSceneData();
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Cena atualizada com sucesso'),
                      ),
                    );
                  },
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      imagePathController.dispose();
    });
  }

  void _enableCreatingMode() {
    setState(() {
      isCreatingMode = true;
      isBuilderMode = false;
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
    var selectedType = 'memory';
    int? selectedTargetSceneId;
    String? selectedCustomIconPath;
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return FutureBuilder<List<Scene>>(
              future: DatabaseHelper.instance.getAllScenes(),
              builder: (context, snapshot) {
                final allScenes = snapshot.data ?? const <Scene>[];
                final availableScenes = allScenes
                    .where((scene) => scene.id != sceneId)
                    .toList();
                if (selectedType == 'portal' &&
                    selectedTargetSceneId != null &&
                    !availableScenes.any(
                      (s) => s.id == selectedTargetSceneId,
                    )) {
                  selectedTargetSceneId = null;
                }
                return AlertDialog(
                  backgroundColor: const Color(0xFF1E1E1E),
                  title: const Text('Novo hotspot'),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            key: const Key('new_memory_title_field'),
                            controller: titleController,
                            decoration: const InputDecoration(
                              labelText: 'Título',
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: const Key('new_hotspot_type_dropdown'),
                            initialValue: selectedType,
                            decoration: const InputDecoration(
                              labelText: 'Tipo',
                            ),
                            items: const [
                              DropdownMenuItem(
                                key: Key('memory_type_option'),
                                value: 'memory',
                                child: Text('Memória'),
                              ),
                              DropdownMenuItem(
                                key: Key('portal_type_option'),
                                value: 'portal',
                                child: Text('Portal'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              setDialogState(() => selectedType = value);
                            },
                          ),
                          if (selectedType == 'memory') ...[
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
                          if (selectedType == 'portal') ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              key: const Key(
                                'new_hotspot_target_scene_dropdown',
                              ),
                              initialValue: selectedTargetSceneId,
                              decoration: const InputDecoration(
                                labelText: 'Cena de Destino',
                              ),
                              items: availableScenes
                                  .where((s) => s.id != null)
                                  .map(
                                    (s) => DropdownMenuItem<int>(
                                      value: s.id,
                                      child: Text(s.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                setDialogState(
                                  () => selectedTargetSceneId = value,
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            key: const Key('add_hotspot_icon_button'),
                            icon: const Icon(Icons.image),
                            label: const Text('Adicionar Imagem (PNG)'),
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
                              setDialogState(
                                () => selectedCustomIconPath = savedPath,
                              );
                            },
                          ),
                          if (selectedCustomIconPath != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              selectedCustomIconPath!,
                              key: const Key('selected_hotspot_icon_path'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ],
                      ),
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
                      onPressed: () {
                        if (selectedType == 'portal') {
                          if (selectedTargetSceneId == null) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text('Selecione a cena de destino'),
                              ),
                            );
                            return;
                          }
                          _createPortalHotspot(
                            dialogContext,
                            sceneId,
                            x,
                            y,
                            titleController.text.trim(),
                            selectedTargetSceneId!,
                            selectedCustomIconPath,
                          );
                          return;
                        }
                        _createHotspotAndMemory(
                          dialogContext,
                          sceneId,
                          x,
                          y,
                          titleController.text.trim(),
                          contentController.text.trim(),
                          selectedCustomIconPath,
                        );
                      },
                      child: const Text('Salvar'),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    ).whenComplete(() {
      titleController.dispose();
      contentController.dispose();
    });
  }

  Future<void> _createPortalHotspot(
    BuildContext dialogContext,
    int sceneId,
    double x,
    double y,
    String title,
    int targetSceneId,
    String? customIconPath,
  ) async {
    if (title.isEmpty) {
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        const SnackBar(content: Text('Informe o título do portal')),
      );
      return;
    }
    final targetScene = await DatabaseHelper.instance.getSceneById(
      targetSceneId,
    );
    if (targetScene == null) {
      if (!dialogContext.mounted) {
        return;
      }
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        const SnackBar(content: Text('Cena de destino não encontrada')),
      );
      return;
    }
    await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: x,
        yCoord: y,
        type: 'portal',
        label: title,
        targetSceneId: targetSceneId,
        customIconPath: customIconPath,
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
    ).showSnackBar(const SnackBar(content: Text('Portal criado com sucesso')));
  }

  Future<void> _createHotspotAndMemory(
    BuildContext dialogContext,
    int sceneId,
    double x,
    double y,
    String title,
    String content,
    String? customIconPath,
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
        customIconPath: customIconPath,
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

  Widget _build360HotspotChip(BuildContext context, Hotspot hotspot) {
    final chipKey = Key('hotspot_chip_${hotspot.id ?? hotspot.label.hashCode}');
    final onPressed = hotspot.id == null && hotspot.targetSceneId == null
        ? null
        : () => _handleHotspotTap(context, hotspot);
    if (hotspot.customIconPath == null) {
      return ActionChip(
        key: chipKey,
        avatar: Icon(
          hotspot.targetSceneId != null || hotspot.type == 'portal'
              ? Icons.door_front_door
              : Icons.menu_book,
          size: 16,
          color: Colors.black,
        ),
        backgroundColor: Colors.amber,
        label: Text(hotspot.label, style: const TextStyle(color: Colors.black)),
        onPressed: onPressed,
      );
    }
    return InkWell(
      key: chipKey,
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCustomHotspotIcon(hotspot),
            const SizedBox(height: 4),
            Text(
              hotspot.label,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomHotspotIcon(Hotspot hotspot) {
    final customIconPath = hotspot.customIconPath!;
    final iconKey = Key('hotspot_icon_${hotspot.id ?? hotspot.label.hashCode}');
    final fallback = _PulsingHotspotIcon(
      isPortal: hotspot.targetSceneId != null || hotspot.type == 'portal',
    );
    if (customIconPath.startsWith('http')) {
      return Image.network(
        customIconPath,
        key: iconKey,
        width: 50,
        height: 50,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    if (customIconPath.startsWith('/')) {
      return Image.file(
        File(customIconPath),
        key: iconKey,
        width: 50,
        height: 50,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return Image.asset(
      customIconPath,
      key: iconKey,
      width: 50,
      height: 50,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _buildHotspot(
    BuildContext context,
    Hotspot hotspot,
    BoxConstraints constraints,
  ) {
    final isPortal = hotspot.targetSceneId != null || hotspot.type == 'portal';
    return Positioned(
      left: hotspot.xCoord * constraints.maxWidth,
      top: hotspot.yCoord * constraints.maxHeight,
      child: Transform.translate(
        offset: _parallaxOffset,
        child: Transform.rotate(
          angle: hotspot.rotation,
          child: Transform.scale(
            scale: hotspot.scale,
            child: GestureDetector(
              key: Key('hotspot_${hotspot.id}'),
              onTap: isBuilderMode
                  ? null
                  : hotspot.id == null && hotspot.targetSceneId == null
                  ? null
                  : () => _handleHotspotTap(context, hotspot),
              onLongPress: isBuilderMode || hotspot.id == null
                  ? null
                  : () => _confirmDeleteHotspot(hotspot.id!),
              onScaleStart: isBuilderMode
                  ? (_) => _onHotspotScaleStart(hotspot)
                  : null,
              onScaleUpdate: isBuilderMode
                  ? (details) =>
                        _onHotspotScaleUpdate(details, hotspot, constraints)
                  : null,
              onScaleEnd: isBuilderMode ? (_) => _onHotspotScaleEnd() : null,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (hotspot.customIconPath != null)
                    _buildCustomHotspotIcon(hotspot)
                  else
                    _PulsingHotspotIcon(isPortal: isPortal),
                  const SizedBox(height: 4),
                  Container(
                    constraints: const BoxConstraints(maxWidth: 140),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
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
          ),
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

  Future<void> _handleHotspotTap(BuildContext context, Hotspot hotspot) async {
    final targetSceneId = hotspot.targetSceneId;
    if (targetSceneId != null) {
      final targetScene = await DatabaseHelper.instance.getSceneById(
        targetSceneId,
      );
      if (!context.mounted) {
        return;
      }
      if (targetScene == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cena de destino não encontrada')),
        );
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SceneViewer(scene: targetScene),
        ),
      );
      return;
    }

    final hotspotId = hotspot.id;
    if (hotspotId == null) {
      return;
    }
    await _openMemory(context, hotspotId);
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

class _PulsingHotspotIcon extends StatefulWidget {
  const _PulsingHotspotIcon({required this.isPortal});

  final bool isPortal;

  @override
  State<_PulsingHotspotIcon> createState() => _PulsingHotspotIconState();
}

class _PulsingHotspotIconState extends State<_PulsingHotspotIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: 0.95,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.amber.withValues(alpha: 0.45),
          border: Border.all(color: Colors.amber, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.amber.withValues(alpha: 0.55),
              blurRadius: 10,
            ),
          ],
        ),
        child: Icon(
          widget.isPortal ? Icons.door_front_door : Icons.menu_book,
          size: 16,
          color: Colors.black,
        ),
      ),
    );
  }
}

class _SceneData {
  const _SceneData(this.scene, this.hotspots);

  final Scene scene;
  final List<Hotspot> hotspots;
}
