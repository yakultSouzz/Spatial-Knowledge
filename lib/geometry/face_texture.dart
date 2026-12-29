/// Face texturing helpers for RoomScreen (pure math, no Flutter widgets).
///
/// Assumptions:
/// - The face quad is defined by origin o and edge vectors uAxis/vAxis:
///   p(u,v) = o + u*uAxis + v*vAxis
///   with u in [0,1], v in [0,1] (parametric local coordinates).
/// - Each local vertex has param (u,v) and a texture mapping decides the image
///   coordinates: by default (s,t) = (u,v), as used by the cover crop. Room faces
///   flip t so the image top sits at the visual top (see [roomFaceUvMapping]).
/// - UV space is in image pixels (used with drawVertices textureCoordinates in pixels).
/// - Near-plane clipping uses the same rule as RoomScreen._cut in view space: split
///   when z crosses zNear; UV is linearly interpolated by the same t as (z - a.z)/(b.z-a.z).
/// - Triangles are in order (a,b,c) in param space; clipped outputs preserve winding.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:ske/models/image_uv_adjustment.dart';

const double faceTextureEpsilon = 1e-9;

/// Maps local face parameters (u,v) to image parameters (s,t), before cover.
class FaceUvMapping {
  const FaceUvMapping({this.flipU = false, this.flipV = false});

  final bool flipU;
  final bool flipV;

  double imageU(double u) => flipU ? 1 - u : u;
  double imageV(double v) => flipV ? 1 - v : v;
}

/// Room faces use their local v growing away from the image top, so the image
/// is flipped vertically once to keep text upright on every wall, floor and
/// ceiling. Horizontal orientation already follows the camera for all six.
const FaceUvMapping roomFaceUvMapping = FaceUvMapping(flipV: true);

class FaceVertex3 {
  const FaceVertex3({
    required this.x,
    required this.y,
    required this.z,
    required this.u,
    required this.v,
  });

  final double x;
  final double y;
  final double z;
  final double u;
  final double v;
}

class FaceUvTriangle {
  const FaceUvTriangle(this.a, this.b, this.c);

  final FaceVertex3 a;
  final FaceVertex3 b;
  final FaceVertex3 c;
}

class ImageUvRect {
  const ImageUvRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;

  static ImageUvRect cover({
    required double faceAspectWOverH,
    required double imageWidth,
    required double imageHeight,
  }) {
    if (imageWidth <= 0 ||
        imageHeight <= 0 ||
        faceAspectWOverH.isNaN ||
        faceAspectWOverH.isInfinite ||
        faceAspectWOverH <= 0) {
      return const ImageUvRect(left: 0, top: 0, width: 0, height: 0);
    }
    final imageAspect = imageWidth / imageHeight;
    if ((imageAspect - faceAspectWOverH).abs() < faceTextureEpsilon) {
      return ImageUvRect(
        left: 0,
        top: 0,
        width: imageWidth,
        height: imageHeight,
      );
    }
    if (imageAspect > faceAspectWOverH) {
      final drawW = imageHeight * faceAspectWOverH;
      final left = (imageWidth - drawW) / 2;
      return ImageUvRect(left: left, top: 0, width: drawW, height: imageHeight);
    }
    final drawH = imageWidth / faceAspectWOverH;
    final top = (imageHeight - drawH) / 2;
    return ImageUvRect(left: 0, top: top, width: imageWidth, height: drawH);
  }
}

