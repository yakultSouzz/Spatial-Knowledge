import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/surface_layer.dart';

Future<bool?> showSurfaceLayersSheet(
  BuildContext context, {
  required String targetType,
  required int targetId,
  required Future<String?> Function() pickImage,
  required VoidCallback onChanged,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => SurfaceLayersSheet(
      targetType: targetType,
      targetId: targetId,
      pickImage: pickImage,
      onChanged: onChanged,
    ),
  );
}

class SurfaceLayersSheet extends StatefulWidget {
  const SurfaceLayersSheet({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.pickImage,
    required this.onChanged,
  });

  final String targetType;
  final int targetId;
  final Future<String?> Function() pickImage;
  final VoidCallback onChanged;

  @override
  State<SurfaceLayersSheet> createState() => _SurfaceLayersSheetState();
}

class _SurfaceLayersSheetState extends State<SurfaceLayersSheet> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  List<SurfaceLayer> _layers = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final layers = await _db.getSurfaceLayersForTarget(
      widget.targetType,
      widget.targetId,
    );
    if (!mounted) return;
    setState(() {
      _layers = layers;
      _loading = false;
    });
  }

  void _changed() {
    widget.onChanged();
  }

  Future<void> _addLayer() async {
    if (_busy) return;
    final path = await widget.pickImage();
    if (!mounted || path == null || path.trim().isEmpty) return;
    setState(() => _busy = true);
    final maxOrder = _layers.fold<int>(
      -1,
      (max, layer) => layer.zOrder > max ? layer.zOrder : max,
    );
    await _db.insertSurfaceLayer(
      SurfaceLayer(
        targetType: widget.targetType,
        targetId: widget.targetId,
        imagePath: path.trim(),
        zOrder: maxOrder + 1,
      ),
    );
    if (!mounted) return;
    _changed();
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _persistOrder() async {
    for (var i = 0; i < _layers.length; i++) {
      final layer = _layers[i];
      if (layer.zOrder != i && layer.id != null) {
        await _db.updateSurfaceLayer(layer.copyWith(zOrder: i));
      }
    }
  }

  Future<void> _move(SurfaceLayer layer, int delta) async {
    if (_busy) return;
    final index = _layers.indexWhere((item) => item.id == layer.id);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= _layers.length) return;
    setState(() {
      _busy = true;
      final reordered = [..._layers];
      final item = reordered.removeAt(index);
      reordered.insert(target, item);
      _layers = reordered;
    });
    await _persistOrder();
    _changed();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _toggleVisible(SurfaceLayer layer) async {
    await _db.updateSurfaceLayer(layer.copyWith(visible: !layer.visible));
    _changed();
    await _load();
  }

  Future<void> _duplicate(SurfaceLayer layer) async {
    final maxOrder = _layers.fold<int>(
      -1,
      (max, item) => item.zOrder > max ? item.zOrder : max,
    );
    await _db.insertSurfaceLayer(
      SurfaceLayer(
        targetType: layer.targetType,
        targetId: layer.targetId,
        imagePath: layer.imagePath,
        zOrder: maxOrder + 1,
        offsetX: layer.offsetX,
        offsetY: layer.offsetY,
        scale: layer.scale,
        rotationDeg: layer.rotationDeg,
        opacity: layer.opacity,
        visible: layer.visible,
        cropRectJson: layer.cropRectJson,
      ),
    );
    _changed();
    await _load();
  }

  Future<void> _delete(SurfaceLayer layer) async {
    final id = layer.id;
    if (id == null) return;
    await _db.deleteSurfaceLayer(id);
    _changed();
    await _load();
  }

  Future<void> _edit(SurfaceLayer layer) async {
    final values = await showModalBottomSheet<_LayerValues>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LayerAdjustSheet(layer: layer),
    );
    if (!mounted || values == null) return;
    await _db.updateSurfaceLayer(
      layer.copyWith(
        offsetX: values.adjustment.offsetX,
        offsetY: values.adjustment.offsetY,
        scale: values.adjustment.scale,
        rotationDeg: values.adjustment.rotationDeg,
        opacity: values.opacity,
      ),
    );
    _changed();
    await _load();
  }

  String _layerLabel(SurfaceLayer layer, int index) {
    final name = (layer.imagePath ?? '').split(RegExp(r'[/\\]')).last;
    return name.isEmpty ? 'Camada ${index + 1}' : name;
  }

  Widget _layerTile(SurfaceLayer layer, int index) {
    final id = layer.id;
    final canUp = index > 0;
    final canDown = index < _layers.length - 1;
    return Container(
      key: ValueKey('surface_layer_$id'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: layer.visible
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.04),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: ValueKey('surface_layer_visibility_$id'),
                tooltip: layer.visible ? 'Ocultar camada' : 'Mostrar camada',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  layer.visible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => _toggleVisible(layer),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _layerLabel(layer, index),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: layer.visible
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.45),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Opacidade ${(layer.opacity * 100).round()}%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('surface_layer_edit_$id'),
                tooltip: 'Ajustar camada',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.tune),
                onPressed: () => _edit(layer),
              ),
              IconButton(
                key: ValueKey('surface_layer_delete_$id'),
                tooltip: 'Remover camada',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(layer),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 0,
            children: [
              IconButton(
                key: ValueKey('surface_layer_up_$id'),
                tooltip: 'Subir camada',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.arrow_upward),
                onPressed: canUp && !_busy ? () => _move(layer, -1) : null,
              ),
              IconButton(
                key: ValueKey('surface_layer_down_$id'),
                tooltip: 'Descer camada',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.arrow_downward),
                onPressed: canDown && !_busy ? () => _move(layer, 1) : null,
              ),
              IconButton(
                key: ValueKey('surface_layer_duplicate_$id'),
                tooltip: 'Duplicar camada',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.copy_outlined),
                onPressed: _busy ? null : () => _duplicate(layer),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            key: const Key('surface_layers_sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Camadas',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Empilhe imagens sobre esta superfície. A de cima aparece por último.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_layers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'Nenhuma camada ainda.',
                    key: Key('surface_layers_empty'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              else
                for (var i = 0; i < _layers.length; i++)
                  _layerTile(_layers[i], i),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                key: const Key('surface_add_layer_button'),
                onPressed: _busy ? null : _addLayer,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Adicionar camada'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('surface_bake_button'),
                onPressed: _busy || _layers.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Fundir em imagem única'),
              ),
              const SizedBox(height: 4),
              TextButton(
                key: const Key('surface_layers_close'),
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Fechar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LayerValues {
  const _LayerValues(this.adjustment, this.opacity);

  final ImageUvAdjustment adjustment;
  final double opacity;
}

class _LayerAdjustSheet extends StatefulWidget {
  const _LayerAdjustSheet({required this.layer});

  final SurfaceLayer layer;

  @override
  State<_LayerAdjustSheet> createState() => _LayerAdjustSheetState();
}

class _LayerAdjustSheetState extends State<_LayerAdjustSheet> {
  late final TextEditingController _offsetX;
  late final TextEditingController _offsetY;
  late final TextEditingController _scale;
  late final TextEditingController _rotation;
  late final TextEditingController _opacity;

  @override
  void initState() {
    super.initState();
    final layer = widget.layer;
    _offsetX = TextEditingController(text: _fmt(layer.offsetX));
    _offsetY = TextEditingController(text: _fmt(layer.offsetY));
    _scale = TextEditingController(text: _fmt(layer.scale));
    _rotation = TextEditingController(text: _fmt(layer.rotationDeg));
    _opacity = TextEditingController(text: _fmt(layer.opacity));
  }

  @override
  void dispose() {
    _offsetX.dispose();
    _offsetY.dispose();
    _scale.dispose();
    _rotation.dispose();
    _opacity.dispose();
    super.dispose();
  }

  String _fmt(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toStringAsFixed(2);
  }

  double _read(TextEditingController controller, double fallback) {
    final raw = controller.text.trim().replaceAll(',', '.');
    final value = double.tryParse(raw);
    return value == null || !value.isFinite ? fallback : value;
  }

  _LayerValues _value() {
    final layer = widget.layer;
    return _LayerValues(
      ImageUvAdjustment(
        offsetX: _read(_offsetX, layer.offsetX).clamp(-2.0, 2.0),
        offsetY: _read(_offsetY, layer.offsetY).clamp(-2.0, 2.0),
        scale: _read(_scale, layer.scale).clamp(0.1, 4.0),
        rotationDeg: _read(_rotation, layer.rotationDeg).clamp(-180.0, 180.0),
      ),
      _read(_opacity, layer.opacity).clamp(0.0, 1.0),
    );
  }

  void _nudge(
    TextEditingController controller,
    double delta,
    double min,
    double max,
    double fallback,
  ) {
    final current = _read(controller, fallback);
    final next = (current + delta).clamp(min, max).toDouble();
    controller.text = _fmt(next);
  }

  Widget _row({
    required String keyBase,
    required String label,
    required TextEditingController controller,
    required double step,
    required double min,
    required double max,
    required double fallback,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        IconButton(
          key: Key('${keyBase}_minus'),
          tooltip: 'Diminuir',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: () => _nudge(controller, -step, min, max, fallback),
        ),
        Expanded(
          child: TextField(
            key: Key('${keyBase}_field'),
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(isDense: true),
          ),
        ),
        IconButton(
          key: Key('${keyBase}_plus'),
          tooltip: 'Aumentar',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(Icons.add_circle_outline),
          onPressed: () => _nudge(controller, step, min, max, fallback),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            key: const Key('surface_layer_uv_sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ajustar camada',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              _row(
                keyBase: 'surface_layer_offset_x',
                label: 'Desloc. X',
                controller: _offsetX,
                step: 0.05,
                min: -2,
                max: 2,
                fallback: widget.layer.offsetX,
              ),
              _row(
                keyBase: 'surface_layer_offset_y',
                label: 'Desloc. Y',
                controller: _offsetY,
                step: 0.05,
                min: -2,
                max: 2,
                fallback: widget.layer.offsetY,
              ),
              _row(
                keyBase: 'surface_layer_scale',
                label: 'Escala',
                controller: _scale,
                step: 0.1,
                min: 0.1,
                max: 4,
                fallback: widget.layer.scale,
              ),
              _row(
                keyBase: 'surface_layer_rotation',
                label: 'Giro (°)',
                controller: _rotation,
                step: 15,
                min: -180,
                max: 180,
                fallback: widget.layer.rotationDeg,
              ),
              _row(
                keyBase: 'surface_layer_opacity',
                label: 'Opacidade',
                controller: _opacity,
                step: 0.1,
                min: 0,
                max: 1,
                fallback: widget.layer.opacity,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('surface_layer_uv_cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const Key('surface_layer_uv_apply'),
                      onPressed: () => Navigator.of(context).pop(_value()),
                      child: const Text('Aplicar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
