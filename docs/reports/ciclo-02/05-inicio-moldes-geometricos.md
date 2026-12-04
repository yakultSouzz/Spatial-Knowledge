# 05 — Início dos Moldes Geométricos de Perspectiva

- **Data/Hora (UTC):** 2026-12-04 22:19 UTC
- **Contexto:** Import concluído (CI verde em 98cc3c6). Início da segunda metade da Fase 2.
- **Escopo:** Overlay de guias de perspectiva (1, 2, 3 pontos de fuga) no Modo Construtor, com VPs arrastáveis.
- **Não escopo:** Warping (Fase 3), persistência dos VPs entre sessões (fica para Ciclo 03).

## Decisões

| # | Decisão | Racional |
|---|---|---|
| D6 | VPs em memória apenas (não persistem) | Overlay é auxílio visual, não dado do universo. Persistência = complexidade sem valor em Ciclo 02. |
| D7 | Sem bump de schema | Guias são UI pura. Zero impacto em banco. |
| D8 | Toggle 1 / 2 / 3 pontos via chips no Construtor | UX direta, sem menus. |
| D9 | VPs arrastáveis com `GestureDetector` sobre `CustomPainter` | Nativo Flutter. Sem dependência nova. |
| D10 | Default = Off. Usuário ativa quando precisa. | Guias poluem a cena. Só no Modo Construtor. |

## Design proposto (a validar com o dump)

- Widget `PerspectiveGuidesOverlay` (novo arquivo `lib/widgets/perspective_guides_overlay.dart`).
- `CustomPainter` desenha:
  - **1 ponto:** linhas radiais do VP central para as 4 bordas + linhas horizontais auxiliares.
  - **2 pontos:** horizonte + linhas radiais de cada VP para os cantos.
  - **3 pontos:** 2 VPs no horizonte + 1 VP vertical (acima ou abaixo).
- VPs desenhados como círculos semi-transparentes, arrastáveis.
- Estado (`List<Offset> vps`, `int mode`) mantido no `State` do Construtor — **não** em `SceneProvider` (não existe) nem em `DatabaseHelper`.
- Toggle renderizado como `SegmentedButton` ou `Row` de `ChoiceChip` (Off / 1 / 2 / 3) numa AppBar do Construtor.

## Integração a confirmar com o dump (Tarefa 3)

- Onde está o Modo Construtor hoje? (`scene_viewer.dart`?)
- Como o estado de "arrastar objeto" é gerenciado? (usar como referência para arrastar VPs)
- Existe AppBar/barra de ferramentas no Construtor? Onde encaixar o toggle?

## Plano de testes (a definir após dump)

- Widget test: overlay monta, toggle alterna modos, VP pode ser arrastado.
- Sem teste de pixel (não vale o custo).

## Fora de escopo

- Persistência de VPs (Ciclo 03)
- Snap de objetos aos VPs (Ciclo 03)
- Warping (Fase 3)
- Presets de ambiente (Fase 3)

## Anexo A — Dump do Construtor

### A.1 — lib/screens/scene_viewer.dart

```dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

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
          return LayoutBuilder(
            builder: (context, constraints) {
              return SizedBox(
                key: const Key('scene_interactive_viewer'),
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



  void _showEditSceneDialog() {
    final nameController = TextEditingController(text: _scene.name);
    final imagePathController = TextEditingController(text: _scene.imagePath);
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
                            label: Text(
                              selectedType == 'portal'
                                  ? 'Imagem do Caminho (opcional)'
                                  : 'Adicionar Imagem (PNG)',
                            ),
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



  Widget _buildHotspotIcon(Hotspot hotspot, {required bool isBuilder}) {
    final isPortal = hotspot.targetSceneId != null || hotspot.type == 'portal';
    if (hotspot.customIconPath != null) {
      final customIconPath = hotspot.customIconPath!;
      final iconKey = Key('hotspot_icon_${hotspot.id ?? hotspot.label.hashCode}');
      final fallback = _HotspotMarker(isPortal: isPortal, pulse: isBuilder);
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
    return _HotspotMarker(isPortal: isPortal, pulse: isBuilder);
  }

  Widget _buildHotspot(
    BuildContext context,
    Hotspot hotspot,
    BoxConstraints constraints,
  ) {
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
                  _buildHotspotIcon(hotspot, isBuilder: isBuilderMode),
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
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 500),
          reverseTransitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, _, _) => SceneViewer(scene: targetScene),
          transitionsBuilder: (_, animation, _, child) {
            return FadeTransition(opacity: animation, child: child);
          },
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

class _HotspotMarker extends StatelessWidget {
  const _HotspotMarker({required this.isPortal, required this.pulse});

  final bool isPortal;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final icon = Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.amber.withValues(alpha: pulse ? 0.45 : 0.30),
        border: Border.all(color: Colors.amber, width: 2),
        boxShadow: pulse
            ? [
                BoxShadow(
                  color: Colors.amber.withValues(alpha: 0.55),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: Icon(
        isPortal ? Icons.arrow_forward : Icons.menu_book,
        size: 16,
        color: Colors.black,
      ),
    );
    if (!pulse) return icon;
    return _Pulsing(child: icon);
  }
}

class _Pulsing extends StatefulWidget {
  const _Pulsing({required this.child});

  final Widget child;

  @override
  State<_Pulsing> createState() => _PulsingState();
}

class _PulsingState extends State<_Pulsing>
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
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

class _SceneData {
  const _SceneData(this.scene, this.hotspots);

  final Scene scene;
  final List<Hotspot> hotspots;
}

```

### A.2 — lib/screens/memory_viewer.dart

```dart
import 'dart:convert';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill_extensions/flutter_quill_extensions.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/services/file_service.dart';

class MemoryViewerScreen extends StatefulWidget {
  const MemoryViewerScreen({super.key, required this.memory});

  final Memory memory;

  @override
  State<MemoryViewerScreen> createState() => _MemoryViewerScreenState();
}

class _MemoryViewerScreenState extends State<MemoryViewerScreen> {
  late Memory _memory;
  late final QuillController _controller;
  late final TextEditingController _titleController;
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  bool isEditing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _memory = widget.memory;
    _titleController = TextEditingController(text: _memory.title);
    _controller = QuillController(
      document: _documentFromContent(_memory.contentMarkdown),
      selection: const TextSelection.collapsed(offset: 0),
      readOnly: true,
    );
  }

  Document _documentFromContent(String content) {
    try {
      final decoded = jsonDecode(content);
      if (decoded is List) {
        return Document.fromJson(decoded);
      }
    } catch (_) {}
    return Document.fromJson([
      {'insert': content},
      {'insert': '\n'},
    ]);
  }

  @override
  void dispose() {
    _controller.dispose();
    _titleController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('memory_viewer'),
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: isEditing
            ? TextField(
                key: const Key('memory_title_field'),
                controller: _titleController,
                style: const TextStyle(color: Colors.white, fontSize: 20),
                cursorColor: Colors.amber,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Título da memória',
                  hintStyle: TextStyle(color: Colors.white54),
                ),
              )
            : Text(_memory.title),
        leading: IconButton(
          key: const Key('memory_back_button'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            key: Key(isEditing ? 'memory_save_button' : 'memory_edit_button'),
            tooltip: isEditing ? 'Salvar' : 'Editar',
            icon: Icon(isEditing ? Icons.check : Icons.edit),
            onPressed: _toggleEditOrSave,
          ),
        ],
      ),
      body: Column(
        children: [
          if (isEditing)
            TooltipVisibility(
              visible: false,
              child: QuillSimpleToolbar(
                controller: _controller,
                config: QuillSimpleToolbarConfig(
                  embedButtons: FlutterQuillEmbeds.toolbarButtons(
                    imageButtonOptions: QuillToolbarImageButtonOptions(
                      imageButtonConfig: QuillToolbarImageConfig(
                        onRequestPickImage: (context) async {
                          final picked = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                          );
                          if (picked == null) {
                            return null;
                          }
                          return FileService().saveImagePermanently(picked.path);
                        },
                      ),
                    ),
                    videoButtonOptions: null,
                    cameraButtonOptions: null,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: QuillEditor.basic(
                key: const Key('memory_editor'),
                controller: _controller,
                focusNode: _focusNode,
                scrollController: _scrollController,
                config: QuillEditorConfig(
                  expands: true,
                  padding: const EdgeInsets.all(16),
                  embedBuilders: FlutterQuillEmbeds.defaultEditorBuilders(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleEditOrSave() async {
    if (!isEditing) {
      setState(() {
        isEditing = true;
        _controller.readOnly = false;
      });
      return;
    }
    if (_saving) {
      return;
    }
    setState(() {
      _saving = true;
    });

    final updatedMemory = Memory(
      id: _memory.id,
      title: _titleController.text.trim(),
      contentMarkdown: jsonEncode(_controller.document.toDelta().toJson()),
      createdAt: _memory.createdAt,
      updatedAt: DateTime.now(),
    );
    await DatabaseHelper.instance.updateMemory(updatedMemory);
    if (!mounted) {
      return;
    }

    setState(() {
      _memory = updatedMemory;
      _titleController.text = updatedMemory.title;
      isEditing = false;
      _saving = false;
      _controller.readOnly = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Memória salva com sucesso')),
    );
  }
}

```

