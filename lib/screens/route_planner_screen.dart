import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/route_plan.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/world.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/theme/isekai_theme.dart';

class RoutePlannerScreen extends StatefulWidget {
  const RoutePlannerScreen({super.key, this.initialWorldId});

  final int? initialWorldId;

  @override
  State<RoutePlannerScreen> createState() => _RoutePlannerScreenState();
}

class _RoutePlannerScreenState extends State<RoutePlannerScreen> {
  List<World> _worlds = const [];
  List<RoutePlan> _routes = const [];
  int? _selectedWorldId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedWorldId = widget.initialWorldId;
    _load();
  }

  Future<void> _load() async {
    try {
      _selectedWorldId ??= await DatabaseHelper.instance
          .getOrCreateDefaultWorld();
      final results = await Future.wait<Object>([
        DatabaseHelper.instance.getAllWorlds(),
        DatabaseHelper.instance.getRoutesForWorld(_selectedWorldId!),
      ]);
      if (!mounted) return;
      final worlds = results[0] as List<World>;
      final routes = results[1] as List<RoutePlan>;
      final worldIds = worlds.map((world) => world.id).toSet();
      var worldId = _selectedWorldId;
      if (worldId == null || !worldIds.contains(worldId)) {
        worldId = worlds.isEmpty ? null : worlds.first.id;
        if (worldId != null) {
          final loaded = await DatabaseHelper.instance.getRoutesForWorld(
            worldId,
          );
          if (!mounted) return;
          setState(() {
            _worlds = worlds;
            _selectedWorldId = worldId;
            _routes = loaded;
            _loading = false;
            _error = null;
          });
          return;
        }
      }
      setState(() {
        _worlds = worlds;
        _routes = routes;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _createRoute() async {
    final worldId = _selectedWorldId;
    if (worldId == null) return;
    final nameController = TextEditingController();
    String? nameError;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              key: const Key('create_route_dialog'),
              title: const Text('Novo percurso'),
              content: TextField(
                key: const Key('new_route_name_field'),
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Nome do percurso',
                  errorText: nameError,
                ),
                onChanged: (_) {
                  if (nameError != null) {
                    setDialogState(() => nameError = null);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_route_button'),
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      setDialogState(
                        () => nameError = 'Informe um nome para o percurso.',
                      );
                      return;
                    }
                    Navigator.of(dialogContext).pop(name);
                  },
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
    nameController.dispose();
    if (result == null || !mounted) return;
    final now = DateTime.now();
    await DatabaseHelper.instance.insertRoute(
      RoutePlan(worldId: worldId, name: result, createdAt: now, updatedAt: now),
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _openRoute(RoutePlan route) async {
    final id = route.id;
    if (id == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => RouteDetailScreen(routeId: id)),
    );
    if (!mounted) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('route_planner_screen'),
      appBar: AppBar(title: const Text('Percursos')),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_route_button'),
        tooltip: 'Novo percurso',
        onPressed: _loading ? null : _createRoute,
        child: const Icon(Icons.route),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Erro ao carregar percursos: $_error'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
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
                        key: const Key('route_world_selector'),
                        value:
                            _worlds.any((world) => world.id == _selectedWorldId)
                            ? _selectedWorldId
                            : null,
                        isExpanded: true,
                        isDense: true,
                        dropdownColor: IsekaiColors.surfaceHigh,
                        items: [
                          for (final world in _worlds)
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
                        onChanged: (value) async {
                          if (value == null) return;
                          setState(() {
                            _selectedWorldId = value;
                            _loading = true;
                          });
                          await _load();
                        },
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _routes.isEmpty
                      ? const Center(
                          key: Key('routes_empty_state'),
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Nenhum percurso neste mundo ainda.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: IsekaiColors.textMuted),
                            ),
                          ),
                        )
                      : ListView.separated(
                          key: const Key('routes_list'),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                          itemCount: _routes.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final route = _routes[index];
                            return IsekaiPlaceCard(
                              key: Key('route_tile_${route.id}'),
                              icon: Icons.route,
                              title: route.name,
                              detail: 'Percurso numerado',
                              onTap: () => _openRoute(route),
                              onLongPress: () => _openRoute(route),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _RouteDetailData {
  const _RouteDetailData({
    required this.route,
    required this.stops,
    required this.scenes,
    required this.structures,
    required this.objectMemories,
    required this.roomObjects,
  });

  final RoutePlan? route;
  final List<RouteStop> stops;
  final Map<int, Scene> scenes;
  final Map<int, Structure> structures;
  final Map<int, ObjectMemory> objectMemories;
  final Map<int, RoomObject> roomObjects;
}

class RouteDetailScreen extends StatefulWidget {
  const RouteDetailScreen({super.key, required this.routeId});

  final int routeId;

  @override
  State<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  late Future<_RouteDetailData> _future;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RouteDetailData> _load() async {
    final helper = DatabaseHelper.instance;
    final results = await Future.wait<Object?>([
      helper.getRouteById(widget.routeId),
      helper.getRouteStops(widget.routeId),
      helper.getAllScenes(),
      helper.getAllStructures(),
      helper.getAllObjectMemories(),
      helper.getAllRoomObjects(),
    ]);
    final route = results[0] as RoutePlan?;
    final stops = results[1] as List<RouteStop>;
    final scenes = results[2] as List<Scene>;
    final structures = results[3] as List<Structure>;
    final objectMemories = results[4] as List<ObjectMemory>;
    final roomObjects = results[5] as List<RoomObject>;
    return _RouteDetailData(
      route: route,
      stops: stops,
      scenes: {
        for (final scene in scenes)
          if (scene.id != null) scene.id!: scene,
      },
      structures: {
        for (final structure in structures)
          if (structure.id != null) structure.id!: structure,
      },
      objectMemories: {
        for (final memory in objectMemories)
          if (memory.id != null) memory.id!: memory,
      },
      roomObjects: {
        for (final object in roomObjects)
          if (object.id != null) object.id!: object,
      },
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  String _stopLabel(RouteStop stop, _RouteDetailData data) {
    if (stop.targetType == RouteStop.typeScene) {
      return data.scenes[stop.targetId]?.name ?? stop.label ?? 'Parada órfã';
    }
    if (stop.targetType == RouteStop.typeStructure) {
      return data.structures[stop.targetId]?.name ??
          stop.label ??
          'Parada órfã';
    }
    if (stop.targetType == RouteStop.typeObjectMemory) {
      return data.objectMemories[stop.targetId]?.title ??
          stop.label ??
          'Parada órfã';
    }
    return stop.label ?? 'Parada órfã';
  }

  String _stopKind(RouteStop stop) {
    if (stop.targetType == RouteStop.typeScene) return 'Lugar';
    if (stop.targetType == RouteStop.typeStructure) return 'Estrutura';
    if (stop.targetType == RouteStop.typeObjectMemory) return 'Objeto';
    return 'Parada';
  }

  IconData _stopIcon(RouteStop stop) {
    if (stop.targetType == RouteStop.typeScene) return Icons.place_outlined;
    if (stop.targetType == RouteStop.typeStructure) return Icons.domain;
    if (stop.targetType == RouteStop.typeObjectMemory) {
      return Icons.push_pin_outlined;
    }
    return Icons.location_off_outlined;
  }

  Future<void> _openStop(RouteStop stop, _RouteDetailData data) async {
    if (stop.targetType == RouteStop.typeScene) {
      final scene = data.scenes[stop.targetId];
      if (scene == null) {
        showIsekaiMessage(context, 'Destino da parada não encontrado');
        return;
      }
      if (scene.type == 'environment') {
        await DatabaseHelper.instance.markSceneOpened(scene.id!);
        if (!mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => RoomScreen(sceneId: scene.id),
          ),
        );
      } else {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => SceneViewer(scene: scene)),
        );
      }
    } else if (stop.targetType == RouteStop.typeStructure) {
      final structure = data.structures[stop.targetId];
      if (structure == null) {
        showIsekaiMessage(context, 'Destino da parada não encontrado');
        return;
      }
      await DatabaseHelper.instance.markStructureOpened(structure.id!);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StructureScreen(structureId: structure.id!),
        ),
      );
    } else if (stop.targetType == RouteStop.typeObjectMemory) {
      final memory = data.objectMemories[stop.targetId];
      final object = memory == null
          ? null
          : data.roomObjects[memory.roomObjectId];
      if (memory == null || object == null) {
        showIsekaiMessage(context, 'Destino da parada não encontrado');
        return;
      }
      await DatabaseHelper.instance.markSceneOpened(object.environmentId);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RoomScreen(sceneId: object.environmentId),
        ),
      );
    } else {
      showIsekaiMessage(context, 'Destino da parada não encontrado');
    }
    if (mounted) _reload();
  }

  Future<void> _renameRoute(RoutePlan route) async {
    final nameController = TextEditingController(text: route.name);
    String? nameError;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              key: const Key('rename_route_dialog'),
              title: const Text('Renomear percurso'),
              content: TextField(
                key: const Key('rename_route_name_field'),
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Nome do percurso',
                  errorText: nameError,
                ),
                onChanged: (_) {
                  if (nameError != null) {
                    setDialogState(() => nameError = null);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_rename_route_button'),
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      setDialogState(
                        () => nameError = 'Informe um nome para o percurso.',
                      );
                      return;
                    }
                    Navigator.of(dialogContext).pop(name);
                  },
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
    nameController.dispose();
    if (result == null || !mounted) return;
    await DatabaseHelper.instance.updateRoute(
      route.copyWith(name: result, updatedAt: DateTime.now()),
    );
    if (!mounted) return;
    _reload();
    showIsekaiMessage(context, 'Percurso renomeado');
  }

  Future<void> _deleteRoute() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('confirm_delete_route_dialog'),
          title: const Text('Excluir percurso'),
          content: const Text(
            'Deseja excluir este percurso e todas as suas paradas?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_route_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await DatabaseHelper.instance.deleteRoute(widget.routeId);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _moveStop(_RouteDetailData data, int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= data.stops.length) return;
    final ids = data.stops.map((stop) => stop.id!).toList();
    final moved = ids.removeAt(index);
    ids.insert(target, moved);
    await DatabaseHelper.instance.reorderRouteStops(widget.routeId, ids);
    if (!mounted) return;
    setState(() => _currentIndex = target);
    _reload();
  }

  Future<void> _removeStop(RouteStop stop) async {
    await DatabaseHelper.instance.deleteRouteStop(stop.id!);
    if (!mounted) return;
    _reload();
  }

  Future<void> _showAddStop() async {
    final data = await _load();
    if (!mounted) return;
    if (data.route == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final sceneRows = data.scenes.values.toList()
          ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
        final structureRows = data.structures.values.toList()
          ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
        final memoryRows = data.objectMemories.values.toList()
          ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
        return Container(
          key: const Key('route_add_stop_sheet'),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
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
                const Text(
                  'Adicionar parada',
                  style: TextStyle(
                    fontFamily: isekaiSerif,
                    fontSize: 20,
                    color: IsekaiColors.goldSoft,
                  ),
                ),
                const SizedBox(height: 8),
                if (sceneRows.isEmpty &&
                    structureRows.isEmpty &&
                    memoryRows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Nenhum destino disponível.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: IsekaiColors.textMuted),
                    ),
                  )
                else
                  Flexible(
                    child: Material(
                      color: Colors.transparent,
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final scene in sceneRows)
                            ListTile(
                              key: Key('route_add_scene_${scene.id}'),
                              leading: const Icon(
                                Icons.place_outlined,
                                color: IsekaiColors.gold,
                              ),
                              title: Text(scene.name),
                              subtitle: Text(
                                scene.type == 'environment'
                                    ? 'Ambiente'
                                    : 'Lugar',
                              ),
                              onTap: () async {
                                Navigator.of(sheetContext).pop();
                                await DatabaseHelper.instance.addRouteStop(
                                  routeId: widget.routeId,
                                  targetType: RouteStop.typeScene,
                                  targetId: scene.id!,
                                );
                                if (!mounted) return;
                                _reload();
                              },
                            ),
                          for (final structure in structureRows)
                            ListTile(
                              key: Key('route_add_structure_${structure.id}'),
                              leading: const Icon(
                                Icons.domain,
                                color: IsekaiColors.cyan,
                              ),
                              title: Text(structure.name),
                              subtitle: const Text('Estrutura'),
                              onTap: () async {
                                Navigator.of(sheetContext).pop();
                                await DatabaseHelper.instance.addRouteStop(
                                  routeId: widget.routeId,
                                  targetType: RouteStop.typeStructure,
                                  targetId: structure.id!,
                                );
                                if (!mounted) return;
                                _reload();
                              },
                            ),
                          for (final memory in memoryRows)
                            ListTile(
                              key: Key('route_add_object_memory_${memory.id}'),
                              leading: const Icon(
                                Icons.push_pin_outlined,
                                color: IsekaiColors.goldSoft,
                              ),
                              title: Text(memory.title),
                              subtitle: Text(
                                'Objeto${memory.body.trim().isEmpty ? '' : ' • ${memory.body.trim()}'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () async {
                                Navigator.of(sheetContext).pop();
                                await DatabaseHelper.instance.addRouteStop(
                                  routeId: widget.routeId,
                                  targetType: RouteStop.typeObjectMemory,
                                  targetId: memory.id!,
                                );
                                if (!mounted) return;
                                _reload();
                              },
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

  Widget _progressPanel(_RouteDetailData data, int currentIndex) {
    final currentStop = data.stops[currentIndex];
    return Container(
      key: const Key('route_progress_panel'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: IsekaiColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: IsekaiColors.gold.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Parada ${currentIndex + 1} de ${data.stops.length}',
            key: const Key('route_progress_label'),
            style: const TextStyle(
              color: IsekaiColors.cyan,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _stopLabel(currentStop, data),
            key: const Key('route_current_stop_label'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: isekaiSerif,
              fontSize: 16,
              color: IsekaiColors.text,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                key: const Key('route_prev_button'),
                onPressed: currentIndex > 0
                    ? () => setState(() => _currentIndex = currentIndex - 1)
                    : null,
                child: const Text('Anterior'),
              ),
              OutlinedButton(
                key: const Key('route_next_button'),
                onPressed: currentIndex < data.stops.length - 1
                    ? () => setState(() => _currentIndex = currentIndex + 1)
                    : null,
                child: const Text('Próximo'),
              ),
              ElevatedButton(
                key: const Key('route_open_current_button'),
                onPressed: () => _openStop(currentStop, data),
                child: const Text('Abrir parada'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_RouteDetailData>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final route = data?.route;
        return Scaffold(
          key: const Key('route_detail_screen'),
          appBar: AppBar(
            title: Text(route?.name ?? 'Percurso'),
            actions: [
              if (route != null)
                IconButton(
                  key: const Key('route_rename_button'),
                  tooltip: 'Renomear percurso',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _renameRoute(route),
                ),
              if (route != null)
                IconButton(
                  key: const Key('route_delete_button'),
                  tooltip: 'Excluir percurso',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _deleteRoute,
                ),
            ],
          ),
          floatingActionButton: route == null
              ? null
              : FloatingActionButton(
                  key: const Key('route_add_stop_button'),
                  tooltip: 'Adicionar parada',
                  onPressed: _showAddStop,
                  child: const Icon(Icons.add_location_alt_outlined),
                ),
          body: snapshot.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : snapshot.hasError
              ? Center(
                  child: Text('Erro ao carregar percurso: ${snapshot.error}'),
                )
              : data == null || data.route == null
              ? const Center(child: Text('Percurso não encontrado.'))
              : data.stops.isEmpty
              ? const Center(
                  key: Key('route_empty_state'),
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Nenhuma parada neste percurso ainda.\n'
                      'Toque em + para adicionar lugares ou objetos.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: IsekaiColors.textMuted),
                    ),
                  ),
                )
              : Builder(
                  builder: (context) {
                    var currentIndex = _currentIndex.clamp(
                      0,
                      data.stops.length - 1,
                    );
                    return ListView(
                      key: const Key('route_stops_list'),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                      children: [
                        _progressPanel(data, currentIndex),
                        const SizedBox(height: 12),
                        for (var i = 0; i < data.stops.length; i++) ...[
                          _buildStopTile(data, i, currentIndex),
                          const SizedBox(height: 8),
                        ],
                      ],
                    );
                  },
                ),
        );
      },
    );
  }

  Widget _buildStopTile(_RouteDetailData data, int index, int currentIndex) {
    final stop = data.stops[index];
    final isCurrent = index == currentIndex;
    return Material(
      key: Key('route_stop_${stop.id}'),
      color: isCurrent ? IsekaiColors.surfaceHigh : IsekaiColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openStop(stop, data),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isCurrent
                  ? IsekaiColors.gold.withValues(alpha: 0.7)
                  : IsekaiColors.gold.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: IsekaiColors.gold.withValues(alpha: 0.2),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: IsekaiColors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _stopLabel(stop, data),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: isekaiSerif,
                        fontSize: 15,
                        color: IsekaiColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          _stopIcon(stop),
                          size: 13,
                          color: IsekaiColors.cyan,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _stopKind(stop),
                          style: const TextStyle(
                            fontSize: 12,
                            color: IsekaiColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('route_stop_up_${stop.id}'),
                tooltip: 'Mover para cima',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.arrow_upward,
                  size: 18,
                  color: index > 0
                      ? IsekaiColors.goldSoft
                      : IsekaiColors.textMuted.withValues(alpha: 0.35),
                ),
                onPressed: index > 0 ? () => _moveStop(data, index, -1) : null,
              ),
              IconButton(
                key: Key('route_stop_down_${stop.id}'),
                tooltip: 'Mover para baixo',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.arrow_downward,
                  size: 18,
                  color: index < data.stops.length - 1
                      ? IsekaiColors.goldSoft
                      : IsekaiColors.textMuted.withValues(alpha: 0.35),
                ),
                onPressed: index < data.stops.length - 1
                    ? () => _moveStop(data, index, 1)
                    : null,
              ),
              IconButton(
                key: Key('route_stop_remove_${stop.id}'),
                tooltip: 'Remover parada',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: IsekaiColors.danger,
                ),
                onPressed: () => _removeStop(stop),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
