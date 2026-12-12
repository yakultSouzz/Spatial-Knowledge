import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/face_texture.dart';

void main() {
  group('ImageUvRect.cover', () {
    test('imagem mais larga corta horizontalmente e centraliza', () {
      final rect = ImageUvRect.cover(
        faceAspectWOverH: 2 / 1,
        imageWidth: 200,
        imageHeight: 100,
      );
      expect(rect.width, closeTo(200, 1e-9));
      expect(rect.height, closeTo(100, 1e-9));
      // image 2:1, face 2:1 => no crop
    });

    test('imagem mais estreita corta verticalmente', () {
      final rect = ImageUvRect.cover(
        faceAspectWOverH: 2,
        imageWidth: 100,
        imageHeight: 200,
      );
      expect(rect.width, closeTo(100, 1e-9));
      expect(rect.height, closeTo(50, 1e-9));
      expect(rect.top, closeTo(75, 1e-9));
      expect(rect.left, closeTo(0, 1e-9));
    });

    test('imagem mais larga corta lados', () {
      final rect = ImageUvRect.cover(
        faceAspectWOverH: 1,
        imageWidth: 200,
        imageHeight: 100,
      );
      expect(rect.width, closeTo(100, 1e-9));
      expect(rect.height, closeTo(100, 1e-9));
      expect(rect.left, closeTo(50, 1e-9));
      expect(rect.top, closeTo(0, 1e-9));
    });

    test('igual à face não corta', () {
      final rect = ImageUvRect.cover(
        faceAspectWOverH: 4,
        imageWidth: 400,
        imageHeight: 100,
      );
      expect(rect.left, closeTo(0, 1e-9));
      expect(rect.top, closeTo(0, 1e-9));
      expect(rect.width, closeTo(400, 1e-9));
      expect(rect.height, closeTo(100, 1e-9));
    });

    test('bordas degeneradas retornam retângulo vazio', () {
      final r1 = ImageUvRect.cover(
        faceAspectWOverH: 0,
        imageWidth: 100,
        imageHeight: 100,
      );
      expect(r1.width, 0);
      final r2 = ImageUvRect.cover(
        faceAspectWOverH: 2,
        imageWidth: 0,
        imageHeight: 100,
      );
      expect(r2.width, 0);
    });
  });

  group('subdivideFaceQuad', () {
    test('contagem 1x1 => 2 triângulos', () {
      final tris = subdivideFaceQuad(
        ox: 0,
        oy: 0,
        oz: 0,
        dux: 1,
        duy: 0,
        duz: 0,
        dvx: 0,
        dvy: 1,
        dvz: 0,
        nx: 1,
        ny: 1,
        uvRect: const ImageUvRect(left: 10, top: 20, width: 100, height: 50),
      );
      expect(tris.length, 2);
    });

    test('contagem N x M => 2*N*M triângulos', () {
      final tris = subdivideFaceQuad(
        ox: 0,
        oy: 0,
        oz: -1,
        dux: 2,
        duy: 0,
        duz: 0,
        dvx: 0,
        dvy: 3,
        dvz: 0,
        nx: 4,
        ny: 3,
        uvRect: const ImageUvRect(left: 0, top: 0, width: 200, height: 150),
      );
      expect(tris.length, 24);
    });

    test('UV nos cantos do quad mapeia para cantos do retângulo', () {
      final uvRect = const ImageUvRect(left: 5, top: 7, width: 80, height: 40);
      final tris = subdivideFaceQuad(
        ox: 0,
        oy: 0,
        oz: -2,
        dux: 1,
        duy: 0,
        duz: 0,
        dvx: 0,
        dvy: 1,
        dvz: 0,
        nx: 2,
        ny: 2,
        uvRect: uvRect,
      );
      // Find the triangle that contains param (0,0): first of first cell.
      final t = tris.first;
      final uv00 = vertexUvPixels(t.a, uvRect);
      expect(uv00.dx, closeTo(5, 1e-9));
      expect(uv00.dy, closeTo(7, 1e-9));
    });
  });

  group('clipTriangleNearPlane', () {
    test('todo na frente mantém triângulo', () {
      final tri = FaceUvTriangle(
        FaceVertex3(x: 0, y: 0, z: 1, u: 0, v: 0),
        FaceVertex3(x: 1, y: 0, z: 1, u: 1, v: 0),
        FaceVertex3(x: 0, y: 1, z: 1, u: 0, v: 1),
      );
      final out = clipTriangleNearPlane(tri, 0.1);
      expect(out.length, 1);
      expect(out.first.a.z, greaterThanOrEqualTo(0.1));
    });

    test('todo atrás descarta', () {
      final tri = FaceUvTriangle(
        FaceVertex3(x: 0, y: 0, z: 0.05, u: 0, v: 0),
        FaceVertex3(x: 1, y: 0, z: 0.02, u: 1, v: 0),
        FaceVertex3(x: 0, y: 1, z: 0.03, u: 0, v: 1),
      );
      final out = clipTriangleNearPlane(tri, 0.1);
      expect(out, isEmpty);
    });

    test('cruzando o plano recorta e interpola UV', () {
      final tri = FaceUvTriangle(
        FaceVertex3(x: 0, y: 0, z: 0.2, u: 0, v: 0), // in
        FaceVertex3(x: 1, y: 0, z: 0.2, u: 1, v: 0), // in
        FaceVertex3(x: 0, y: 1, z: -0.2, u: 0, v: 1), // out
      );
      final out = clipTriangleNearPlane(tri, 0.1);
      expect(out.length, greaterThanOrEqualTo(1));
      for (final t in out) {
        expect(t.a.z, greaterThanOrEqualTo(0.1 - 1e-9));
        expect(t.b.z, greaterThanOrEqualTo(0.1 - 1e-9));
        expect(t.c.z, greaterThanOrEqualTo(0.1 - 1e-9));
        // UV should be interpolated (between original values)
        expect(t.a.u, greaterThanOrEqualTo(-1e-9));
        expect(t.a.v, greaterThanOrEqualTo(-1e-9));
      }
    });
  });
}
