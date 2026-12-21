import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/theme/isekai_theme.dart';

class ObjectMemoryEditResult {
  const ObjectMemoryEditResult({
    required this.action,
    this.title = '',
    this.body = '',
    this.tags = '',
    this.imagePath,
    this.removeImage = false,
  });

  final String action;
  final String title;
  final String body;
  final String tags;
  final String? imagePath;
  final bool removeImage;
}

Future<ObjectMemoryEditResult?> showObjectMemoryEditor(
  BuildContext context, {
  required RoomObject object,
  required ObjectMemory? memory,
  required int locusNumber,
  required Future<String?> Function() pickImage,
}) {
  return showModalBottomSheet<ObjectMemoryEditResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ObjectMemoryEditSheet(
      object: object,
      memory: memory,
      locusNumber: locusNumber,
      pickImage: pickImage,
    ),
  );
}

class _ObjectMemoryEditSheet extends StatefulWidget {
  const _ObjectMemoryEditSheet({
    required this.object,
    required this.memory,
    required this.locusNumber,
    required this.pickImage,
  });

  final RoomObject object;
  final ObjectMemory? memory;
  final int locusNumber;
  final Future<String?> Function() pickImage;

  @override
  State<_ObjectMemoryEditSheet> createState() => _ObjectMemoryEditSheetState();
}

class _ObjectMemoryEditSheetState extends State<_ObjectMemoryEditSheet> {
  late final TextEditingController _title = TextEditingController(
    text: widget.memory?.title ?? '',
  );
  late final TextEditingController _body = TextEditingController(
    text: widget.memory?.body ?? '',
  );
  late final TextEditingController _tags = TextEditingController(
    text: widget.memory?.tags ?? '',
  );
  String? _imagePath;
  bool _removeImage = false;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    _imagePath = widget.memory?.imagePath;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final path = await widget.pickImage();
    if (!mounted || path == null) return;
    setState(() {
      _imagePath = path;
      _removeImage = false;
    });
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Dê um nome à memória.');
      return;
    }
    Navigator.of(context).pop(
      ObjectMemoryEditResult(
        action: 'save',
        title: title,
        body: _body.text.trim(),
        tags: _tags.text.trim(),
        imagePath: _imagePath,
        removeImage: _removeImage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.object.label?.trim();
    final objectName = label == null || label.isEmpty
        ? 'Recorte ${widget.object.id ?? ''}'.trim()
        : label;
    return SafeArea(
      child: Padding(
        key: const Key('memory_editor_sheet'),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Memória do recorte',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '$objectName • Loci #${widget.locusNumber}',
                key: const Key('memory_editor_locus_label'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: IsekaiColors.cyan,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('memory_title_field'),
                controller: _title,
                decoration: InputDecoration(
                  labelText: 'Título',
                  errorText: _titleError,
                ),
                onChanged: (_) {
                  if (_titleError != null) setState(() => _titleError = null);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('memory_body_field'),
                controller: _body,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Corpo'),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('memory_tags_field'),
                controller: _tags,
                decoration: const InputDecoration(
                  labelText: 'Tags (separadas por vírgula)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('memory_image_button'),
                      onPressed: _pickImage,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(
                        _imagePath == null || _imagePath!.isEmpty
                            ? 'Adicionar imagem'
                            : 'Trocar imagem',
                      ),
                    ),
                  ),
                  if (_imagePath != null && _imagePath!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      key: const Key('memory_image_remove_button'),
                      tooltip: 'Remover imagem',
                      onPressed: () => setState(() {
                        _imagePath = null;
                        _removeImage = true;
                      }),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ],
              ),
              if (_imagePath != null && _imagePath!.isNotEmpty) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(_imagePath!),
                    key: const Key('memory_image_preview'),
                    height: 120,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 40,
                      child: Center(child: Icon(Icons.broken_image_outlined)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      key: const Key('memory_save_button'),
                      onPressed: _save,
                      child: const Text('Salvar memória'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('memory_delete_button'),
                      onPressed: widget.memory == null
                          ? null
                          : () => Navigator.of(context).pop(
                              const ObjectMemoryEditResult(action: 'delete'),
                            ),
                      child: const Text('Excluir memória'),
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
