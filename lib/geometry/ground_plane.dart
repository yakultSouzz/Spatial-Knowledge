/// Geometria do plano de chão derivado das guias de perspectiva.
///
/// Coordenadas normalizadas 0..1 sobre a foto. Tudo abaixo do horizonte é
/// chão; a base da imagem (y = 1) é o ponto mais próximo do observador.
library;

/// Horizonte usado quando não há guias salvas.
const double defaultGroundHorizonY = 0.5;

/// Escala mínima do chão, para objetos distantes não desaparecerem.
const double defaultGroundMinScale = 0.15;

/// Horizonte derivado dos VPs salvos, com fallback para [defaultGroundHorizonY].
double horizonYFromGuides({
  required int mode,
  double? vp1Y,
  double? vp2Y,
  double? vp3Y,
}) {
  switch (mode) {
    case 1:
      return _validY(vp1Y) ?? defaultGroundHorizonY;
    case 2:
    case 3:
      final ys = <double>[
        if (_validY(vp1Y) != null) vp1Y!,
        if (_validY(vp2Y) != null) vp2Y!,
      ];
      if (ys.length >= 2) {
        return (ys[0] + ys[1]) / 2;
      }
      if (ys.length == 1) {
        return ys.first;
      }
      return defaultGroundHorizonY;
    default:
      return defaultGroundHorizonY;
  }
}

double? _validY(double? y) {
  if (y == null || !y.isFinite) {
    return null;
  }
  return y.clamp(0.0, 1.0).toDouble();
}

/// Resolve o horizonte final: usa [horizonY] salvo se existir; senão deriva.
double resolveGroundHorizonY({
  required int mode,
  double? horizonY,
  double? vp1Y,
  double? vp2Y,
  double? vp3Y,
}) {
  final saved = _validY(horizonY);
  if (saved != null) {
    return saved;
  }
  return horizonYFromGuides(
    mode: mode,
    vp1Y: vp1Y,
    vp2Y: vp2Y,
    vp3Y: vp3Y,
  );
}

/// Fator de escala de um ponto do chão em [y].
double? groundScale(
  double y,
  double horizonY, {
  double minScale = defaultGroundMinScale,
}) {
  if (!_isGround(y, horizonY)) {
    return null;
  }
  final h = horizonY.clamp(0.0, 1.0);
  final g = (y.clamp(0.0, 1.0) - h) / (1 - h);
  return g.clamp(minScale, 1.0).toDouble();
}

/// Profundidade relativa de um ponto do chão: `1 / (y - h)`.
double? groundDepth(double y, double horizonY) {
  if (!_isGround(y, horizonY)) {
    return null;
  }
  return 1 / (y - horizonY);
}

/// Inversa de [groundDepth]: altura `y` para uma profundidade relativa.
double? groundYFromDepth(double depth, double horizonY) {
  if (!depth.isFinite || depth <= 0) {
    return null;
  }
  return horizonY + 1 / depth;
}

bool _isGround(double y, double horizonY) {
  if (!y.isFinite || !horizonY.isFinite) {
    return false;
  }
  return horizonY < 1 && y > horizonY;
}
