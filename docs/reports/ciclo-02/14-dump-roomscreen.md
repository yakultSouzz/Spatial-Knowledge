# 14 — Dump do RoomScreen (preparar persistência)

- **Data/Hora (UTC):** 2026-12-07
- **Objetivo:** dump integral do `RoomScreen` atual para planejar integração com o banco (schema v6). Nenhum código-fonte alterado.
- **Arquivo:** `lib/screens/room_screen.dart` — 823 linhas.

## 1. lib/screens/room_screen.dart

```dart
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Molde de ambiente em primeira pessoa, com medidas ajustáveis.
/// Cada peça começa vazia, com uma cor. Tocar de perto abre a memória dela.
/// Medidas e memórias vivem só enquanto o app está aberto.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});

  /// Limpa o que fica guardado enquanto o app está aberto (usado nos testes).
  static void resetSession() => _RoomScreenState.reset();

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

const double _eye = 1.5;
const double _near = 0.05;
const double _reach = 1.8;
const double _margin = 0.4;
const double _colHalf = 0.2;
const double _colGap = 0.2;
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

/// Coluna quadrada de 40 cm, do chão ao teto.
class _Column {
  const _Column(this.id, this.x, this.z);
  final int id;
  final double x;
  final double z;

  String get name => 'Coluna $id';

  /// Verdadeiro se quem anda não pode ficar neste ponto.
  bool blocks(double px, double pz) =>
      (px - x).abs() < _colHalf + _colGap &&
      (pz - z).abs() < _colHalf + _colGap;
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
  static List<_Column> _savedColumns = const [];
  static int _nextId = 1;

  static void reset() {
    _memories.clear();
    _saved = const _Dims(3, 3, 2.7);
    _savedColumns = const [];
    _nextId = 1;
  }

  _Dims _dims = _saved;
  late List<_Piece> _pieces = _buildPieces(_dims);
  late _Camera _cam = _freeStart(_dims);
  String _hint = _idle;
  List<_Column> _columns = _savedColumns;
  bool _plan = false;
  int? _selected;
  int? _dragging;

  bool _blocked(double x, double z) => _columns.any((c) => c.blocks(x, z));

  void _move(double forward, double side, [double turn = 0]) {
    setState(() {
      _hint = _idle;
      final yaw = _cam.yaw + turn;
      final s = math.sin(yaw);
      final c = math.cos(yaw);
      final limX = _dims.width / 2 - _margin;
      final limZ = _dims.length / 2 - _margin;
      var nx = (_cam.x + s * forward + c * side).clamp(-limX, limX);
      var nz = (_cam.z - c * forward + s * side).clamp(-limZ, limZ);
      // Contra uma coluna, tenta deslizar por um dos eixos.
      if (_blocked(nx, nz)) {
        if (!_blocked(nx, _cam.z)) {
          nz = _cam.z;
        } else if (!_blocked(_cam.x, nz)) {
          nx = _cam.x;
        } else {
          nx = _cam.x;
          nz = _cam.z;
        }
      }
      _cam = _Camera(nx, nz, yaw);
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
      final limX = result.width / 2 - _colHalf;
      final limZ = result.length / 2 - _colHalf;
      _columns = _savedColumns = [
        for (final c in _columns)
          _Column(c.id, c.x.clamp(-limX, limX), c.z.clamp(-limZ, limZ)),
      ];
      _cam = _freeStart(result);
      _hint = _idle;
    });
  }

  /// Posição inicial que não esteja dentro de uma coluna.
  _Camera _freeStart(_Dims d) {
    final start = _startFor(d);
    final limX = d.width / 2 - _margin;
    final limZ = d.length / 2 - _margin;
    for (var z = start.z; z >= -limZ; z -= 0.2) {
      for (var x = 0.0; x <= limX; x += 0.2) {
        if (!_blocked(x, z)) return _Camera(x, z, 0);
        if (!_blocked(-x, z)) return _Camera(-x, z, 0);
      }
    }
    return start;
  }

  // ── Planta vista de cima ──

  double _planScale(Size size) => math.min(
        (size.width - 32) / _dims.width,
        (size.height - 32) / _dims.length,
      );

  Offset _toWorld(Offset p, Size size) =>
      (p - size.center(Offset.zero)) / _planScale(size);

  _Column? _columnAt(Offset p, Size size) {
    final w = _toWorld(p, size);
    // folga para o dedo
    final reach = math.max(_colHalf, 22 / _planScale(size));
    for (final c in _columns) {
      if ((w.dx - c.x).abs() <= reach && (w.dy - c.z).abs() <= reach) {
        return c;
      }
    }
    return null;
  }

  /// Ajusta à grade de 25 cm e devolve null se o lugar estiver ocupado.
  Offset? _spot(Offset world, [int? ignore]) {
    final limX = _dims.width / 2 - _colHalf;
    final limZ = _dims.length / 2 - _colHalf;
    final x = ((world.dx * 4).round() / 4).clamp(-limX, limX);
    final z = ((world.dy * 4).round() / 4).clamp(-limZ, limZ);
    final onViewer = _Column(0, x, z).blocks(_cam.x, _cam.z);
    final onColumn = _columns.any((c) =>
        c.id != ignore &&
        (c.x - x).abs() < _colHalf * 2 &&
        (c.z - z).abs() < _colHalf * 2);
    return onViewer || onColumn ? null : Offset(x, z);
  }

  void _planTap(Offset p, Size size) {
    final hit = _columnAt(p, size);
    setState(() {
      if (hit != null) {
        _selected = hit.id;
        _hint = '${hit.name} selecionada. Arraste para mover.';
        return;
      }
      final spot = _spot(_toWorld(p, size));
      if (spot == null) {
        _hint = 'Aí não cabe: há outra coluna ou você está nesse lugar.';
        return;
      }
      final column = _Column(_nextId++, spot.dx, spot.dy);
      _columns = _savedColumns = [..._columns, column];
      _selected = column.id;
      _hint = '${column.name} criada.';
    });
  }

  void _planDrag(Offset p, Size size) {
    final id = _dragging;
    if (id == null) return;
    final spot = _spot(_toWorld(p, size), id);
    if (spot == null) return;
    setState(() {
      _selected = id;
      _columns = _savedColumns = [
        for (final c in _columns)
          c.id == id ? _Column(id, spot.dx, spot.dy) : c,
      ];
    });
  }

  void _removeSelected() {
    final id = _selected;
    if (id == null) return;
    setState(() {
      _memories.remove('Coluna $id');
      _columns = _savedColumns = [
        for (final c in _columns)
          if (c.id != id) c,
      ];
      _selected = null;
      _hint = 'Coluna $id removida.';
    });
  }

  void _togglePlan() {
    setState(() {
      _plan = !_plan;
      _selected = null;
      _dragging = null;
      _hint = _plan ? 'Toque para criar uma coluna. Arraste para mover.' : _idle;
    });
  }

  /// Raio do toque: peça ou coluna mais próxima.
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
    String? name = hit == null ? null : _pieces[hit].name;

    for (final col in _columns) {
      var enter = double.negativeInfinity;
      var exit = double.infinity;
      var miss = false;
      void slab(double d, double origin, double center) {
        if (d == 0) {
          if ((origin - center).abs() > _colHalf) miss = true;
          return;
        }
        final a = (center - _colHalf - origin) / d;
        final b = (center + _colHalf - origin) / d;
        enter = math.max(enter, math.min(a, b));
        exit = math.min(exit, math.max(a, b));
      }

      slab(dx, _cam.x, col.x);
      slab(dz, _cam.z, col.z);
      if (miss || enter > exit || enter <= 0 || enter >= best) continue;
      final height = _eye + dy * enter;
      if (height < 0 || height > _dims.height) continue;
      best = enter;
      name = col.name;
    }

    final target = name;
    if (target == null) return;
    if (best * math.sqrt(dx * dx + dz * dz) > _reach) {
      setState(() => _hint = 'Chegue mais perto: ${target.toLowerCase()}.');
      return;
    }
    _openMemory(target);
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
      appBar: AppBar(
        title: const Text('Molde'),
        actions: [
          TextButton.icon(
            onPressed: _togglePlan,
            icon: Icon(_plan ? Icons.directions_walk : Icons.map),
            label: Text(_plan ? 'Andar' : 'Planta'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Altura fixa para a cena não pular quando o texto muda.
            SizedBox(
              height: 56,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    _hint,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size =
                      Size(constraints.maxWidth, constraints.maxHeight);
                  if (_plan) {
                    return GestureDetector(
                      key: const Key('plan_view'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => _planTap(d.localPosition, size),
                      onPanDown: (d) =>
                          _dragging = _columnAt(d.localPosition, size)?.id,
                      onPanUpdate: (d) => _planDrag(d.localPosition, size),
                      child: CustomPaint(
                        size: size,
                        painter:
                            _PlanPainter(_dims, _columns, _cam, _selected),
                      ),
                    );
                  }
                  return GestureDetector(
                    key: const Key('room_view'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _tap(d.localPosition, size),
                    onPanUpdate: (d) =>
                        _move(-d.delta.dy * 0.007, 0, d.delta.dx * 0.006),
                    child: ClipRect(
                      child: CustomPaint(
                        size: size,
                        painter: _RoomPainter(_pieces, _columns, _dims.height, _cam),
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (!_plan)
                  TextButton(
                    onPressed: () => _move(0, -0.25),
                    child: const Text('◀ Passo'),
                  ),
                TextButton(
                  onPressed: _editDims,
                  child: Text(_dims.label),
                ),
                if (!_plan)
                  TextButton(
                    onPressed: () => _move(0, 0.25),
                    child: const Text('Passo ▶'),
                  ),
                if (_plan)
                  TextButton(
                    onPressed: _selected == null ? null : _removeSelected,
                    child: const Text('Remover coluna'),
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
  _RoomPainter(this.pieces, this.columns, this.height, this.cam);

  final List<_Piece> pieces;
  final List<_Column> columns;
  final double height;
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

  void _piece(Canvas canvas, Size size, double f, _Piece p) {
    _fill(
      canvas,
      size,
      f,
      [p.at(0, 0), p.at(p.w, 0), p.at(p.w, p.h), p.at(0, p.h)],
      Paint()..color = p.color,
    );
    // Malha: linhas fortes a cada 1 m e finas a cada 50 cm.
    final minor = Paint()
      ..color = Color.lerp(p.color, Colors.black, 0.18)!
      ..strokeWidth = 1;
    final major = Paint()
      ..color = Color.lerp(p.color, Colors.black, 0.32)!
      ..strokeWidth = 1.5;
    final edge = Paint()
      ..color = Color.lerp(p.color, Colors.black, 0.5)!
      ..strokeWidth = 2;
    for (var i = 1; i * 0.5 < p.w; i++) {
      _line(canvas, size, f, p.at(i * 0.5, 0), p.at(i * 0.5, p.h),
          i.isEven ? major : minor);
    }
    for (var i = 1; i * 0.5 < p.h; i++) {
      _line(canvas, size, f, p.at(0, i * 0.5), p.at(p.w, i * 0.5),
          i.isEven ? major : minor);
    }
    _line(canvas, size, f, p.at(0, 0), p.at(p.w, 0), edge);
    _line(canvas, size, f, p.at(p.w, 0), p.at(p.w, p.h), edge);
    _line(canvas, size, f, p.at(p.w, p.h), p.at(0, p.h), edge);
    _line(canvas, size, f, p.at(0, p.h), p.at(0, 0), edge);
  }

  /// Só as faces da coluna voltadas para quem olha.
  List<_Piece> _faces(_Column c) {
    const up = _V(0, 1, 0);
    const side = _colHalf * 2;
    const light = Color(0xFFB9C4CC);
    const dark = Color(0xFF96A3AD);
    final x0 = c.x - _colHalf;
    final x1 = c.x + _colHalf;
    final z0 = c.z - _colHalf;
    final z1 = c.z + _colHalf;
    return [
      if (cam.z < z0)
        _Piece(c.name, light, _V(x0, 0, z0), const _V(1, 0, 0), up, side,
            height),
      if (cam.z > z1)
        _Piece(c.name, light, _V(x1, 0, z1), const _V(-1, 0, 0), up, side,
            height),
      if (cam.x < x0)
        _Piece(
            c.name, dark, _V(x0, 0, z1), const _V(0, 0, -1), up, side, height),
      if (cam.x > x1)
        _Piece(
            c.name, dark, _V(x1, 0, z0), const _V(0, 0, 1), up, side, height),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final f = _focal(size);
    for (final p in pieces) {
      _piece(canvas, size, f, p);
    }
    // Colunas: da mais longe para a mais perto.
    double dist(_Column c) =>
        (c.x - cam.x) * (c.x - cam.x) + (c.z - cam.z) * (c.z - cam.z);
    final ordered = [...columns]..sort((a, b) => dist(b).compareTo(dist(a)));
    for (final c in ordered) {
      for (final face in _faces(c)) {
        _piece(canvas, size, f, face);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoomPainter oldDelegate) =>
      oldDelegate.cam != cam ||
      oldDelegate.pieces != pieces ||
      oldDelegate.columns != columns;
}

/// Planta: a parede da frente fica no topo.
class _PlanPainter extends CustomPainter {
  _PlanPainter(this.dims, this.columns, this.cam, this.selected);

  final _Dims dims;
  final List<_Column> columns;
  final _Camera cam;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      (size.width - 32) / dims.width,
      (size.height - 32) / dims.length,
    );
    if (scale <= 0) return;
    final center = size.center(Offset.zero);
    Offset at(double x, double z) => center + Offset(x, z) * scale;
    final x = dims.width / 2;
    final z = dims.length / 2;

    final room = Rect.fromPoints(at(-x, -z), at(x, z));
    canvas.drawRect(room, Paint()..color = const Color(0xFFD9D5CA));
    final grid = Paint()
      ..color = const Color(0xFFA9A49A)
      ..strokeWidth = 1;
    for (var i = 1; i < dims.width; i++) {
      canvas.drawLine(at(-x + i, -z), at(-x + i, z), grid);
    }
    for (var i = 1; i < dims.length; i++) {
      canvas.drawLine(at(-x, -z + i), at(x, -z + i), grid);
    }
    canvas.drawRect(
      room,
      Paint()
        ..color = const Color(0xFF4A3528)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    for (final c in columns) {
      canvas.drawRect(
        Rect.fromPoints(
          at(c.x - _colHalf, c.z - _colHalf),
          at(c.x + _colHalf, c.z + _colHalf),
        ),
        Paint()
          ..color = c.id == selected
              ? const Color(0xFFFFC107)
              : const Color(0xFF5D6D79),
      );
    }

    // Você: ponto e direção do olhar.
    final me = at(cam.x, cam.z);
    final look = Offset(math.sin(cam.yaw), -math.cos(cam.yaw));
    final paint = Paint()
      ..color = const Color(0xFFC4412F)
      ..strokeWidth = 3;
    canvas.drawCircle(me, 7, paint);
    canvas.drawLine(me, me + look * 22, paint);
  }

  @override
  bool shouldRepaint(covariant _PlanPainter oldDelegate) =>
      oldDelegate.dims != dims ||
      oldDelegate.columns != columns ||
      oldDelegate.cam != cam ||
      oldDelegate.selected != selected;
}
```