ImageUvRect fitImageUvRect({
  required double faceAspectWOverH,
  required double imageWidth,
  required double imageHeight,
  String fitMode = defaultImageFitMode,
}) {
  if (imageWidth <= 0 ||
      imageHeight <= 0 ||
      faceAspectWOverH.isNaN ||
      faceAspectWOverH.isInfinite ||
      faceAspectWOverH <= 0) {
    return const ImageUvRect(left: 0, top: 0, width: 0, height: 0);
  }
  final mode = normalizeImageFitMode(fitMode);
  if (mode == 'stretch') {
    return ImageUvRect(
      left: 0,
      top: 0,
      width: imageWidth,
      height: imageHeight,
    );
  }
  if (mode == 'cover') {
    return ImageUvRect.cover(
      faceAspectWOverH: faceAspectWOverH,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    );
  }
  if (mode == 'contain') {
    final imageAspect = imageWidth / imageHeight;
    if ((imageAspect - faceAspectWOverH).abs() < faceTextureEpsilon) {
      return ImageUvRect(
        left: 0,
        top: 0,
        width: imageWidth,
        height: imageHeight,
      );
    }
    if (faceAspectWOverH > imageAspect) {
      final spanW = imageHeight * faceAspectWOverH;
      return ImageUvRect(
        left: (imageWidth - spanW) / 2,
        top: 0,
        width: spanW,
        height: imageHeight,
      );
    }
    final spanH = imageWidth / faceAspectWOverH;
    return ImageUvRect(
      left: 0,
      top: (imageHeight - spanH) / 2,
      width: imageWidth,
      height: spanH,
    );
  }
  final imageAspect = imageWidth / imageHeight;
  final int tilesX;
  final int tilesY;
  if ((imageAspect - faceAspectWOverH).abs() < faceTextureEpsilon) {
    tilesX = 1;
    tilesY = 1;
  } else if (faceAspectWOverH > imageAspect) {
    tilesX = math.max(1, (faceAspectWOverH / imageAspect).round());
    tilesY = 1;
  } else {
    tilesX = 1;
    tilesY = math.max(1, (imageAspect / faceAspectWOverH).round());
  }
  return ImageUvRect(
    left: 0,
    top: 0,
    width: imageWidth * tilesX,
    height: imageHeight * tilesY,
  );
}

ui.TileMode imageUvTileMode(String fitMode) {
  return switch (normalizeImageFitMode(fitMode)) {
    'tile' => ui.TileMode.repeated,
    'contain' => ui.TileMode.decal,
    _ => ui.TileMode.clamp,
  };
}

Offset adjustedVertexUvPixels(
  FaceVertex3 vertex, {
  required double faceAspectWOverH,
  required double imageWidth,
  required double imageHeight,
  FaceUvMapping mapping = const FaceUvMapping(),
  ImageUvAdjustment adjustment = const ImageUvAdjustment(),
}) {
  final rect = fitImageUvRect(
    faceAspectWOverH: faceAspectWOverH,
    imageWidth: imageWidth,
    imageHeight: imageHeight,
    fitMode: adjustment.fitMode,
  );
  if (rect.width == 0 || rect.height == 0) {
    return Offset.zero;
  }
  final cx = rect.left + rect.width / 2;
  final cy = rect.top + rect.height / 2;
  final px = rect.left + mapping.imageU(vertex.u) * rect.width;
  final py = rect.top + mapping.imageV(vertex.v) * rect.height;
  var dx = px - cx - adjustment.offsetX * rect.width;
  var dy = py - cy - adjustment.offsetY * rect.height;
  final radians = adjustment.rotationDeg * math.pi / 180;
  if (radians != 0) {
    final cosA = math.cos(radians);
    final sinA = math.sin(radians);
    final rx = dx * cosA + dy * sinA;
    final ry = -dx * sinA + dy * cosA;
    dx = rx;
    dy = ry;
  }
  final scale = adjustment.scale > 0 ? adjustment.scale : 1.0;
  return Offset(cx + dx / scale, cy + dy / scale);
}