### A.3 — Outros arquivos identificados no grep

O grep por `constructor|Constructor|construtor|Construtor|editMode|isEditing` em `lib/`
retornou somente os dois arquivos acima. Não há outros arquivos.

## Respostas P1–P5

**P1.** A lógica do Modo Construtor está em `lib/screens/scene_viewer.dart:26`, na
classe `_SceneViewerState`, com o estado `bool isBuilderMode` em
`lib/screens/scene_viewer.dart:30` e a alternância no método
`_toggleBuilderMode()` em `lib/screens/scene_viewer.dart:224`. O widget público
é `SceneViewer` em `lib/screens/scene_viewer.dart:17`.

**P2.** O arrastar de objetos/hotspots é implementado com `GestureDetector`
usando `onScaleStart`, `onScaleUpdate` e `onScaleEnd`
(`lib/screens/scene_viewer.dart:919`–`936`). Não usa `Draggable` nem
`onPanUpdate`. Com um dedo, `_onHotspotScaleUpdate` usa
`details.focalPointDelta` para atualizar `xCoord`/`yCoord` normalizados
(`lib/screens/scene_viewer.dart:314`–`342`); com dois dedos, usa
`details.scale` e `details.rotation` (`lib/screens/scene_viewer.dart:343`–`353`).
Ao final, `_onHotspotScaleEnd` persiste via `DatabaseHelper.updateHotspot`
(`lib/screens/scene_viewer.dart:356`–`366`).

**P3.** Sim. O `SceneViewer` tem uma `AppBar` no `Scaffold`
(`lib/screens/scene_viewer.dart:107`–`141`) com título da cena e três
`IconButton`s: `parallax_toggle_button`, `builder_mode_button` e
`edit_scene_button`. Também há um `FloatingActionButton`
`add_hotspot_button` (`lib/screens/scene_viewer.dart:142`–`149`). Não existe
barra de ferramentas específica do Construtor; o toggle do Construtor fica na
`AppBar`.

**P4.** Sim. O Construtor usa `Stack` + `Positioned`. O corpo monta:

```dart
SizedBox(
  key: const Key('scene_interactive_viewer'),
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
        (hotspot) => _buildHotspot(context, hotspot, constraints),
      ),
    ],
  ),
)
```

E cada hotspot retorna um `Positioned` com posição normalizada
(`lib/screens/scene_viewer.dart:910`–`918`):

```dart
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
```

**P5.** Não há overlay de guias já existente. O que existe é o `Stack` do corpo
do `SceneViewer`, com `Positioned.fill` para a imagem e `Positioned` para os
hotspots, além dos `Transform` usados para parallax/rotação/escala. Não há
`Overlay`, `CustomPaint` ou `CustomPainter` no Construtor. A estrutura de
`Stack`/`LayoutBuilder` pode ser reaproveitada como base para inserir o
`PerspectiveGuidesOverlay` acima da imagem e abaixo/abaixo dos hotspots,
conforme a ordem de camadas definida.
