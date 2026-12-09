import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:ske/theme/isekai_theme.dart';

/// VPs padrão para um modo de guias de perspectiva.
///
/// Modos: 0 (desligado), 1 (sala), 2 (rua), 3 (aérea).
List<Offset> defaultPerspectiveVps(int mode) {
  switch (mode) {
    case 1:
      return const <Offset>[Offset(0.5, 0.5)];
    case 2:
      return const <Offset>[Offset(0.15, 0.5), Offset(0.85, 0.5)];
    case 3:
      return const <Offset>[
        Offset(0.15, 0.2),
        Offset(0.85, 0.2),
        Offset(0.5, 0.95),
      ];
    default:
      return const <Offset>[];
  }
}

/// Overlay de guias de perspectiva para o Modo Construtor.
///
/// Modos: 0 (desligado), 1 (sala), 2 (rua), 3 (aérea).
/// VPs arrastáveis; o pai recebe os pontos ao terminar o arraste ou trocar
/// o modo e decide se persiste.
class PerspectiveGuidesOverlay extends StatefulWidget {
  const PerspectiveGuidesOverlay({
    super.key,
    required this.mode,
    this.initialVps = const <Offset>[],
    this.onChanged,
    this.color = IsekaiColors.gold,
    this.secondaryColor = IsekaiColors.goldSoft,
  });

  /// 0 = desligado, 1 = 1 ponto, 2 = 2 pontos, 3 = 3 pontos.
  final int mode;

  /// Pontos normalizados 0..1. Vazio = usar os padrões do modo.
  final List<Offset> initialVps;

  /// Chamado ao terminar um arraste e ao trocar o modo.
  final void Function(int mode, List<Offset> vps)? onChanged;
  final Color color;
  final Color secondaryColor;

  @override
  State<PerspectiveGuidesOverlay> createState() =>
      _PerspectiveGuidesOverlayState();
}

class _PerspectiveGuidesOverlayState extends State<PerspectiveGuidesOverlay> {
  List<Offset> _vps = const <Offset>[];

  @override
  void initState() {
    super.initState();
    _vps = _resolveInitial(widget.mode, widget.initialVps);
  }

