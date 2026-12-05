import 'package:material_ui/material_ui.dart';

/// Overlay de guias de perspectiva para o Modo Construtor.
///
/// Modos: 0 (desligado), 1 (sala), 2 (rua), 3 (aérea).
/// VPs arrastáveis. Vivem apenas em memória (D6 do Ciclo 02).
class PerspectiveGuidesOverlay extends StatefulWidget {
  const PerspectiveGuidesOverlay({
    super.key,
    required this.mode,
    this.color = Colors.cyanAccent,
    this.secondaryColor = Colors.pinkAccent,
  });

  /// 0 = desligado, 1 = 1 ponto, 2 = 2 pontos, 3 = 3 pontos.
  final int mode;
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
    _vps = _defaultVpsFor(widget.mode);
  }

  @override
  void didUpdateWidget(covariant PerspectiveGuidesOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      _vps = _defaultVpsFor(widget.mode);
    }
  }

  static List<Offset> _defaultVpsFor(int mode) {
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

  Color _vpColorFor(int index) {
    if (_vps.length == 1) return widget.color;
    return index.isEven ? widget.color : widget.secondaryColor;
  }

  void _dragVp(int index, DragUpdateDetails details, Size size) {
    if (index < 0 || index >= _vps.length) return;
    if (size.width <= 0 || size.height <= 0) return;
    final newDx =
        (_vps[index].dx + details.delta.dx / size.width).clamp(0.0, 1.0);
    final newDy =
        (_vps[index].dy + details.delta.dy / size.height).clamp(0.0, 1.0);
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

    // Radiais para as bordas
    const nRadials = 8;
    for (var i = 0; i <= nRadials; i++) {
      final t = i / nRadials;
      canvas.drawLine(vp, Offset(size.width * t, 0), thin);
      canvas.drawLine(vp, Offset(size.width * t, size.height), thin);
      canvas.drawLine(vp, Offset(0, size.height * t), thin);
      canvas.drawLine(vp, Offset(size.width, size.height * t), thin);
    }

    // Progressão de profundidade (piso, teto, paredes)
    const depths = [0.20, 0.40, 0.60, 0.78, 0.92];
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
    const backD = 0.20;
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
      ..color = secondaryColor.withValues(alpha: 0.30)
      ..strokeWidth = 1.0;
    final horizon = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 2.0;

    final horizonY = (leftVp.dy + rightVp.dy) / 2;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), horizon);

    // Radiais dos dois VPs para as duas bordas laterais
    const nRadials = 6;
    for (var i = 0; i <= nRadials; i++) {
      final y = size.height * i / nRadials;
      for (final x in [0.0, size.width]) {
        canvas.drawLine(leftVp, Offset(x, y), primary);
        canvas.drawLine(rightVp, Offset(x, y), secondary);
      }
    }

    // Fachadas verticais
    const depths = [0.20, 0.40, 0.60, 0.78, 0.92];
    for (final d in depths) {
      final xL = size.width * 0.5 - size.width * 0.5 * d;
      canvas.drawLine(Offset(xL, 0), Offset(xL, size.height), primary);
      final xR = size.width * 0.5 + size.width * 0.5 * d;
      canvas.drawLine(Offset(xR, 0), Offset(xR, size.height), secondary);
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
      ..color = secondaryColor.withValues(alpha: 0.30)
      ..strokeWidth = 1.0;
    final vert = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..strokeWidth = 1.0;
    final horizon = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 2.0;

    final horizonY = (leftVp.dy + rightVp.dy) / 2;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), horizon);

    // Radiais dos dois VPs do horizonte
    const nRadials = 6;
    for (var i = 0; i <= nRadials; i++) {
      final y = size.height * i / nRadials;
      for (final x in [0.0, size.width]) {
        canvas.drawLine(leftVp, Offset(x, y), primary);
        canvas.drawLine(rightVp, Offset(x, y), secondary);
      }
    }

    // Verticais convergindo para o terceiro VP
    const nVerticals = 8;
    for (var i = 0; i <= nVerticals; i++) {
      final t = i / nVerticals;
      final x = size.width * t;
      canvas.drawLine(Offset(x, 0), vertVp, vert);
    }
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
