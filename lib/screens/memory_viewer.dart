import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/models/memory.dart';

class MemoryViewerScreen extends StatefulWidget {
  const MemoryViewerScreen({super.key, required this.memory});

  final Memory memory;

  @override
  State<MemoryViewerScreen> createState() => _MemoryViewerScreenState();
}

class _MemoryViewerScreenState extends State<MemoryViewerScreen> {
  late final QuillController _controller;
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller = QuillController(
      document: Document.fromJson([
        {'insert': widget.memory.contentMarkdown},
        {'insert': '\n'},
      ]),
      selection: const TextSelection.collapsed(offset: 0),
      readOnly: true,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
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
        title: Text(widget.memory.title),
        leading: IconButton(
          key: const Key('memory_back_button'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: QuillEditor.basic(
          controller: _controller,
          focusNode: _focusNode,
          scrollController: _scrollController,
          config: QuillEditorConfig(
            expands: true,
            padding: const EdgeInsets.all(16),
          ),
        ),
      ),
    );
  }
}
