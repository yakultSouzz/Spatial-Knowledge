import 'package:material_ui/material_ui.dart';

/// Overlay de guias de perspectiva para o Modo Construtor.
///
/// Suporta 0 (desligado), 1, 2 ou 3 pontos de fuga. Os VPs são arrastáveis
/// e vivem apenas em memória (não persistem — decisão D6 do Ciclo 02).
class PerspectiveGuidesOverlay extends StatefulWidget {
  const PerspectiveGuidesOverlay({
    super.key,
    required this.mode,
    this.color = Colors.amber,
  });

  /// 0 = desligado, 1 = 1 ponto, 2 = 2 pontos, 3 = 3 pontos.
  final int mode;
  final Color color;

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
          Offset(0.15, 0.5),
          Offset(0.85, 0.5),
          Offset(0.5, 0.15),
        ];
      default:
        return const <Offset>[];
    }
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
                      color: widget.color.withValues(alpha: 0.35),
                      border: Border.all(color: widget.color, width: 2),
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
  _PerspectivePainter({required this.vps, required this.color});

  final List<Offset> vps;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (vps.isEmpty) return;

    final thin = Paint()
      ..color = color.withValues(alpha: 0.30)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final thick = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final corners = <Offset>[
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];

    for (final vp in vps) {
      final center = Offset(vp.dx * size.width, vp.dy * size.height);
      for (final corner in corners) {
        canvas.drawLine(center, corner, thin);
      }
    }

    if (vps.length >= 2) {
      final y = ((vps[0].dy + vps[1].dy) / 2) * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thick);
    }

    if (vps.length == 3) {
      final x = vps[2].dx * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), thick);
    }
  }

  @override
  bool shouldRepaint(covariant _PerspectivePainter oldDelegate) {
    if (oldDelegate.color != color) return true;
    if (oldDelegate.vps.length != vps.length) return true;
    for (var i = 0; i < vps.length; i++) {
      if (oldDelegate.vps[i] != vps[i]) return true;
    }
    return false;
  }
}
