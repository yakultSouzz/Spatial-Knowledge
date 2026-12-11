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
  return horizonYFromGuides(mode: mode, vp1Y: vp1Y, vp2Y: vp2Y, vp3Y: vp3Y);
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

/// Ponto de fuga principal em X: modo 1 usa [vp1X]; modos 2 e 3 usam 0.5.
double walkVanishingX(int mode, {double? vp1X}) {
  if (mode == 1 && vp1X != null && vp1X.isFinite) {
    return vp1X.clamp(0.0, 1.0);
  }
  return 0.5;
}

/// Fator de escala do andar para profundidade [z] (Z de [groundDepth]) e avanço [d].
///
/// Em [d] == 0 retorna 1. Objetos "passados" (z - d <= [passThreshold]) retornam null.
double? walkFactor(double? z, double d, {double passThreshold = 0.05}) {
  if (z == null || !z.isFinite || d <= 0) {
    return 1.0;
  }
  final denom = z - d;
  if (denom <= passThreshold) {
    return null;
  }
  return z / denom;
}

/// Retorna se o ponto do chão com profundidade [z] foi "passado" ao avançar [d].
bool isPassed(double? z, double d, {double passThreshold = 0.05}) {
  if (z == null || !z.isFinite || d <= 0) {
    return false;
  }
  return (z - d) <= passThreshold;
}

/// Posição na tela após avançar [d] em direção ao ponto de fuga (vx, h).
///
/// O resultado pode sair da malha lógica; os limites [-0.5..1.5] evitam
/// coordenadas absurdas quando o avanço chega perto do objeto.
(double x, double y) walkedPoint(
  double x,
  double y,
  double horizonY,
  double vanishingX,
  double d, {
  double passThreshold = 0.05,
}) {
  if (d <= 0) {
    return (x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
  }
  final z = groundDepth(y, horizonY);
  final factor = walkFactor(z, d, passThreshold: passThreshold);
  if (factor == null) {
    return (x, y);
  }
  final nx = vanishingX + (x - vanishingX) * factor;
  final ny = horizonY + (y - horizonY) * factor;
  return (nx.clamp(-0.5, 1.5), ny.clamp(-0.5, 1.5));
}

/// Fator de escala uniforme para o fundo ao andar [d], até [dMax].
///
/// Ex.: k = 0.35 => fundo cresce no máximo 35% em dMax (meia-paralaxe).
double backgroundWalkScale(double d, double dMax, {double k = 0.35}) {
  if (dMax <= 0 || d <= 0) {
    return 1.0;
  }
  final t = (d / dMax).clamp(0.0, 1.0);
  return 1.0 + k * t;
}

bool _isGround(double y, double horizonY) {
  if (!y.isFinite || !horizonY.isFinite) {
    return false;
  }
  return horizonY < 1 && y > horizonY;
}
