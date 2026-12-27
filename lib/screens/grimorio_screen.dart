import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/folder.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/world.dart';
import 'package:ske/screens/note_editor_screen.dart';
import 'package:ske/theme/isekai_theme.dart';

class GrimorioScreen extends StatefulWidget {
  const GrimorioScreen({super.key, this.initialWorldId, this.initialFolderId});

  final int? initialWorldId;
  final int? initialFolderId;

  @override
  State<GrimorioScreen> createState() => _GrimorioScreenState();
}

class _GrimorioScreenState extends State<GrimorioScreen> {
  List<World> _worlds = const [];
  List<Folder> _folders = const [];
  List<Note> _notes = const [];
  int? _selectedWorldId;
  int? _selectedFolderId;
  bool _favoritesOnly = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedWorldId = widget.initialWorldId;
    _selectedFolderId = widget.initialFolderId;
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<Object>([
        DatabaseHelper.instance.getAllWorlds(),
        DatabaseHelper.instance.getAllFolders(),
        DatabaseHelper.instance.getAllNotes(),
      ]);
      if (!mounted) return;
      final worlds = results[0] as List<World>;
      final folders = results[1] as List<Folder>;
      final notes = results[2] as List<Note>;
      final worldIds = worlds.map((world) => world.id).whereType<int>().toSet();
      var worldId = _selectedWorldId;
      if (worldId == null || !worldIds.contains(worldId)) {
        worldId = worlds.isEmpty ? null : worlds.first.id;
      }
      final folderValid = folders.any(
        (folder) => folder.id == _selectedFolderId && folder.worldId == worldId,
      );
      setState(() {
        _worlds = worlds;
        _folders = folders;
        _notes = notes;
        _selectedWorldId = worldId;
        _selectedFolderId = folderValid ? _selectedFolderId : null;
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

  Future<void> _openEditor({Note? note}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => NoteEditorScreen(
          note: note,
          worldId: _selectedWorldId,
          folderId: _selectedFolderId,
        ),
      ),
    );
    if (!mounted || changed != true) return;
    await _load();
  }

  List<Folder> _foldersForWorld(int? worldId) {
    if (worldId == null) return const [];
    final folders = _folders.where((f) => f.worldId == worldId).toList()
      ..sort((a, b) {
        final order = a.sortOrder.compareTo(b.sortOrder);
        if (order != 0) return order;
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });
    return folders;
  }

  String _folderPathLabel(int? folderId) {
    if (folderId == null) return 'Raiz do mundo';
    final byId = {for (final folder in _folders) folder.id: folder};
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

  List<Note> _visibleNotes() {
    final worldId = _selectedWorldId;
    return _notes.where((note) {
      if (worldId != null && (note.worldId ?? worldId) != worldId) {
        return false;
      }
      if (note.folderId != _selectedFolderId) return false;
      if (_favoritesOnly && !note.favorite) return false;
      return true;
    }).toList()..sort((a, b) {
      final updated = b.updatedAt.compareTo(a.updatedAt);
      if (updated != 0) return updated;
      return (b.id ?? 0).compareTo(a.id ?? 0);
    });
  }

  String _noteDetail(Note note) {
    final parts = <String>[];
    if (note.tags.trim().isNotEmpty) parts.add(note.tags.trim());
    parts.add(
      '${note.updatedAt.day.toString().padLeft(2, '0')}/'
      '${note.updatedAt.month.toString().padLeft(2, '0')}/'
      '${note.updatedAt.year}',
    );
    return parts.join(' • ');
  }

  Widget _header() {
    final folders = _foldersForWorld(_selectedWorldId);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: IsekaiColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: IsekaiColors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              key: const Key('grimoire_world_selector'),
              value: _worlds.any((world) => world.id == _selectedWorldId)
                  ? _selectedWorldId
                  : null,
              isExpanded: true,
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
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _selectedWorldId = value;
                  _selectedFolderId = null;
                });
              },
            ),
          ),
          const Divider(height: 16),
          DropdownButtonHideUnderline(
            child: DropdownButton<int?>(
              key: const Key('grimoire_folder_selector'),
              value: folders.any((folder) => folder.id == _selectedFolderId)
                  ? _selectedFolderId
                  : null,
              isExpanded: true,
              dropdownColor: IsekaiColors.surfaceHigh,
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Raiz do mundo'),
                ),
                for (final folder in folders)
                  if (folder.id != null)
                    DropdownMenuItem<int?>(
                      value: folder.id,
                      child: Text(
                        _folderPathLabel(folder.id),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: (value) {
                setState(() => _selectedFolderId = value);
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                key: const Key('grimoire_filter_all'),
                label: const Text('Todas'),
                selected: !_favoritesOnly,
                onSelected: (_) => setState(() => _favoritesOnly = false),
              ),
              ChoiceChip(
                key: const Key('grimoire_filter_favorites'),
                label: const Text('Favoritas'),
                selected: _favoritesOnly,
                onSelected: (_) => setState(() => _favoritesOnly = true),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('grimoire_screen'),
      appBar: AppBar(title: const Text('Grimório')),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_note_button'),
        tooltip: 'Nova nota',
        onPressed: _loading ? null : () => _openEditor(),
        child: const Icon(Icons.note_add_outlined),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Erro ao carregar notas: $_error'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: _header(),
                ),
                Expanded(
                  child: _visibleNotes().isEmpty
                      ? Center(
                          key: const Key('grimoire_empty_state'),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _favoritesOnly
                                  ? 'Nenhuma nota favorita nesta pasta.'
                                  : 'Nenhuma nota nesta pasta ainda.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: IsekaiColors.textMuted,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          key: const Key('notes_list'),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                          itemCount: _visibleNotes().length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final note = _visibleNotes()[index];
                            return IsekaiPlaceCard(
                              key: Key('note_tile_${note.id}'),
                              icon: Icons.menu_book,
                              title: note.favorite
                                  ? '★ ${note.title}'
                                  : note.title,
                              detail: _noteDetail(note),
                              onTap: () => _openEditor(note: note),
                              onLongPress: () => _openEditor(note: note),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
