import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/ground_plane.dart';

void main() {
  group('horizonYFromGuides', () {
    test('modo 1 usa a altura do VP', () {
      expect(
        horizonYFromGuides(mode: 1, vp1Y: 0.42),
        closeTo(0.42, 1e-9),
      );
    });

    test('modos 2 e 3 usam a média dos dois VPs de horizonte', () {
      expect(
        horizonYFromGuides(mode: 2, vp1Y: 0.4, vp2Y: 0.6),
        closeTo(0.5, 1e-9),
      );
      expect(
        horizonYFromGuides(mode: 3, vp1Y: 0.3, vp2Y: 0.5, vp3Y: 0.9),
        closeTo(0.4, 1e-9),
      );
    });

    test('sem guias válidas usa o default 0,5', () {
      expect(horizonYFromGuides(mode: 0), defaultGroundHorizonY);
      expect(horizonYFromGuides(mode: 1), defaultGroundHorizonY);
    });
  });

  group('resolveGroundHorizonY', () {
    test('prefere horizonY salvo', () {
      expect(
        resolveGroundHorizonY(mode: 2, horizonY: 0.62, vp1Y: 0.4, vp2Y: 0.6),
        closeTo(0.62, 1e-9),
      );
    });

    test('cai para derivado dos VPs e depois default', () {
      expect(
        resolveGroundHorizonY(mode: 2, vp1Y: 0.4, vp2Y: 0.6),
        closeTo(0.5, 1e-9),
      );
      expect(
        resolveGroundHorizonY(mode: 1),
        closeTo(defaultGroundHorizonY, 1e-9),
      );
    });
  });

  group('groundScale', () {
    test('1 na base, decresce em direção ao horizonte e respeita mínimo', () {
      expect(groundScale(1, 0.5), closeTo(1, 1e-9));
      final near = groundScale(0.9, 0.5)!;
      final far = groundScale(0.6, 0.5)!;
      expect(near, greaterThan(far));
      expect(groundScale(0.5001, 0.5), closeTo(0.15, 1e-9));
    });

    test('ponto acima do horizonte não é chão', () {
      expect(groundScale(0.5, 0.5), isNull);
      expect(groundScale(0.2, 0.5), isNull);
    });
  });

  group('groundDepth', () {
    test('inverso e ida/volta consistentes', () {
      expect(groundDepth(0.75, 0.5), closeTo(4, 1e-9));
      const h = 0.5;
      for (final y in <double>[0.55, 0.6, 0.75, 0.9, 1.0]) {
        final depth = groundDepth(y, h)!;
        expect(groundYFromDepth(depth, h), closeTo(y, 1e-9));
      }
      expect(groundYFromDepth(0, h), isNull);
    });
  });
}
