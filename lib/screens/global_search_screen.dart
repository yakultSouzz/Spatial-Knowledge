import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/note_editor_screen.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/theme/isekai_theme.dart';

enum _SearchFilter { all, notes, places, structures, objects, memories }

String _foldSearchText(String value) {
  const accents = <String, String>{
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'ñ': 'n',
  };
  final lower = value.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(accents[char] ?? char);
  }
  return buffer.toString();
}

bool _matchesQuery(String haystack, List<String> tokens) {
  if (tokens.isEmpty) return false;
  final folded = _foldSearchText(haystack);
  return tokens.every(folded.contains);
}

class _SearchEntry {
  const _SearchEntry({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final Key key;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
}

class _SearchData {
  const _SearchData({
    required this.notes,
    required this.scenes,
    required this.structures,
    required this.roomObjects,
    required this.cutouts,
    required this.objectMemories,
    required this.memories,
    required this.sceneById,
    required this.cutoutById,
    required this.roomObjectById,
    required this.objectMemoryByObjectId,
    required this.memoryOriginSceneId,
  });

  final List<Note> notes;
  final List<Scene> scenes;
  final List<Structure> structures;
  final List<RoomObject> roomObjects;
  final List<Cutout> cutouts;
  final List<ObjectMemory> objectMemories;
  final List<Memory> memories;
  final Map<int, Scene> sceneById;
  final Map<int, Cutout> cutoutById;
  final Map<int, RoomObject> roomObjectById;
  final Map<int, ObjectMemory> objectMemoryByObjectId;
  final Map<int, int> memoryOriginSceneId;
}

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _query = TextEditingController();
  late Future<_SearchData> _dataFuture;
  _SearchFilter _filter = _SearchFilter.all;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<_SearchData> _loadData() async {
    final helper = DatabaseHelper.instance;
    final results = await Future.wait<Object>([
      helper.getAllNotes(),
      helper.getAllScenes(),
      helper.getAllStructures(),
      helper.getAllRoomObjects(),
      helper.getAllCutouts(),
      helper.getAllObjectMemories(),
      helper.getAllMemories(),
      helper.getAllHotspots(),
      helper.getAllAssociations(),
    ]);
    final notes = results[0] as List<Note>;
    final scenes = results[1] as List<Scene>;
    final structures = results[2] as List<Structure>;
    final roomObjects = results[3] as List<RoomObject>;
    final cutouts = results[4] as List<Cutout>;
    final objectMemories = results[5] as List<ObjectMemory>;
    final memories = results[6] as List<Memory>;
    final hotspots = results[7] as List<Hotspot>;
    final associations = results[8] as List<Association>;
    final hotspotById = {
      for (final hotspot in hotspots)
        if (hotspot.id != null) hotspot.id!: hotspot,
    };
    final memoryOriginSceneId = <int, int>{};
    for (final association in associations) {
      final hotspot = hotspotById[association.hotspotId];
      if (hotspot == null) continue;
      memoryOriginSceneId.putIfAbsent(
        association.memoryId,
        () => hotspot.sceneId,
      );
    }
    return _SearchData(
      notes: notes,
      scenes: scenes,
      structures: structures,
      roomObjects: roomObjects,
      cutouts: cutouts,
      objectMemories: objectMemories,
      memories: memories,
      sceneById: {
        for (final scene in scenes)
          if (scene.id != null) scene.id!: scene,
      },
      cutoutById: {
        for (final cutout in cutouts)
          if (cutout.id != null) cutout.id!: cutout,
      },
      roomObjectById: {
        for (final object in roomObjects)
          if (object.id != null) object.id!: object,
      },
      objectMemoryByObjectId: {
        for (final memory in objectMemories) memory.roomObjectId: memory,
      },
      memoryOriginSceneId: memoryOriginSceneId,
    );
  }

  void _reload() {
    setState(() {
      _dataFuture = _loadData();
    });
  }

  Future<void> _openNote(Note note) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => NoteEditorScreen(note: note)),
    );
    if (!mounted || changed != true) return;
    _reload();
  }

  Future<void> _openScene(Scene scene) async {
    final id = scene.id;
    if (id == null) return;
    if (scene.type == 'environment') {
      await DatabaseHelper.instance.markSceneOpened(id);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => RoomScreen(sceneId: id)),
      );
    } else {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => SceneViewer(scene: scene)),
      );
    }
  }

  Future<void> _openEnvironment(int sceneId) async {
    await DatabaseHelper.instance.markSceneOpened(sceneId);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => RoomScreen(sceneId: sceneId)),
    );
  }

  Future<void> _openStructure(Structure structure) async {
    final id = structure.id;
    if (id == null) return;
    await DatabaseHelper.instance.markStructureOpened(id);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => StructureScreen(structureId: id)),
    );
  }

  Future<void> _openMemory(Memory memory, int? sceneId) async {
    if (sceneId != null) {
      final scene = await DatabaseHelper.instance.getSceneById(sceneId);
      if (!mounted) return;
      if (scene != null) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => SceneViewer(scene: scene)),
        );
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MemoryViewerScreen(memory: memory),
      ),
    );
  }

  void _showCutoutOrigin(Cutout cutout, _SearchData data) {
    RoomObject? origin;
    for (final object in data.roomObjects) {
      if (object.cutoutId == cutout.id) {
        origin = object;
        break;
      }
    }
    if (origin != null) {
      _openEnvironment(origin.environmentId);
    } else {
      showIsekaiMessage(context, 'Recorte do catálogo sem ambiente de origem');
    }
  }

  List<_SearchEntry> _buildEntries(
    _SearchData data,
    String rawQuery,
    _SearchFilter filter,
  ) {
    final tokens = _foldSearchText(rawQuery)
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return const [];
    final entries = <_SearchEntry>[];
    bool allows(_SearchFilter category) =>
        filter == _SearchFilter.all || filter == category;

    if (allows(_SearchFilter.notes)) {
      for (final note in data.notes) {
        final id = note.id;
        if (id == null) continue;
        if (!_matchesQuery(
          '${note.title}\n${note.body}\n${note.tags}',
          tokens,
        )) {
          continue;
        }
        entries.add(
          _SearchEntry(
            key: Key('search_result_note_$id'),
            title: note.title,
            subtitle: note.tags.isEmpty
                ? 'Nota do Grimório'
                : 'Nota • ${note.tags}',
            icon: Icons.menu_book,
            onTap: () => _openNote(note),
          ),
        );
      }
    }

    if (allows(_SearchFilter.places)) {
      for (final scene in data.scenes) {
        final id = scene.id;
        if (id == null) continue;
        final kind = scene.type == 'environment' ? 'Ambiente' : 'Lugar';
        if (!_matchesQuery('${scene.name}\n$kind', tokens)) continue;
        entries.add(
          _SearchEntry(
            key: Key('search_result_scene_$id'),
            title: scene.name,
            subtitle: kind,
            icon: scene.type == 'environment'
                ? Icons.meeting_room
                : Icons.image_outlined,
            onTap: () => _openScene(scene),
          ),
        );
      }
    }

    if (allows(_SearchFilter.structures)) {
      for (final structure in data.structures) {
        final id = structure.id;
        if (id == null) continue;
        if (!_matchesQuery('${structure.name}\n${structure.kind}', tokens)) {
          continue;
        }
        entries.add(
          _SearchEntry(
            key: Key('search_result_structure_$id'),
            title: structure.name,
            subtitle: 'Estrutura • ${structure.kind}',
            icon: Icons.domain,
            onTap: () => _openStructure(structure),
          ),
        );
      }
    }

    if (allows(_SearchFilter.objects)) {
      for (final object in data.roomObjects) {
        final id = object.id;
        if (id == null) continue;
        final cutout = data.cutoutById[object.cutoutId];
        final memory = data.objectMemoryByObjectId[id];
        final environment = data.sceneById[object.environmentId];
        final label = (object.label ?? '').trim();
        final title = label.isNotEmpty
            ? label
            : (memory?.title ?? cutout?.name ?? 'Recorte $id');
        final searchable = [
          title,
          label,
          cutout?.name ?? '',
          memory?.title ?? '',
          memory?.body ?? '',
          memory?.tags ?? '',
        ].join('\n');
        if (!_matchesQuery(searchable, tokens)) continue;
        entries.add(
          _SearchEntry(
            key: Key('search_result_object_$id'),
            title: title,
            subtitle: environment == null
                ? 'Objeto'
                : 'Objeto em ${environment.name}',
            icon: Icons.category_outlined,
            onTap: () => _openEnvironment(object.environmentId),
          ),
        );
      }
      for (final cutout in data.cutouts) {
        final id = cutout.id;
        if (id == null) continue;
        if (!_matchesQuery('${cutout.name}\n${cutout.category}', tokens)) {
          continue;
        }
        entries.add(
          _SearchEntry(
            key: Key('search_result_cutout_$id'),
            title: cutout.name,
            subtitle: 'Recorte do catálogo • ${cutout.category}',
            icon: Icons.wallpaper,
            onTap: () => _showCutoutOrigin(cutout, data),
          ),
        );
      }
    }

    if (allows(_SearchFilter.memories)) {
      for (final memory in data.memories) {
        final id = memory.id;
        if (id == null) continue;
        if (!_matchesQuery(
          '${memory.title}\n${memory.contentMarkdown}',
          tokens,
        )) {
          continue;
        }
        entries.add(
          _SearchEntry(
            key: Key('search_result_memory_$id'),
            title: memory.title,
            subtitle: 'Memória de cena',
            icon: Icons.auto_stories,
            onTap: () => _openMemory(memory, data.memoryOriginSceneId[id]),
          ),
        );
      }
      for (final memory in data.objectMemories) {
        final id = memory.id;
        if (id == null) continue;
        if (!_matchesQuery(
          '${memory.title}\n${memory.body}\n${memory.tags}',
          tokens,
        )) {
          continue;
        }
        final object = data.roomObjectById[memory.roomObjectId];
        final scene = object == null
            ? null
            : data.sceneById[object.environmentId];
        entries.add(
          _SearchEntry(
            key: Key('search_result_object_memory_$id'),
            title: memory.title,
            subtitle: scene == null
                ? 'Memória de objeto'
                : 'Memória de objeto em ${scene.name}',
            icon: Icons.push_pin_outlined,
            onTap: () {
              if (object == null) {
                showIsekaiMessage(context, 'Ambiente de origem não encontrado');
              } else {
                _openEnvironment(object.environmentId);
              }
            },
          ),
        );
      }
    }
    return entries;
  }

  Widget _filterChip(String label, Key key, _SearchFilter filter) {
    return ChoiceChip(
      key: key,
      label: Text(label),
      selected: _filter == filter,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onSelected: (_) => setState(() => _filter = filter),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('global_search_screen'),
      appBar: AppBar(title: const Text('Busca global')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              key: const Key('global_search_field'),
              controller: _query,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar notas, lugares, objetos, memórias...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        key: const Key('clear_search_button'),
                        tooltip: 'Limpar busca',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _query.clear();
                          setState(() {});
                        },
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                _filterChip(
                  'Tudo',
                  const Key('search_filter_all'),
                  _SearchFilter.all,
                ),
                _filterChip(
                  'Notas',
                  const Key('search_filter_notes'),
                  _SearchFilter.notes,
                ),
                _filterChip(
                  'Lugares',
                  const Key('search_filter_places'),
                  _SearchFilter.places,
                ),
                _filterChip(
                  'Estruturas',
                  const Key('search_filter_structures'),
                  _SearchFilter.structures,
                ),
                _filterChip(
                  'Objetos',
                  const Key('search_filter_objects'),
                  _SearchFilter.objects,
                ),
                _filterChip(
                  'Memórias',
                  const Key('search_filter_memories'),
                  _SearchFilter.memories,
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<_SearchData>(
              future: _dataFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Erro ao carregar busca: ${snapshot.error}'),
                  );
                }
                final data = snapshot.data!;
                if (_query.text.trim().isEmpty) {
                  return const Center(
                    key: Key('search_initial_hint'),
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Digite para buscar em todo o universo.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: IsekaiColors.textMuted),
                      ),
                    ),
                  );
                }
                final entries = _buildEntries(data, _query.text, _filter);
                if (entries.isEmpty) {
                  return const Center(
                    key: Key('search_empty_state'),
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Nenhum resultado encontrado.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: IsekaiColors.textMuted),
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  key: const Key('search_results_list'),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Material(
                      color: IsekaiColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      child: ListTile(
                        key: entry.key,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: IsekaiColors.gold.withValues(alpha: 0.35),
                          ),
                        ),
                        leading: Icon(entry.icon, color: IsekaiColors.gold),
                        title: Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          entry.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          color: IsekaiColors.gold,
                        ),
                        onTap: entry.onTap,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
