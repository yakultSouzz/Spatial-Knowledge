import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/face_texture.dart';
import 'package:ske/models/image_uv_adjustment.dart';

void main() {
  test('modelo usa defaults seguros e normaliza fit_mode', () {
    final adjustment = ImageUvAdjustment.fromColumns(const {});
    expect(adjustment.offsetX, 0.0);
    expect(adjustment.offsetY, 0.0);
    expect(adjustment.scale, 1.0);
    expect(adjustment.rotationDeg, 0.0);
    expect(adjustment.fitMode, 'cover');
    expect(adjustment.isDefault, isTrue);

    final invalid = ImageUvAdjustment.fromColumns(const {
      'scale': 0,
      'fit_mode': 'desconhecido',
    });
    expect(invalid.scale, 1.0);
    expect(invalid.fitMode, 'cover');

    final columns = const ImageUvAdjustment(
      offsetX: 0.25,
      offsetY: -0.5,
      scale: 2,
      rotationDeg: 45,
      fitMode: 'contain',
    ).toColumns();
    expect(columns['offset_x'], 0.25);
    expect(columns['offset_y'], -0.5);
    expect(columns['scale'], 2.0);
    expect(columns['rotation_deg'], 45.0);
    expect(columns['fit_mode'], 'contain');
  });

  test('fitImageUvRect cobre, contém, estica e repete preservando aspecto', () {
    const imageW = 100.0;
    const imageH = 100.0;

    final cover = fitImageUvRect(
      faceAspectWOverH: 2,
      imageWidth: imageW,
      imageHeight: imageH,
      fitMode: 'cover',
    );
    expect(cover.left, 0);
    expect(cover.top, 25);
    expect(cover.width, 100);
    expect(cover.height, 50);

    final contain = fitImageUvRect(
      faceAspectWOverH: 2,
      imageWidth: imageW,
      imageHeight: imageH,
      fitMode: 'contain',
    );
    expect(contain.left, -50);
    expect(contain.top, 0);
    expect(contain.width, 200);
    expect(contain.height, 100);

    final stretch = fitImageUvRect(
      faceAspectWOverH: 2,
      imageWidth: imageW,
      imageHeight: imageH,
      fitMode: 'stretch',
    );
    expect(stretch.left, 0);
    expect(stretch.top, 0);
    expect(stretch.width, 100);
    expect(stretch.height, 100);

    final tile = fitImageUvRect(
      faceAspectWOverH: 2,
      imageWidth: imageW,
      imageHeight: imageH,
      fitMode: 'tile',
    );
    expect(tile.left, 0);
    expect(tile.top, 0);
    expect(tile.width, 200);
    expect(tile.height, 100);

    final portraitContain = fitImageUvRect(
      faceAspectWOverH: 0.5,
      imageWidth: imageW,
      imageHeight: imageH,
      fitMode: 'contain',
    );
    expect(portraitContain.left, 0);
    expect(portraitContain.top, -50);
    expect(portraitContain.width, 100);
    expect(portraitContain.height, 200);

    final portraitTile = fitImageUvRect(
      faceAspectWOverH: 0.5,
      imageWidth: imageW,
      imageHeight: imageH,
      fitMode: 'tile',
    );
    expect(portraitTile.width, 100);
    expect(portraitTile.height, 200);
  });

  test('fitImageUvRect inválido retorna retângulo zero', () {
    final rect = fitImageUvRect(
      faceAspectWOverH: 0,
      imageWidth: 100,
      imageHeight: 100,
      fitMode: 'contain',
    );
    expect(rect.width, 0);
    expect(rect.height, 0);
  });

  test('default cover mantém compatibilidade com vertexUvPixels legado', () {
    final rect = fitImageUvRect(
      faceAspectWOverH: 2,
      imageWidth: 100,
      imageHeight: 100,
      fitMode: 'cover',
    );
    final vertex = const FaceVertex3(x: 0, y: 0, z: 0, u: 0.25, v: 0.75);
    final legacy = vertexUvPixels(vertex, rect, roomFaceUvMapping);
    final adjusted = adjustedVertexUvPixels(
      vertex,
      faceAspectWOverH: 2,
      imageWidth: 100,
      imageHeight: 100,
      mapping: roomFaceUvMapping,
    );
    expect(adjusted.dx, closeTo(legacy.dx, 1e-9));
    expect(adjusted.dy, closeTo(legacy.dy, 1e-9));
  });

  test('offset, escala e rotação agem ao redor do centro da face', () {
    final center = const FaceVertex3(x: 0, y: 0, z: 0, u: 0.5, v: 0.5);
    final moved = adjustedVertexUvPixels(
      center,
      faceAspectWOverH: 2,
      imageWidth: 100,
      imageHeight: 100,
      adjustment: const ImageUvAdjustment(offsetX: 0.25, offsetY: 0.2),
    );
    expect(moved.dx, closeTo(25, 1e-9));
    expect(moved.dy, closeTo(40, 1e-9));

    final zoomed = adjustedVertexUvPixels(
      const FaceVertex3(x: 0, y: 0, z: 0, u: 0, v: 0.5),
      faceAspectWOverH: 2,
      imageWidth: 100,
      imageHeight: 100,
      adjustment: const ImageUvAdjustment(scale: 2),
    );
    expect(zoomed.dx, closeTo(25, 1e-9));
    expect(zoomed.dy, closeTo(50, 1e-9));

    final rotated = adjustedVertexUvPixels(
      const FaceVertex3(x: 0, y: 0, z: 0, u: 1, v: 0.5),
      faceAspectWOverH: 2,
      imageWidth: 100,
      imageHeight: 100,
      adjustment: const ImageUvAdjustment(rotationDeg: 90),
    );
    expect(rotated.dx, closeTo(50, 1e-9));
    expect(rotated.dy, closeTo(0, 1e-9));
  });

  test('tile mode shader corresponde ao modo de encaixe', () {
    expect(imageUvTileMode('tile'), ui.TileMode.repeated);
    expect(imageUvTileMode('contain'), ui.TileMode.decal);
    expect(imageUvTileMode('cover'), ui.TileMode.clamp);
    expect(imageUvTileMode('stretch'), ui.TileMode.clamp);
    expect(imageUvTileMode('desconhecido'), ui.TileMode.clamp);
  });
}