## 2. Localização do RoomScreen no app

```bash
$ grep -rn "RoomScreen\|room_screen" lib/ --include="*.dart" | grep -v "room_screen.dart:"
lib/screens/scene_list_screen.dart:9:import 'package:ske/screens/room_screen.dart';
lib/screens/scene_list_screen.dart:402:              MaterialPageRoute<void>(builder: (_) => const RoomScreen()),
```

## 3. Grep de estruturas

```bash
$ grep -nE "class |static |late |Future<|void |Offset |List<" lib/screens/room_screen.dart | head -80
8:class RoomScreen extends StatefulWidget {
12:  static void resetSession() => _RoomScreenState.reset();
26:class _V {
34:class _Dims {
54:class _Piece {
73:List<_Piece> _buildPieces(_Dims d) {
94:class _Column {
108:class _Camera {
122:class _RoomScreenState extends State<RoomScreen> {
123:  static final Map<String, List<String>> _memories = {};
124:  static _Dims _saved = const _Dims(3, 3, 2.7);
125:  static List<_Column> _savedColumns = const [];
126:  static int _nextId = 1;
128:  static void reset() {
136:  late List<_Piece> _pieces = _buildPieces(_dims);
137:  late _Camera _cam = _freeStart(_dims);
139:  List<_Column> _columns = _savedColumns;
146:  void _move(double forward, double side, [double turn = 0]) {
171:  Future<void> _editDims() async {
212:  Offset _toWorld(Offset p, Size size) =>
215:  _Column? _columnAt(Offset p, Size size) {
228:  Offset? _spot(Offset world, [int? ignore]) {
241:  void _planTap(Offset p, Size size) {
261:  void _planDrag(Offset p, Size size) {
275:  void _removeSelected() {
289:  void _togglePlan() {
299:  void _tap(Offset p, Size size) {
312:    void plane(double d, double origin, double pos, int i) {
335:      void slab(double d, double origin, double center) {
364:  Future<void> _openMemory(String name) async {
365:    final result = await showDialog<List<String>>(
482:class _MemoryDialog extends StatefulWidget {
486:  final List<String> initial;
492:class _MemoryDialogState extends State<_MemoryDialog> {
493:  late final TextEditingController _title =
495:  late final TextEditingController _text =
499:  void dispose() {
542:class _DimsDialog extends StatefulWidget {
551:class _DimsDialogState extends State<_DimsDialog> {
552:  late _Dims _value = widget.initial;
618:class _RoomPainter extends CustomPainter {
621:  final List<_Piece> pieces;
622:  final List<_Column> columns;
641:  Offset _project(_V p, Size size, double f) =>
644:  void _fill(Canvas canvas, Size size, double f, List<_V> world, Paint paint) {
661:  void _line(
671:  void _piece(Canvas canvas, Size size, double f, _Piece p) {
704:  List<_Piece> _faces(_Column c) {
730:  void paint(Canvas canvas, Size size) {
755:class _PlanPainter extends CustomPainter {
759:  final List<_Column> columns;
764:  void paint(Canvas canvas, Size size) {
771:  Offset at(double x, double z) => center + Offset(x, z) * scale;
```

