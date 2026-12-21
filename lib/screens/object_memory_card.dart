import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/theme/isekai_theme.dart';

Future<String?> showObjectMemoryCard(
  BuildContext context, {
  required RoomObject object,
  required ObjectMemory memory,
  required Future<ObjectMemory?> Function(bool remembered) onReview,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.82,
    ),
    builder: (_) => _ObjectMemoryCard(
      object: object,
      memory: memory,
      onReview: onReview,
    ),
  );
}

class _ObjectMemoryCard extends StatefulWidget {
  const _ObjectMemoryCard({
    required this.object,
    required this.memory,
    required this.onReview,
  });

  final RoomObject object;
  final ObjectMemory memory;
  final Future<ObjectMemory?> Function(bool remembered) onReview;

  @override
  State<_ObjectMemoryCard> createState() => _ObjectMemoryCardState();
}

class _ObjectMemoryCardState extends State<_ObjectMemoryCard> {
  late ObjectMemory _memory = widget.memory;
  bool _reviewing = false;
  bool _revealed = false;
  bool _savingReview = false;

  String _dateLabel(DateTime? date) {
    if (date == null) return 'Ainda não revisada';
    final local = date.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return 'Última revisão: $dd/$mm/${local.year} $hh:$min';
  }

  void _startReview() {
    if (_savingReview) return;
    setState(() {
      _reviewing = true;
      _revealed = false;
    });
  }

  void _revealReview() {
    setState(() => _revealed = true);
  }

  Future<void> _submitReview(bool remembered) async {
    if (_savingReview) return;
    setState(() => _savingReview = true);
    final updated = await widget.onReview(remembered);
    if (!mounted) return;
    setState(() {
      _savingReview = false;
      if (updated != null) {
        _memory = updated;
        _reviewing = false;
        _revealed = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.object.label?.trim();
    final objectName = label == null || label.isEmpty
        ? 'Recorte ${widget.object.id ?? ''}'.trim()
        : label;
    final imagePath = _memory.imagePath;
    final tags = _memory.tagList;
    final showDetails = !_reviewing || _revealed;
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('memory_card'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  key: const Key('memory_card_locus'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: IsekaiColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: IsekaiColors.gold.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    _reviewing
                        ? 'LOCUS #${_memory.locusNumber}'
                        : 'Loci #${_memory.locusNumber}',
                    style: const TextStyle(
                      color: IsekaiColors.goldSoft,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (!_reviewing) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      objectName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: IsekaiColors.textMuted),
                    ),
                  ),
                ] else
                  const Spacer(),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (_reviewing && !_revealed) ...[
              const SizedBox(height: 20),
              Text(
                'O que está aqui?',
                key: const Key('memory_review_prompt'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('memory_review_reveal_button'),
                onPressed: _revealReview,
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Mostrar'),
              ),
            ],
            if (showDetails) ...[
              const SizedBox(height: 4),
              Text(
                _memory.title,
                key: const Key('memory_card_title'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (imagePath != null && imagePath.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(imagePath),
                    key: const Key('memory_card_image'),
                    height: 160,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 40,
                      child: Center(child: Icon(Icons.broken_image_outlined)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                _memory.body.trim().isEmpty ? 'Sem corpo.' : _memory.body,
                key: const Key('memory_card_body'),
                style: const TextStyle(color: IsekaiColors.text),
              ),
              const SizedBox(height: 10),
              if (tags.isEmpty)
                const Text(
                  'Sem tags',
                  key: Key('memory_card_tags'),
                  style: TextStyle(color: IsekaiColors.textMuted, fontSize: 12),
                )
              else
                Wrap(
                  key: const Key('memory_card_tags'),
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final tag in tags)
                      Chip(
                        label: Text(tag),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              Text(
                'Lembrou ${_memory.recallOk} • Esqueceu ${_memory.recallMiss}',
                key: const Key('memory_card_recall'),
                style: const TextStyle(
                  color: IsekaiColors.cyan,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _dateLabel(_memory.lastReviewedAt),
                key: const Key('memory_card_last_reviewed'),
                style: const TextStyle(
                  color: IsekaiColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
            if (_reviewing && _revealed) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('memory_review_remember_button'),
                      onPressed: _savingReview
                          ? null
                          : () => _submitReview(true),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Lembrei'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('memory_review_forget_button'),
                      onPressed: _savingReview
                          ? null
                          : () => _submitReview(false),
                      icon: const Icon(Icons.help_outline),
                      label: const Text('Esqueci'),
                    ),
                  ),
                ],
              ),
            ],
            if (!_reviewing) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('memory_card_edit_button'),
                      onPressed: () => Navigator.of(context).pop('edit'),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Editar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('memory_card_review_button'),
                      onPressed: _savingReview ? null : _startReview,
                      icon: const Icon(Icons.school_outlined),
                      label: const Text('Revisar'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
