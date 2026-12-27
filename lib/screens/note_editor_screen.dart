import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/note.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/utils/note_links.dart';

class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({super.key, this.note, this.worldId, this.folderId});

  final Note? note;
  final int? worldId;
  final int? folderId;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late final TextEditingController _tags;
  int? _worldId;
  List<Note> _worldNotes = const [];
  bool _favorite = false;
  bool _loadingNotes = true;
  bool _saving = false;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    final note = widget.note;
    _title = TextEditingController(text: note?.title ?? '');
    _body = TextEditingController(text: note?.body ?? '');
    _tags = TextEditingController(text: note?.tags ?? '');
    _favorite = note?.favorite ?? false;
    _worldId = note?.worldId ?? widget.worldId;
    _loadWorldNotes();
  }

  Future<void> _loadWorldNotes() async {
    final worldId =
        _worldId ?? await DatabaseHelper.instance.getOrCreateDefaultWorld();
    final notes = await DatabaseHelper.instance.getNotesForWorld(worldId);
    if (!mounted) return;
    setState(() {
      _worldId = worldId;
      _worldNotes = notes;
      _loadingNotes = false;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _tags.dispose();
    super.dispose();
  }

  Note _currentNote() {
    final existing = widget.note;
    final now = DateTime.now();
    return Note(
      id: existing?.id,
      worldId: _worldId ?? existing?.worldId,
      folderId: existing?.folderId ?? widget.folderId,
      title: _title.text.trim(),
      body: _body.text.trim(),
      tags: _tags.text.trim(),
      favorite: _favorite,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
  }

  List<Note> get _otherNotes {
    final currentId = widget.note?.id;
    return _worldNotes.where((note) => note.id != currentId).toList()
      ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
  }

  Map<String, Note> _resolveTitles() {
    final map = <String, Note>{};
    for (final note in _otherNotes) {
      map.putIfAbsent(normalizeNoteLinkTitle(note.title), () => note);
    }
    final current = _currentNote();
    if (current.id != null && current.title.isNotEmpty) {
      map[normalizeNoteLinkTitle(current.title)] = current;
    }
    return map;
  }

  List<Note> _backlinks() {
    final titleKey = normalizeNoteLinkTitle(_title.text);
    if (titleKey.isEmpty) return const [];
    final result = <Note>[];
    for (final note in _otherNotes) {
      final links = extractNoteLinks(note.body)
          .map(normalizeNoteLinkTitle)
          .toSet();
      if (links.contains(titleKey)) {
        result.add(note);
      }
    }
    return result;
  }

  Future<void> _openNote(Note note) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => NoteEditorScreen(note: note)),
    );
    if (!mounted) return;
    await _loadWorldNotes();
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Informe um título para a nota.');
      return;
    }
    setState(() {
      _saving = true;
      _titleError = null;
    });
    final note = _currentNote();
    if (note.id == null) {
      await DatabaseHelper.instance.insertNote(note);
    } else {
      await DatabaseHelper.instance.updateNote(note);
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final id = widget.note?.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('confirm_delete_note_dialog'),
          title: const Text('Excluir nota'),
          content: Text("Deseja excluir a nota '${widget.note!.title}'?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_note_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await DatabaseHelper.instance.deleteNote(id);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Widget _linksPanel() {
    final outgoing = extractNoteLinks(_body.text);
    final resolved = _resolveTitles();
    return Column(
      key: const Key('note_links_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Links neste texto',
          style: TextStyle(
            fontFamily: isekaiSerif,
            fontSize: 16,
            color: IsekaiColors.goldSoft,
          ),
        ),
        const SizedBox(height: 8),
        if (outgoing.isEmpty)
          const Text(
            'Use [[Título]] no corpo para criar links entre notas.',
            style: TextStyle(color: IsekaiColors.textMuted, fontSize: 13),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (var i = 0; i < outgoing.length; i++)
                if (resolved[normalizeNoteLinkTitle(outgoing[i])]
                    case final note?)
                  ActionChip(
                    key: Key('note_link_resolved_$i'),
                    avatar: const Icon(Icons.link, size: 16),
                    label: Text('[[${outgoing[i]}]]'),
                    onPressed: () => _openNote(note),
                  )
                else
                  Chip(
                    key: Key('note_link_pending_$i'),
                    avatar: const Icon(Icons.link_off, size: 16),
                    label: Text('[[${outgoing[i]}]] pendente'),
                  ),
            ],
          ),
      ],
    );
  }

  Widget _backlinksPanel() {
    final backlinks = _backlinks();
    return Column(
      key: const Key('note_backlinks_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Backlinks',
          style: TextStyle(
            fontFamily: isekaiSerif,
            fontSize: 16,
            color: IsekaiColors.goldSoft,
          ),
        ),
        const SizedBox(height: 8),
        if (backlinks.isEmpty)
          const Text(
            'Nenhuma nota aponta para este título.',
            style: TextStyle(color: IsekaiColors.textMuted, fontSize: 13),
          )
        else
          for (final note in backlinks)
            ListTile(
              key: Key('note_backlink_${note.id}'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.menu_book, color: IsekaiColors.gold),
              title: Text(note.title),
              subtitle: Text(
                note.tags.isEmpty ? 'Nota' : note.tags,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => _openNote(note),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.note == null;
    return Scaffold(
      key: const Key('note_editor_screen'),
      appBar: AppBar(
        title: Text(isNew ? 'Nova nota' : 'Nota'),
        actions: [
          IconButton(
            key: const Key('note_favorite_button'),
            tooltip: _favorite ? 'Remover dos favoritos' : 'Favoritar',
            icon: Icon(_favorite ? Icons.star : Icons.star_border),
            onPressed: () => setState(() => _favorite = !_favorite),
          ),
          if (!isNew)
            IconButton(
              key: const Key('note_delete_button'),
              tooltip: 'Excluir nota',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          IconButton(
            key: const Key('note_save_button'),
            tooltip: 'Salvar nota',
            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('note_title_field'),
                controller: _title,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Título',
                  errorText: _titleError,
                ),
                onChanged: (_) {
                  if (_titleError != null) {
                    setState(() => _titleError = null);
                  } else {
                    setState(() {});
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('note_body_field'),
                controller: _body,
                minLines: 5,
                maxLines: 10,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: 'Corpo (use [[Título]] para links)',
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('note_tags_field'),
                controller: _tags,
                decoration: const InputDecoration(
                  labelText: 'Etiquetas (separadas por vírgula)',
                ),
              ),
              const SizedBox(height: 16),
              if (!_loadingNotes) _linksPanel(),
              const SizedBox(height: 16),
              if (!_loadingNotes) _backlinksPanel(),
            ],
          ),
        ),
      ),
    );
  }
}