## 4. Grep de memórias e colunas

```bash
$ grep -nE "_memories|_columns|_Column|_Dims|_Piece|_Thing|_Surface|_Part|_Plan|memory|column" lib/screens/room_screen.dart
34:class _Dims {
35:  const _Dims(this.width, this.length, this.height);
47:const Map<String, _Dims> _presets = {
48:  'Quarto': _Dims(3, 3, 2.7),
49:  'Garagem': _Dims(3, 6, 2.5),
50:  'Salão': _Dims(10, 15, 4),
54:class _Piece {
55:  const _Piece(
73:List<_Piece> _buildPieces(_Dims d) {
78:    _Piece('Parede da frente', const Color(0xFF9DB4A8), _V(-x, 0, -z),
80:    _Piece('Parede da direita', const Color(0xFFC4A08C), _V(x, 0, -z),
82:    _Piece('Parede de trás', const Color(0xFFA5A1BC), _V(x, 0, z),
84:    _Piece('Parede da esquerda', const Color(0xFFCDBB8C), _V(-x, 0, z),
86:    _Piece('Chão', const Color(0xFF8F6A4C), _V(-x, 0, z), const _V(1, 0, 0),
88:    _Piece('Teto', const Color(0xFFD9D5CA), _V(-x, d.height, -z),
94:class _Column {
95:  const _Column(this.id, this.x, this.z);
115:_Camera _startFor(_Dims d) => _Camera(0, d.length / 2 - _margin, 0);
123:  static final Map<String, List<String>> _memories = {};
124:  static _Dims _saved = const _Dims(3, 3, 2.7);
125:  static List<_Column> _savedColumns = const [];
129:    _memories.clear();
130:    _saved = const _Dims(3, 3, 2.7);
135:  _Dims _dims = _saved;
136:  late List<_Piece> _pieces = _buildPieces(_dims);
139:  List<_Column> _columns = _savedColumns;
144:  bool _blocked(double x, double z) => _columns.any((c) => c.blocks(x, z));
172:    final result = await showDialog<_Dims>(
174:      builder: (_) => _DimsDialog(initial: _dims),
182:      _columns = _savedColumns = [
183:        for (final c in _columns)
184:          _Column(c.id, c.x.clamp(-limX, limX), c.z.clamp(-limZ, limZ)),
192:  _Camera _freeStart(_Dims d) {
215:  _Column? _columnAt(Offset p, Size size) {
219:    for (final c in _columns) {
233:    final onViewer = _Column(0, x, z).blocks(_cam.x, _cam.z);
234:    final onColumn = _columns.any((c) =>
242:    final hit = _columnAt(p, size);
254:      final column = _Column(_nextId++, spot.dx, spot.dy);
255:      _columns = _savedColumns = [..._columns, column];
256:      _selected = column.id;
257:      _hint = '${column.name} criada.';
268:      _columns = _savedColumns = [
269:        for (final c in _columns)
270:          c.id == id ? _Column(id, spot.dx, spot.dy) : c,
279:      _memories.remove('Coluna $id');
280:      _columns = _savedColumns = [
281:        for (final c in _columns)
331:    for (final col in _columns) {
369:        initial: _memories[name] ?? const ['', ''],
375:        _memories.remove(name);
378:        _memories[name] = result;
426:                          _dragging = _columnAt(d.localPosition, size)?.id,
431:                            _PlanPainter(_dims, _columns, _cam, _selected),
444:                        painter: _RoomPainter(_pieces, _columns, _dims.height, _cam),
542:class _DimsDialog extends StatefulWidget {
543:  const _DimsDialog({required this.initial});
545:  final _Dims initial;
548:  State<_DimsDialog> createState() => _DimsDialogState();
551:class _DimsDialogState extends State<_DimsDialog> {
552:  late _Dims _value = widget.initial;
593:                  () => _value = _Dims(v, _value.length, _value.height));
596:              setState(() => _value = _Dims(_value.width, v, _value.height));
599:              setState(() => _value = _Dims(_value.width, _value.length, v));
619:  _RoomPainter(this.pieces, this.columns, this.height, this.cam);
621:  final List<_Piece> pieces;
622:  final List<_Column> columns;
671:  void _piece(Canvas canvas, Size size, double f, _Piece p) {
704:  List<_Piece> _faces(_Column c) {
715:        _Piece(c.name, light, _V(x0, 0, z0), const _V(1, 0, 0), up, side,
718:        _Piece(c.name, light, _V(x1, 0, z1), const _V(-1, 0, 0), up, side,
721:        _Piece(
724:        _Piece(
737:    double dist(_Column c) =>
739:    final ordered = [...columns]..sort((a, b) => dist(b).compareTo(dist(a)));
751:      oldDelegate.columns != columns;
755:class _PlanPainter extends CustomPainter {
756:  _PlanPainter(this.dims, this.columns, this.cam, this.selected);
758:  final _Dims dims;
759:  final List<_Column> columns;
794:    for (final c in columns) {
818:  bool shouldRepaint(covariant _PlanPainter oldDelegate) =>
820:      oldDelegate.columns != columns ||
```

