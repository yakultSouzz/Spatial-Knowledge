import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/face_texture.dart';

const double _eye = 1.5;
const double _width = 4.5;
const double _length = 8;
const double _height = 4.5;

class _V {
  const _V(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

class _Face {
  const _Face(
    this.slug,
    this.origin,
    this.du,
    this.dv,
    this.w,
    this.h,
    this.camera,
  );
  final String slug;
  final _V origin;
  final _V du;
  final _V dv;
  final double w;
  final double h;
  final _Camera camera;
}

class _Camera {
  const _Camera({
    required this.x,
    required this.z,
    required this.yaw,
    this.pitch = 0,
  });
  final double x;
  final double z;
  final double yaw;
  final double pitch;
}

List<_Face> _faces() {
  final x = _width / 2;
  final z = _length / 2;
  const up = _V(0, 1, 0);
  const front = _Camera(x: 0, z: 0, yaw: 0);
  const right = _Camera(x: 0, z: 0, yaw: math.pi / 2);
  const back = _Camera(x: 0, z: 0, yaw: math.pi);
  const left = _Camera(x: 0, z: 0, yaw: -math.pi / 2);
  final entry = _Camera(
    x: 0,
    z: z - 0.4,
    yaw: 0,
    pitch: -math.pi / 4,
  );
  final entryUp = _Camera(
    x: 0,
    z: z - 0.4,
    yaw: 0,
    pitch: math.pi / 4,
  );
  return [
    _Face(
      'piece_wall_front',
      _V(-x, 0, -z),
      const _V(1, 0, 0),
      up,
      _width,
      _height,
      front,
    ),
    _Face(
      'piece_wall_right',
      _V(x, 0, -z),
      const _V(0, 0, 1),
      up,
      _length,
      _height,
      right,
    ),
    _Face(
      'piece_wall_back',
      _V(x, 0, z),
      const _V(-1, 0, 0),
      up,
      _width,
      _height,
      back,
    ),
    _Face(
      'piece_wall_left',
      _V(-x, 0, z),
      const _V(0, 0, -1),
      up,
      _length,
      _height,
      left,
    ),
    _Face(
      'piece_floor',
      _V(-x, 0, z),
      const _V(1, 0, 0),
      const _V(0, 0, -1),
      _width,
      _length,
      entry,
    ),
    _Face(
      'piece_ceiling',
      _V(-x, _height, -z),
      const _V(1, 0, 0),
      const _V(0, 0, 1),
      _width,
      _length,
      entryUp,
    ),
  ];
}

_V _view(_V p, _Camera cam) {
  final dx = p.x - cam.x;
  final dy = p.y - _eye;
  final dz = p.z - cam.z;
  final s = math.sin(cam.yaw);
  final c = math.cos(cam.yaw);
  final x1 = dx * c + dz * s;
  final y1 = dy;
  final z1 = dx * s - dz * c;
  final sp = math.sin(cam.pitch);
  final cp = math.cos(cam.pitch);
  return _V(x1, y1 * cp - z1 * sp, z1 * cp + y1 * sp);
}

_V _viewDirection(_V v, _Camera cam) {
  final s = math.sin(cam.yaw);
  final c = math.cos(cam.yaw);
  final x1 = v.x * c + v.z * s;
  final z1 = v.x * s - v.z * c;
  final sp = math.sin(cam.pitch);
  final cp = math.cos(cam.pitch);
  return _V(x1, v.y * cp - z1 * sp, z1 * cp + v.y * sp);
}

Offset _project(_V v, Size size, double f) => Offset(
  size.width / 2 + v.x / v.z * f,
  size.height / 2 - v.y / v.z * f,
);

FaceVertex3? _corner(
  List<FaceUvTriangle> triangles,
  ImageUvRect rect,
  Offset target,
) {
  for (final tri in triangles) {
    for (final vertex in [tri.a, tri.b, tri.c]) {
      final uv = vertexUvPixels(vertex, rect, roomFaceUvMapping);
      if ((uv - target).distance < 1e-6) return vertex;
    }
  }
  return null;
}

void main() {
  const size = Size(800, 800);
  const f = 500.0;

  final faces = _faces();
  final rectangles = {
    for (final face in faces)
      face.slug: ImageUvRect.cover(
        faceAspectWOverH: face.w / face.h,
        imageWidth: 200,
        imageHeight: 100,
      ),
  };

  for (final face in faces) {
    test('${face.slug} mantém topo, base e esquerda na tela', () {
      final rect = rectangles[face.slug]!;
      final origin = _view(face.origin, face.camera);
      final du = _viewDirection(
        _V(face.du.x * face.w, face.du.y * face.w, face.du.z * face.w),
        face.camera,
      );
      final dv = _viewDirection(
        _V(face.dv.x * face.h, face.dv.y * face.h, face.dv.z * face.h),
        face.camera,
      );
      final mesh = subdivideFaceQuad(
        ox: origin.x,
        oy: origin.y,
        oz: origin.z,
        dux: du.x,
        duy: du.y,
        duz: du.z,
        dvx: dv.x,
        dvy: dv.y,
        dvz: dv.z,
        nx: 12,
        ny: 12,
        uvRect: rect,
      );

      final topLeft = _corner(mesh, rect, Offset(rect.left, rect.top));
      final topRight = _corner(
        mesh,
        rect,
        Offset(rect.left + rect.width, rect.top),
      );
      final bottomLeft = _corner(
        mesh,
        rect,
        Offset(rect.left, rect.top + rect.height),
      );
      final bottomRight = _corner(
        mesh,
        rect,
        Offset(rect.left + rect.width, rect.top + rect.height),
      );

      expect(topLeft, isNotNull, reason: 'sem canto superior esquerdo');
      expect(topRight, isNotNull, reason: 'sem canto superior direito');
      expect(bottomLeft, isNotNull, reason: 'sem canto inferior esquerdo');
      expect(bottomRight, isNotNull, reason: 'sem canto inferior direito');

      final tl = _project(_V(topLeft!.x, topLeft.y, topLeft.z), size, f);
      final tr = _project(_V(topRight!.x, topRight.y, topRight.z), size, f);
      final bl = _project(
        _V(bottomLeft!.x, bottomLeft.y, bottomLeft.z),
        size,
        f,
      );
      final br = _project(
        _V(bottomRight!.x, bottomRight.y, bottomRight.z),
        size,
        f,
      );

      expect(tl.dy, closeTo(tr.dy, 1e-6), reason: 'topo girado');
      expect(bl.dy, closeTo(br.dy, 1e-6), reason: 'base girada');
      expect(tl.dx, lessThan(tr.dx), reason: 'u espelhado no topo');
      expect(bl.dx, lessThan(br.dx), reason: 'u espelhado na base');
      expect(tl.dy, lessThan(bl.dy), reason: 'v invertido');
      expect(tr.dy, lessThan(br.dy), reason: 'v invertido');
    });
  }
}
