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
