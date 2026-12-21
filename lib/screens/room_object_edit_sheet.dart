import 'package:material_ui/material_ui.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/theme/isekai_theme.dart';

class RoomObjectEditResult {
  const RoomObjectEditResult({required this.action, required this.object});

  final String action;
  final RoomObject object;
}

const Map<int, String> roomObjectLayerLabels = {
  0: 'Chão',
  1: 'Paredes',
  2: 'Objetos',
  3: 'Primeiro plano',
};

Future<RoomObjectEditResult?> showRoomObjectEditSheet(
  BuildContext context, {
  required RoomObject object,
}) {
  return showModalBottomSheet<RoomObjectEditResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _RoomObjectEditSheet(object: object),
  );
}

class _RoomObjectEditSheet extends StatefulWidget {
  const _RoomObjectEditSheet({required this.object});

  final RoomObject object;

  @override
  State<_RoomObjectEditSheet> createState() => _RoomObjectEditSheetState();
}

class _RoomObjectEditSheetState extends State<_RoomObjectEditSheet> {
  late final TextEditingController _label = TextEditingController(
    text: widget.object.label ?? '',
  );
  late final TextEditingController _height = TextEditingController(
    text: _fmt(widget.object.heightM),
  );
  late final TextEditingController _rotation = TextEditingController(
    text: _fmt(widget.object.rotationYDeg),
  );
  late final TextEditingController _x = TextEditingController(
    text: _fmt(widget.object.x),
  );
  late final TextEditingController _z = TextEditingController(
    text: _fmt(widget.object.z),
  );
  late int _layer = widget.object.layer;
  late bool _billboard = widget.object.billboard;

  static String _fmt(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toStringAsFixed(2).replaceAll('.', ',');
  }

  static double _parse(String text, double fallback) {
    return double.tryParse(text.trim().replaceAll(',', '.')) ?? fallback;
  }

  @override
  void dispose() {
    _label.dispose();
    _height.dispose();
    _rotation.dispose();
    _x.dispose();
    _z.dispose();
    super.dispose();
  }

  RoomObject _edited() {
    final height = _parse(_height.text, widget.object.heightM).clamp(
      0.05,
      20.0,
    );
    final label = _label.text.trim();
    return widget.object.copyWith(
      label: label.isEmpty ? null : label,
      clearLabel: label.isEmpty,
      heightM: height,
      rotationYDeg: _parse(
        _rotation.text,
        widget.object.rotationYDeg,
      ),
      x: _parse(_x.text, widget.object.x),
      z: _parse(_z.text, widget.object.z),
      layer: _layer,
      billboard: _billboard,
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: IsekaiColors.cyan,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        key: const Key('room_object_edit_sheet'),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Editar recorte',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                key: const Key('room_object_edit_scroll'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _section('Identidade', [
                      TextField(
                        key: const Key('room_object_name_field'),
                        controller: _label,
                        decoration: const InputDecoration(
                          labelText: 'Nome/rótulo',
                        ),
                      ),
                    ]),
                    _section('Tamanho', [
                      TextField(
                        key: const Key('room_object_height_field'),
                        controller: _height,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Altura (m)',
                        ),
                      ),
                    ]),
                    _section('Rotação', [
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final deg in [0, 90, 180, 270])
                            ActionChip(
                              key: Key('room_object_rotation_$deg'),
                              label: Text('$deg°'),
                              onPressed: () => setState(() {
                                _rotation.text = '$deg';
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('room_object_rotation_field'),
                        controller: _rotation,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Rotação livre (°)',
                        ),
                      ),
                    ]),
                    _section('Posição na planta', [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('room_object_x_field'),
                              controller: _x,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'X (m)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              key: const Key('room_object_z_field'),
                              controller: _z,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Z (m)',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ]),
                    _section('Camada', [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final entry in roomObjectLayerLabels.entries)
                            ChoiceChip(
                              key: Key('room_object_layer_${entry.key}'),
                              label: Text(entry.value),
                              selected: _layer == entry.key,
                              onSelected: (_) =>
                                  setState(() => _layer = entry.key),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Camada define quem aparece na frente quando recortes '
                        'se sobrepõem.',
                        key: Key('room_object_layer_help'),
                        style: TextStyle(
                          fontSize: 12,
                          color: IsekaiColors.textMuted,
                        ),
                      ),
                    ]),
                    SwitchListTile(
                      key: const Key('room_object_billboard_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Encara a câmera'),
                      subtitle: const Text(
                        'Gira só na vertical ao andar; na Planta mantém a '
                        'rotação fixa.',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _billboard,
                      onChanged: (value) =>
                          setState(() => _billboard = value),
                    ),
                    OutlinedButton.icon(
                      key: const Key('room_object_memory_button'),
                      onPressed: () => Navigator.of(context).pop(
                        RoomObjectEditResult(
                          action: 'memory',
                          object: _edited(),
                        ),
                      ),
                      icon: const Icon(Icons.psychology_alt_outlined),
                      label: const Text('Memória Loci'),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: const Key('room_object_save_button'),
                    onPressed: () => Navigator.of(context).pop(
                      RoomObjectEditResult(
                        action: 'save',
                        object: _edited(),
                      ),
                    ),
                    child: const Text('Salvar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('room_object_duplicate_button'),
                    onPressed: () => Navigator.of(context).pop(
                      RoomObjectEditResult(
                        action: 'duplicate',
                        object: _edited(),
                      ),
                    ),
                    icon: const Icon(Icons.copy_all_outlined),
                    label: const Text('Duplicar'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    key: const Key('room_object_delete_button'),
                    onPressed: () => Navigator.of(context).pop(
                      RoomObjectEditResult(
                        action: 'delete',
                        object: _edited(),
                      ),
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Excluir'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    key: const Key('room_object_cancel_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