## 5. Análise assistida

- **Q1.** 823 linhas.
- **Q2.** `_Dims` (width, length, height, em metros) vive num campo de instância `_Dims _dims = _saved;` (`_RoomScreenState`). `_saved` é `static _Dims` com default `const _Dims(3, 3, 2.7)`; há presets hardcoded (Quarto/Garagem/Salão). Tudo em memória, some ao fechar o app.
- **Q3.** As 6 superfícies são `_Piece` geradas por `_buildPieces(_Dims d)` — lista hardcoded de 6 (4 paredes, chão, teto), derivadas das dims (largura/comprimento/altura). Ordem fixa importa para o raycast em `_tap`.
- **Q4.** `_Column` = `{ int id; double x; double z; }` (coluna quadrada fixa de 40 cm, chão→teto). Armazenadas em `List<_Column> _columns`, espelhada em `static List<_Column> _savedColumns` (e `static int _nextId` para ids).
- **Q5.** `static final Map<String, List<String>> _memories = {}` em `_RoomScreenState` (linha 123). Chave = nome do lugar (`'Coluna $id'` ou nome da peça, ex. `'Parede da frente'`); valor = `List<String>` `[título, texto]`.
- **Q6.** Fluxo de criação: no modo Planta (`_plan`), `_planTap` → `_spot` ajusta à grade de 25 cm (recusa se ocupado/você ali) → `_Column(_nextId++, x, z)` adicionada a `_columns`/`_savedColumns`.
- **Q7.** Não há associação explícita de memória a coluna por id; a memória é indexada pelo **nome** `'Coluna $id'`. Em modo Andar, `_tap` faz raycast; se acertar a coluna e estiver perto (`_reach` 1.8 m), chama `_openMemory(col.name)`, que abre `_MemoryDialog` e grava/remove em `_memories[name]`. Ao remover a coluna, `_memories.remove('Coluna $id')`.
- **Q8.** Não há `initState` carregando dados. Estado inicial vem de seeds `static` em memória (`_saved`, `_savedColumns`, `_nextId`, `_memories`) + defaults hardcoded; `resetSession()`/`reset()` limpa (usado em testes).
- **Q9.** `RoomScreen` é `const RoomScreen({super.key})` — **não recebe `Scene`**. É aberto pelo `scene_list_screen.dart:402` via `MaterialPageRoute(builder: (_) => const RoomScreen())`, sem passar id/nome do ambiente.
- **Q10.** Não há botão "Salvar" nem auto-save. Alterações (dims, colunas, memórias) só atualizam o estado `static` em memória; a persistência é apenas de sessão.
