import 'package:ske/models/note.dart';

final RegExp _noteLinkPattern = RegExp(r'\[\[([^\[\]\n]+)\]\]');
final RegExp _spacePattern = RegExp(r'\s+');

String normalizeNoteLinkTitle(String title) {
  return title.trim().toLowerCase().replaceAll(_spacePattern, ' ');
}

List<String> extractNoteLinks(String body) {
  final result = <String>[];
  final seen = <String>{};
  for (final match in _noteLinkPattern.allMatches(body)) {
    final raw = match.group(1) ?? '';
    final target = raw.split('|').first.trim();
    if (target.isEmpty) continue;
    final key = normalizeNoteLinkTitle(target);
    if (!seen.add(key)) continue;
    result.add(target);
  }
  return result;
}

class NoteLink {
  final int fromNoteId;
  final String targetTitle;
  final int? targetNoteId;

  const NoteLink({
    required this.fromNoteId,
    required this.targetTitle,
    this.targetNoteId,
  });

  bool get isPending => targetNoteId == null;
}

class NoteLinkGraph {
  final List<NoteLink> links;
  final Map<int, List<NoteLink>> outgoingByNoteId;
  final Map<int, List<NoteLink>> backlinksByNoteId;

  const NoteLinkGraph({
    required this.links,
    required this.outgoingByNoteId,
    required this.backlinksByNoteId,
  });

  List<NoteLink> get pendingLinks =>
      links.where((link) => link.isPending).toList();

  factory NoteLinkGraph.fromNotes(List<Note> notes) {
    final sorted = [...notes]..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
    String scopeKey(Note note, String title) =>
        '${note.worldId ?? 0}\u0000${normalizeNoteLinkTitle(title)}';
    final titleToNoteId = <String, int>{};
    for (final note in sorted) {
      final id = note.id;
      if (id == null) continue;
      titleToNoteId.putIfAbsent(scopeKey(note, note.title), () => id);
    }
    final links = <NoteLink>[];
    final outgoing = <int, List<NoteLink>>{};
    final backlinks = <int, List<NoteLink>>{};
    for (final note in sorted) {
      final fromId = note.id;
      if (fromId == null) continue;
      for (final targetTitle in extractNoteLinks(note.body)) {
        final targetId = titleToNoteId[scopeKey(note, targetTitle)];
        final link = NoteLink(
          fromNoteId: fromId,
          targetTitle: targetTitle,
          targetNoteId: targetId,
        );
        links.add(link);
        outgoing.putIfAbsent(fromId, () => []).add(link);
        if (targetId != null) {
          backlinks.putIfAbsent(targetId, () => []).add(link);
        }
      }
    }
    return NoteLinkGraph(
      links: links,
      outgoingByNoteId: outgoing,
      backlinksByNoteId: backlinks,
    );
  }
}
