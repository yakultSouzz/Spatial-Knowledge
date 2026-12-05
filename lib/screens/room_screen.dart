import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Molde de ambiente em primeira pessoa, com medidas ajustáveis.
/// Cada peça começa vazia, com uma cor. Tocar de perto abre a memória dela.
/// Medidas e memórias vivem só enquanto o app está aberto.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

const double _eye = 1.5;
const double _near = 0.05;
const double _reach = 1.8;
const double _margin = 0.25;
const String _idle = 'Arraste para andar. Chegue perto e toque em uma peça.';

class _V {
  const _V(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

/// Medidas do ambiente, em metros.
class _Dims {
  const _Dims(this.width, this.length, this.height);
  final double width;
  final double length;
  final double height;

  String get label => '${_fmt(width)} × ${_fmt(length)} × ${_fmt(height)} m';
}

String _fmt(double v) => v == v.roundToDouble()
    ? '${v.round()}'
    : v.toStringAsFixed(1).replaceAll('.', ',');

const Map<String, _Dims> _presets = {
  'Quarto': _Dims(3, 3, 2.7),
  'Garagem': _Dims(3, 6, 2.5),
  'Salão': _Dims(10, 15, 4),
};

/// Peça plana do molde. [du] e [dv] são direções unitárias.
class _Piece {
  const _Piece(
      this.name, this.color, this.origin, this.du, this.dv, this.w, this.h);
  final String name;
  final Color color;
  final _V origin;
  final _V du;
  final _V dv;
  final double w;
  final double h;

  _V at(double u, double v) => _V(
        origin.x + du.x * u + dv.x * v,
        origin.y + du.y * u + dv.y * v,
        origin.z + du.z * u + dv.z * v,
      );
}

/// A ordem importa: o toque em _tap usa os mesmos índices.
List<_Piece> _buildPieces(_Dims d) {
  final x = d.width / 2;
  final z = d.length / 2;
  const up = _V(0, 1, 0);
  return [
    _Piece('Parede da frente', const Color(0xFF9DB4A8), _V(-x, 0, -z),
        const _V(1, 0, 0), up, d.width, d.height),
    _Piece('Parede da direita', const Color(0xFFC4A08C), _V(x, 0, -z),
        const _V(0, 0, 1), up, d.length, d.height),
    _Piece('Parede de trás', const Color(0xFFA5A1BC), _V(x, 0, z),
        const _V(-1, 0, 0), up, d.width, d.height),
    _Piece('Parede da esquerda', const Color(0xFFCDBB8C), _V(-x, 0, z),
        const _V(0, 0, -1), up, d.length, d.height),
    _Piece('Chão', const Color(0xFF8F6A4C), _V(-x, 0, z), const _V(1, 0, 0),
        const _V(0, 0, -1), d.width, d.length),
    _Piece('Teto', const Color(0xFFD9D5CA), _V(-x, d.height, -z),
        const _V(1, 0, 0), const _V(0, 0, 1), d.width, d.length),
  ];
}

class _Camera {
  const _Camera(this.x, this.z, this.yaw);
  final double x;
  final double z;
  final double yaw;
}

_Camera _startFor(_Dims d) => _Camera(0, d.length / 2 - _margin, 0);

double _focal(Size s) =>
    math.max(0.88, (s.width / s.height) / math.tan(35 * math.pi / 180)) *
    s.height /
    2;

class _RoomScreenState extends State<RoomScreen> {
  static final Map<String, List<String>> _memories = {};
  static _Dims _saved = const _Dims(3, 3, 2.7);

  _Dims _dims = _saved;
  late List<_Piece> _pieces = _buildPieces(_dims);
  late _Camera _cam = _startFor(_dims);
  String _hint = _idle;

  void _move(double forward, double side, [double turn = 0]) {
    setState(() {
      _hint = _idle;
      final yaw = _cam.yaw + turn;
      final s = math.sin(yaw);
      final c = math.cos(yaw);
      final limX = _dims.width / 2 - _margin;
      final limZ = _dims.length / 2 - _margin;
      _cam = _Camera(
        (_cam.x + s * forward + c * side).clamp(-limX, limX),
        (_cam.z - c * forward + s * side).clamp(-limZ, limZ),
        yaw,
      );
    });
  }

  Future<void> _editDims() async {
    final result = await showDialog<_Dims>(
      context: context,
      builder: (_) => _DimsDialog(initial: _dims),
    );
    if (!mounted || result == null) return;
    setState(() {
      _dims = _saved = result;
      _pieces = _buildPieces(result);
      _cam = _startFor(result);
      _hint = _idle;
    });
  }

  /// Raio do toque: peça mais próxima.
  void _tap(Offset p, Size size) {
    final f = _focal(size);
    final a = (p.dx - size.width / 2) / f;
    final dy = (size.height / 2 - p.dy) / f;
    final s = math.sin(_cam.yaw);
    final c = math.cos(_cam.yaw);
    final dx = c * a + s;
    final dz = s * a - c;
    final x = _dims.width / 2;
    final z = _dims.length / 2;

    var best = double.infinity;
    int? index;
    void plane(double d, double origin, double pos, int i) {
      if (d == 0) return;
      final t = (pos - origin) / d;
      if (t > 0 && t < best) {
        best = t;
        index = i;
      }
    }

    plane(dz, _cam.z, -z, 0);
    plane(dx, _cam.x, x, 1);
    plane(dz, _cam.z, z, 2);
    plane(dx, _cam.x, -x, 3);
    plane(dy, _eye, 0, 4);
    plane(dy, _eye, _dims.height, 5);

    final hit = index;
    if (hit == null) return;
    final name = _pieces[hit].name;
    if (best * math.sqrt(dx * dx + dz * dz) > _reach) {
      setState(() => _hint = 'Chegue mais perto: ${name.toLowerCase()}.');
      return;
    }
    _openMemory(name);
  }

  Future<void> _openMemory(String name) async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _MemoryDialog(
        place: name,
        initial: _memories[name] ?? const ['', ''],
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (result.every((e) => e.isEmpty)) {
        _memories.remove(name);
        _hint = 'Esse lugar está sem memória.';
      } else {
        _memories[name] = result;
        _hint = 'Memória guardada em: ${name.toLowerCase()}.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Molde (protótipo)')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(_hint, textAlign: TextAlign.center),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size =
                      Size(constraints.maxWidth, constraints.maxHeight);
                  return GestureDetector(
                    key: const Key('room_view'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _tap(d.localPosition, size),
                    onPanUpdate: (d) =>
                        _move(-d.delta.dy * 0.007, 0, d.delta.dx * 0.006),
                    child: ClipRect(
                      child: CustomPaint(
                        size: size,
                        painter: _RoomPainter(_pieces, _cam),
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton(
                  onPressed: () => _move(0, -0.25),
                  child: const Text('◀ Passo'),
                ),
                TextButton(
                  onPressed: _editDims,
                  child: Text(_dims.label),
                ),
                TextButton(
                  onPressed: () => _move(0, 0.25),
                  child: const Text('Passo ▶'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MemoryDialog extends StatefulWidget {
  const _MemoryDialog({required this.place, required this.initial});

  final String place;
  final List<String> initial;

  @override
  State<_MemoryDialog> createState() => _MemoryDialogState();
}

class _MemoryDialogState extends State<_MemoryDialog> {
  late final TextEditingController _title =
      TextEditingController(text: widget.initial[0]);
  late final TextEditingController _text =
      TextEditingController(text: widget.initial[1]);

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.place),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Título'),
          ),
          TextField(
            controller: _text,
            maxLines: 4,
            decoration:
                const InputDecoration(labelText: 'O que lembrar aqui?'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            [_title.text.trim(), _text.text.trim()],
          ),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _DimsDialog extends StatefulWidget {
  const _DimsDialog({required this.initial});

  final _Dims initial;

  @override
  State<_DimsDialog> createState() => _DimsDialogState();
}

class _DimsDialogState extends State<_DimsDialog> {
  late _Dims _value = widget.initial;

  Widget _slider(String label, double value, double min, double max,
      double step, ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ${_fmt(value)} m'),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: ((max - min) / step).round(),
          onChanged: (v) => onChanged((v * 10).round() / 10),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Medidas'),
      scrollable: true,
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final e in _presets.entries)
                  ActionChip(
                    label: Text(e.key),
                    onPressed: () => setState(() => _value = e.value),
                  ),
              ],
            ),
            _slider('Largura', _value.width, 2, 20, 0.5, (v) {
              setState(
                  () => _value = _Dims(v, _value.length, _value.height));
            }),
            _slider('Comprimento', _value.length, 2, 20, 0.5, (v) {
              setState(() => _value = _Dims(_value.width, v, _value.height));
            }),
            _slider('Altura', _value.height, 2, 6, 0.1, (v) {
              setState(() => _value = _Dims(_value.width, _value.length, v));
            }),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _value),
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.pieces, this.cam);

  final List<_Piece> pieces;
  final _Camera cam;

  /// Mundo -> câmera (x: direita, y: cima, z: frente).
  _V _view(_V p) {
    final dx = p.x - cam.x;
    final dz = p.z - cam.z;
    final s = math.sin(cam.yaw);
    final c = math.cos(cam.yaw);
    return _V(dx * c + dz * s, p.y - _eye, dx * s - dz * c);
  }

  /// Ponto onde o segmento cruza o plano de corte.
  _V _cut(_V a, _V b) {
    final t = (_near - a.z) / (b.z - a.z);
    return _V(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, _near);
  }

  Offset _project(_V p, Size size, double f) =>
      Offset(size.width / 2 + p.x / p.z * f, size.height / 2 - p.y / p.z * f);

  void _fill(Canvas canvas, Size size, double f, List<_V> world, Paint paint) {
    final pts = world.map(_view).toList();
    final clipped = <_V>[];
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % pts.length];
      if (a.z >= _near) clipped.add(a);
      if ((a.z >= _near) != (b.z >= _near)) clipped.add(_cut(a, b));
    }
    if (clipped.length < 3) return;
    canvas.drawPath(
      Path()
        ..addPolygon([for (final p in clipped) _project(p, size, f)], true),
      paint,
    );
  }

  void _line(
      Canvas canvas, Size size, double f, _V from, _V to, Paint paint) {
    var a = _view(from);
    var b = _view(to);
    if (a.z < _near && b.z < _near) return;
    if (a.z < _near) a = _cut(a, b);
    if (b.z < _near) b = _cut(b, a);
    canvas.drawLine(_project(a, size, f), _project(b, size, f), paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final f = _focal(size);
    for (final p in pieces) {
      _fill(
        canvas,
        size,
        f,
        [p.at(0, 0), p.at(p.w, 0), p.at(p.w, p.h), p.at(0, p.h)],
        Paint()..color = p.color,
      );
      // Malha de 1 m, como numa planta, para dar noção de escala.
      final grid = Paint()
        ..color = Color.lerp(p.color, Colors.black, 0.18)!
        ..strokeWidth = 1;
      final edge = Paint()
        ..color = Color.lerp(p.color, Colors.black, 0.4)!
        ..strokeWidth = 2;
      for (var u = 1; u < p.w; u++) {
        _line(canvas, size, f, p.at(u.toDouble(), 0),
            p.at(u.toDouble(), p.h), grid);
      }
      for (var v = 1; v < p.h; v++) {
        _line(canvas, size, f, p.at(0, v.toDouble()),
            p.at(p.w, v.toDouble()), grid);
      }
      _line(canvas, size, f, p.at(0, 0), p.at(p.w, 0), edge);
      _line(canvas, size, f, p.at(p.w, 0), p.at(p.w, p.h), edge);
      _line(canvas, size, f, p.at(p.w, p.h), p.at(0, p.h), edge);
      _line(canvas, size, f, p.at(0, p.h), p.at(0, 0), edge);
    }
  }

  @override
  bool shouldRepaint(covariant _RoomPainter oldDelegate) =>
      oldDelegate.cam != cam || oldDelegate.pieces != pieces;
}
