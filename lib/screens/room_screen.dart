import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Protótipo: quarto de 3 x 3 m em primeira pessoa.
/// Arrastar anda e vira; tocar de perto abre a memória do lugar.
/// As memórias vivem só enquanto o app está aberto.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

const double _half = 1.5;
const double _height = 2.7;
const double _eye = 1.5;
const double _near = 0.05;
const double _reach = 1.8;

class _V {
  const _V(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

/// Retângulo colorido em coordenadas locais (metros).
class _Part {
  const _Part(this.u, this.v, this.w, this.h, this.color);
  final double u;
  final double v;
  final double w;
  final double h;
  final Color color;
}

class _Surface {
  const _Surface(this.name, this.origin, this.du, this.dv, this.parts);
  final String name;
  final _V origin;
  final _V du;
  final _V dv;
  final List<_Part> parts;

  _V at(double u, double v) => _V(
        origin.x + du.x * u + dv.x * v,
        origin.y + du.y * u + dv.y * v,
        origin.z + du.z * u + dv.z * v,
      );
}

/// Objeto "em pé" que sempre fica de frente para quem olha.
class _Thing {
  const _Thing(this.name, this.x, this.z, this.parts);
  final String name;
  final double x;
  final double z;
  final List<_Part> parts; // u é medido a partir do centro
}

class _Camera {
  const _Camera(this.x, this.z, this.yaw);
  final double x;
  final double z;
  final double yaw;
}

double _focal(Size s) =>
    math.max(0.88, (s.width / s.height) / math.tan(35 * math.pi / 180)) *
    s.height /
    2;

const _wood = Color(0xFF4A3528);
const _trim = Color(0xFFE9E2D3);

List<_Surface> _buildSurfaces() {
  const up = _V(0, 1, 0);
  const base = _Part(0, 0, 3, 0.14, _trim);
  return [
    const _Surface('Parede do quadro', _V(-_half, 0, -_half), _V(1, 0, 0), up, [
      _Part(0, 0, 3, _height, Color(0xFF7D9A8C)),
      base,
      _Part(0.95, 1.2, 1.1, 0.8, _wood),
      _Part(1.02, 1.55, 0.96, 0.38, Color(0xFFF0C36A)),
      _Part(1.02, 1.27, 0.96, 0.28, Color(0xFFC4603F)),
    ]),
    const _Surface('Parede da janela', _V(_half, 0, -_half), _V(0, 0, 1), up, [
      _Part(0, 0, 3, _height, Color(0xFFB8876B)),
      base,
      _Part(0.9, 0.9, 1.2, 1.15, _trim),
      _Part(0.96, 0.96, 0.51, 1.03, Color(0xFF8FC3E8)),
      _Part(1.53, 0.96, 0.51, 1.03, Color(0xFF8FC3E8)),
    ]),
    const _Surface('Parede da porta', _V(_half, 0, _half), _V(-1, 0, 0), up, [
      _Part(0, 0, 3, _height, Color(0xFF8A86A8)),
      base,
      _Part(1.05, 0, 0.9, 2.05, Color(0xFF5A3D2B)),
      _Part(1.78, 1.0, 0.09, 0.09, Color(0xFFE0B04A)),
    ]),
    const _Surface('Parede da estante', _V(-_half, 0, _half), _V(0, 0, -1), up, [
      _Part(0, 0, 3, _height, Color(0xFFC9B178)),
      base,
      _Part(0.55, 1.1, 1.9, 0.07, _wood),
      _Part(0.55, 1.65, 1.9, 0.07, _wood),
      _Part(0.7, 1.17, 0.13, 0.34, Color(0xFF8C3B3B)),
      _Part(0.87, 1.17, 0.13, 0.28, Color(0xFF2F5D73)),
      _Part(1.04, 1.17, 0.13, 0.36, Color(0xFF4D6B3C)),
      _Part(1.5, 1.72, 0.13, 0.33, Color(0xFF2F5D73)),
      _Part(1.67, 1.72, 0.13, 0.27, Color(0xFF8C3B3B)),
    ]),
    _Surface('Chão', const _V(-_half, 0, _half), const _V(1, 0, 0),
        const _V(0, 0, -1), [
      for (var i = 0; i < 8; i++)
        _Part(i * 0.375, 0, 0.36, 3,
            i.isEven ? const Color(0xFF996B46) : const Color(0xFF8A5F3D)),
    ]),
    const _Surface(
        'Teto', _V(-_half, _height, -_half), _V(1, 0, 0), _V(0, 0, 1), [
      _Part(0, 0, 3, 3, Color(0xFFD9D5CA)),
      _Part(1.2, 1.2, 0.6, 0.6, Color(0xFFFFF6CF)),
    ]),
  ];
}

const List<_Thing> _things = [
  _Thing('Planta', -1.0, -1.0, [
    _Part(-0.18, 0, 0.36, 0.34, Color(0xFFA8532F)),
    _Part(-0.03, 0.34, 0.06, 0.55, Color(0xFF3F7A45)),
    _Part(-0.28, 0.55, 0.26, 0.2, Color(0xFF3F7A45)),
    _Part(0.02, 0.68, 0.26, 0.2, Color(0xFF3F7A45)),
    _Part(-0.12, 0.88, 0.24, 0.24, Color(0xFF4D8C53)),
  ]),
  _Thing('Mesa', 0.8, -0.7, [
    _Part(-0.45, 0.56, 0.9, 0.09, Color(0xFF6B4328)),
    _Part(-0.39, 0, 0.08, 0.56, Color(0xFF55351F)),
    _Part(0.31, 0, 0.08, 0.56, Color(0xFF55351F)),
    _Part(-0.08, 0.65, 0.16, 0.12, Color(0xFF2F5D73)),
  ]),
];

class _RoomScreenState extends State<RoomScreen> {
  static final Map<String, List<String>> _memories = {};

  final List<_Surface> _surfaces = _buildSurfaces();
  _Camera _cam = const _Camera(0, 1.25, 0);
  String _hint = 'Arraste para andar. Chegue perto e toque em algo.';

  void _move(double forward, double side, [double turn = 0]) {
    setState(() {
      final yaw = _cam.yaw + turn;
      final s = math.sin(yaw);
      final c = math.cos(yaw);
      _cam = _Camera(
        (_cam.x + s * forward + c * side).clamp(-1.25, 1.25),
        (_cam.z - c * forward + s * side).clamp(-1.25, 1.25),
        yaw,
      );
    });
  }

  /// Raio do toque: nome do objeto ou superfície mais próxima.
  void _tap(Offset p, Size size) {
    final f = _focal(size);
    final a = (p.dx - size.width / 2) / f;
    final dy = (size.height / 2 - p.dy) / f;
    final s = math.sin(_cam.yaw);
    final c = math.cos(_cam.yaw);
    final dx = c * a + s;
    final dz = s * a - c;

    var best = double.infinity;
    String? name;
    void plane(double d, double origin, double pos, String n) {
      if (d == 0) return;
      final t = (pos - origin) / d;
      if (t > 0 && t < best) {
        best = t;
        name = n;
      }
    }

    // mesma ordem de _buildSurfaces
    plane(dz, _cam.z, -_half, _surfaces[0].name);
    plane(dx, _cam.x, _half, _surfaces[1].name);
    plane(dz, _cam.z, _half, _surfaces[2].name);
    plane(dx, _cam.x, -_half, _surfaces[3].name);
    plane(dy, _eye, 0, _surfaces[4].name);
    plane(dy, _eye, _height, _surfaces[5].name);

    for (final o in _things) {
      var nx = _cam.x - o.x;
      var nz = _cam.z - o.z;
      final n = math.sqrt(nx * nx + nz * nz);
      if (n == 0) continue;
      nx /= n;
      nz /= n;
      final den = dx * nx + dz * nz;
      if (den == 0) continue;
      final t = ((o.x - _cam.x) * nx + (o.z - _cam.z) * nz) / den;
      if (t <= 0 || t >= best) continue;
      final u =
          (_cam.x + dx * t - o.x) * nz - (_cam.z + dz * t - o.z) * nx;
      final v = _eye + dy * t;
      final hit = o.parts.any(
          (r) => u >= r.u && u <= r.u + r.w && v >= r.v && v <= r.v + r.h);
      if (hit) {
        best = t;
        name = o.name;
      }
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
      appBar: AppBar(title: const Text('Quarto (protótipo)')),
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
                        painter: _RoomPainter(_surfaces, _cam),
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

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.surfaces, this.cam);

  final List<_Surface> surfaces;
  final _Camera cam;

  /// Mundo -> câmera (x: direita, y: cima, z: frente).
  _V _view(_V p) {
    final dx = p.x - cam.x;
    final dz = p.z - cam.z;
    final s = math.sin(cam.yaw);
    final c = math.cos(cam.yaw);
    return _V(dx * c + dz * s, p.y - _eye, dx * s - dz * c);
  }

  void _polygon(Canvas canvas, Size size, List<_V> world, Color color) {
    final pts = world.map(_view).toList();
    // Corta o que está atrás de quem olha.
    final clipped = <_V>[];
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % pts.length];
      final aIn = a.z >= _near;
      final bIn = b.z >= _near;
      if (aIn) clipped.add(a);
      if (aIn != bIn) {
        final t = (_near - a.z) / (b.z - a.z);
        clipped.add(
            _V(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, _near));
      }
    }
    if (clipped.length < 3) return;
    final f = _focal(size);
    final path = Path()
      ..addPolygon([
        for (final p in clipped)
          Offset(size.width / 2 + p.x / p.z * f,
              size.height / 2 - p.y / p.z * f),
      ], true);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    for (final s in surfaces) {
      for (final r in s.parts) {
        _polygon(canvas, size, [
          s.at(r.u, r.v),
          s.at(r.u + r.w, r.v),
          s.at(r.u + r.w, r.v + r.h),
          s.at(r.u, r.v + r.h),
        ], r.color);
      }
    }
    // Objetos: do mais longe para o mais perto.
    double dist(_Thing o) =>
        (o.x - cam.x) * (o.x - cam.x) + (o.z - cam.z) * (o.z - cam.z);
    final ordered = [..._things]..sort((a, b) => dist(b).compareTo(dist(a)));
    for (final o in ordered) {
      final nx = cam.x - o.x;
      final nz = cam.z - o.z;
      final n = math.sqrt(nx * nx + nz * nz);
      if (n == 0) continue;
      final rx = nz / n;
      final rz = -nx / n;
      _V at(double u, double v) => _V(o.x + rx * u, v, o.z + rz * u);
      for (final r in o.parts) {
        _polygon(canvas, size, [
          at(r.u, r.v),
          at(r.u + r.w, r.v),
          at(r.u + r.w, r.v + r.h),
          at(r.u, r.v + r.h),
        ], r.color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoomPainter oldDelegate) =>
      oldDelegate.cam != cam;
}