  @override
  void didUpdateWidget(covariant PerspectiveGuidesOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      _vps = _resolveInitial(widget.mode, widget.initialVps);
      _scheduleNotify(widget.mode);
    }
  }

  static List<Offset> _resolveInitial(int mode, List<Offset> initial) {
    final defaults = defaultPerspectiveVps(mode);
    if (initial.length == defaults.length && initial.isNotEmpty) {
      return List<Offset>.of(initial);
    }
    return defaults;
  }

  void _scheduleNotify(int mode) {
    final vps = List<Offset>.of(_vps);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onChanged?.call(mode, vps);
    });
  }

  Color _vpColorFor(int index) {
    if (_vps.length == 1) return widget.color;
    return index.isEven ? widget.color : widget.secondaryColor;
  }

  void _dragVp(int index, DragUpdateDetails details, Size size) {
    if (index < 0 || index >= _vps.length) return;
    if (size.width <= 0 || size.height <= 0) return;
    final newDx = (_vps[index].dx + details.delta.dx / size.width).clamp(
      0.0,
      1.0,
    );
    final newDy = (_vps[index].dy + details.delta.dy / size.height).clamp(
      0.0,
      1.0,
    );
    setState(() {
      final next = List<Offset>.from(_vps);
      next[index] = Offset(newDx, newDy);
      // Os dois VPs do horizonte compartilham a mesma altura.
      if (next.length >= 2 && index < 2) {
        final other = 1 - index;
        next[other] = Offset(next[other].dx, newDy);
      }
      _vps = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == 0 || _vps.isEmpty) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _PerspectivePainter(
                    vps: _vps,
                    color: widget.color,
                    secondaryColor: widget.secondaryColor,
                  ),
                ),
              ),
            ),
            for (var i = 0; i < _vps.length; i++)
              Positioned(
                left: _vps[i].dx * size.width - 16,
                top: _vps[i].dy * size.height - 16,
                child: GestureDetector(
                  key: Key('vp_$i'),
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => _dragVp(i, d, size),
                  onPanEnd: (_) => widget.onChanged?.call(
                    widget.mode,
                    List<Offset>.of(_vps),
                  ),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _vpColorFor(i).withValues(alpha: 0.35),
                      border: Border.all(color: _vpColorFor(i), width: 2),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PerspectivePainter extends CustomPainter {
  _PerspectivePainter({
    required this.vps,
    required this.color,
    required this.secondaryColor,
  });

  final List<Offset> vps;
  final Color color;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (vps.isEmpty) return;
    if (vps.length == 1) {
      _paint1pt(canvas, size);
    } else if (vps.length == 2) {
      _paint2pt(canvas, size);
    } else {
      _paint3pt(canvas, size);
    }
  }

  // ── Modo 1: Sala (perspectiva de 1 ponto) ──
  void _paint1pt(Canvas canvas, Size size) {
    final vp = Offset(vps[0].dx * size.width, vps[0].dy * size.height);
    final thin = Paint()
      ..color = color.withValues(alpha: 0.30)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final thick = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Radiais: da parede de fundo até as bordas. A parede é a tela reduzida
    // em torno do VP, então cada raio a cruza exatamente em backD.
    const backD = 0.20;
    const nRadials = 8;
    for (var i = 0; i <= nRadials; i++) {
      final t = i / nRadials;
      for (final end in [
        Offset(size.width * t, 0),
        Offset(size.width * t, size.height),
        Offset(0, size.height * t),
        Offset(size.width, size.height * t),
      ]) {
        canvas.drawLine(Offset.lerp(vp, end, backD)!, end, thin);
      }
    }

    // Profundidade em passos iguais (d = 1/z): espaços diminuem ao fundo.
    const depths = [0.25, 0.333, 0.50];
    for (final d in depths) {
      canvas.drawRect(
        Rect.fromLTRB(
          vp.dx * (1 - d),
          vp.dy * (1 - d),
          vp.dx + (size.width - vp.dx) * d,
          vp.dy + (size.height - vp.dy) * d,
        ),
        thin,
      );
    }

    // Contorno da parede de fundo (destacada)
    final back = Rect.fromLTRB(
      vp.dx - vp.dx * backD,
      vp.dy - vp.dy * backD,
      vp.dx + (size.width - vp.dx) * backD,
      vp.dy + (size.height - vp.dy) * backD,
    );
    canvas.drawRect(back, thick);
  }

  // ── Modo 2: Rua (perspectiva de 2 pontos) ──
  void _paint2pt(Canvas canvas, Size size) {
    final leftVp = Offset(vps[0].dx * size.width, vps[0].dy * size.height);
    final rightVp = Offset(vps[1].dx * size.width, vps[1].dy * size.height);

    final primary = Paint()
      ..color = color.withValues(alpha: 0.30)
      ..strokeWidth = 1.0;
    final secondary = Paint()
      ..color = secondaryColor.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    final horizon = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 2.0;

    final horizonY = (leftVp.dy + rightVp.dy) / 2;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), horizon);

    // Raios em ângulos iguais a partir de cada VP
    _drawFan(canvas, size, leftVp, primary);
    _drawFan(canvas, size, rightVp, secondary);

    // Verticais: poucas e com espaçamento uniforme
    final vertLeft = Paint()
      ..color = color.withValues(alpha: 0.20)
      ..strokeWidth = 1.0;
    final vertRight = Paint()
      ..color = secondaryColor.withValues(alpha: 0.30)
      ..strokeWidth = 1.0;
    const nVerticals = 6;
    for (var i = 1; i < nVerticals; i++) {
      final x = size.width * i / nVerticals;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        i <= nVerticals / 2 ? vertLeft : vertRight,
      );
    }
  }

  // ── Modo 3: Aérea (perspectiva de 3 pontos) ──
  void _paint3pt(Canvas canvas, Size size) {
    final leftVp = Offset(vps[0].dx * size.width, vps[0].dy * size.height);
    final rightVp = Offset(vps[1].dx * size.width, vps[1].dy * size.height);
    final vertVp = Offset(vps[2].dx * size.width, vps[2].dy * size.height);

    final primary = Paint()
      ..color = color.withValues(alpha: 0.30)
      ..strokeWidth = 1.0;
    final secondary = Paint()
      ..color = secondaryColor.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    final vert = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..strokeWidth = 1.0;
    final horizon = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 2.0;

    final horizonY = (leftVp.dy + rightVp.dy) / 2;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), horizon);

    // Raios em ângulos iguais a partir de cada VP do horizonte
    _drawFan(canvas, size, leftVp, primary);
    _drawFan(canvas, size, rightVp, secondary);

    // Verticais convergindo para o terceiro VP
    const nVerticals = 8;
    for (var i = 0; i <= nVerticals; i++) {
      final t = i / nVerticals;
      final x = size.width * t;
      canvas.drawLine(Offset(x, 0), vertVp, vert);
    }
  }

  /// Linhas através do VP a cada 15°, recortadas na área da cena.
  /// O ângulo 0 é omitido porque coincide com o horizonte.
  void _drawFan(Canvas canvas, Size size, Offset vp, Paint paint) {
    final reach = size.width + size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var deg = 15; deg < 180; deg += 15) {
      final angle = deg * math.pi / 180;
      final dir = Offset(math.cos(angle), math.sin(angle)) * reach;
      canvas.drawLine(vp - dir, vp + dir, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PerspectivePainter oldDelegate) {
    if (oldDelegate.color != color) return true;
    if (oldDelegate.secondaryColor != secondaryColor) return true;
    if (oldDelegate.vps.length != vps.length) return true;
    for (var i = 0; i < vps.length; i++) {
      if (oldDelegate.vps[i] != vps[i]) return true;
    }
    return false;
  }
}