List<FaceUvTriangle> subdivideFaceQuad({
  required double ox,
  required double oy,
  required double oz,
  required double dux,
  required double duy,
  required double duz,
  required double dvx,
  required double dvy,
  required double dvz,
  required int nx,
  required int ny,
  required ImageUvRect uvRect,
}) {
  final segX = nx < 1 ? 1 : nx;
  final segY = ny < 1 ? 1 : ny;
  final triangles = <FaceUvTriangle>[];
  for (var iy = 0; iy < segY; iy++) {
    final v0 = iy / segY;
    final v1 = (iy + 1) / segY;
    for (var ix = 0; ix < segX; ix++) {
      final u0 = ix / segX;
      final u1 = (ix + 1) / segX;
      final p00 = _vertex(
        ox,
        oy,
        oz,
        dux,
        duy,
        duz,
        dvx,
        dvy,
        dvz,
        u0,
        v0,
        uvRect,
      );
      final p10 = _vertex(
        ox,
        oy,
        oz,
        dux,
        duy,
        duz,
        dvx,
        dvy,
        dvz,
        u1,
        v0,
        uvRect,
      );
      final p11 = _vertex(
        ox,
        oy,
        oz,
        dux,
        duy,
        duz,
        dvx,
        dvy,
        dvz,
        u1,
        v1,
        uvRect,
      );
      final p01 = _vertex(
        ox,
        oy,
        oz,
        dux,
        duy,
        duz,
        dvx,
        dvy,
        dvz,
        u0,
        v1,
        uvRect,
      );
      triangles.add(FaceUvTriangle(p00, p10, p11));
      triangles.add(FaceUvTriangle(p00, p11, p01));
    }
  }
  return triangles;
}

FaceVertex3 _vertex(
  double ox,
  double oy,
  double oz,
  double dux,
  double duy,
  double duz,
  double dvx,
  double dvy,
  double dvz,
  double u,
  double v,
  ImageUvRect uvRect,
) {
  final x = ox + dux * u + dvx * v;
  final y = oy + duy * u + dvy * v;
  final z = oz + duz * u + dvz * v;
  return FaceVertex3(x: x, y: y, z: z, u: u, v: v);
}

Offset vertexUvPixels(
  FaceVertex3 vertex,
  ImageUvRect uvRect, [
  FaceUvMapping mapping = const FaceUvMapping(),
]) {
  return Offset(
    uvRect.left + mapping.imageU(vertex.u) * uvRect.width,
    uvRect.top + mapping.imageV(vertex.v) * uvRect.height,
  );
}

FaceVertex3 _lerpVertex(FaceVertex3 a, FaceVertex3 b, double t) {
  return FaceVertex3(
    x: a.x + (b.x - a.x) * t,
    y: a.y + (b.y - a.y) * t,
    z: a.z + (b.z - a.z) * t,
    u: a.u + (b.u - a.u) * t,
    v: a.v + (b.v - a.v) * t,
  );
}

List<FaceUvTriangle> clipTriangleNearPlane(FaceUvTriangle tri, double zNear) {
  final a = tri.a;
  final b = tri.b;
  final c = tri.c;
  final insideA = a.z >= zNear;
  final insideB = b.z >= zNear;
  final insideC = c.z >= zNear;
  final insideCount = (insideA ? 1 : 0) + (insideB ? 1 : 0) + (insideC ? 1 : 0);
  if (insideCount == 3) {
    return <FaceUvTriangle>[tri];
  }
  if (insideCount == 0) {
    return const <FaceUvTriangle>[];
  }
  final verts = <FaceVertex3>[a, b, c];
  final inside = <bool>[insideA, insideB, insideC];
  final out = <FaceVertex3>[];
  for (var i = 0; i < 3; i++) {
    final j = (i + 1) % 3;
    final vi = verts[i];
    final vj = verts[j];
    if (inside[i]) {
      out.add(vi);
    }
    if (inside[i] != inside[j]) {
      final dz = vj.z - vi.z;
      final t = dz.abs() < faceTextureEpsilon ? 0.0 : (zNear - vi.z) / dz;
      out.add(_lerpVertex(vi, vj, t.clamp(0.0, 1.0)));
    }
  }
  if (out.length < 3) {
    return const <FaceUvTriangle>[];
  }
  if (out.length == 3) {
    return <FaceUvTriangle>[FaceUvTriangle(out[0], out[1], out[2])];
  }
  return <FaceUvTriangle>[
    FaceUvTriangle(out[0], out[1], out[2]),
    FaceUvTriangle(out[0], out[2], out[3]),
  ];
}

List<FaceUvTriangle> clipTrianglesNearPlane(
  List<FaceUvTriangle> triangles,
  double zNear,
) {
  final result = <FaceUvTriangle>[];
  for (final tri in triangles) {
    result.addAll(clipTriangleNearPlane(tri, zNear));
  }
  return result;
}
