import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/surface_layer.dart';

class SurfaceLayerComposer {
  Future<String?> bake({
    String? baseImagePath,
    ImageUvAdjustment baseAdjustment = const ImageUvAdjustment(),
    required List<SurfaceLayer> layers,
    String? outputPath,
  }) async {
    final decoded = <ui.Image>[];
    ui.Image? base;
    final activeLayers =
        layers
            .where(
              (layer) =>
                  layer.visible && (layer.imagePath ?? '').trim().isNotEmpty,
            )
            .toList()
          ..sort((a, b) => a.zOrder.compareTo(b.zOrder));
    try {
      base = await _decode(baseImagePath);
      if (base != null) decoded.add(base);
      final layerImages = <int, ui.Image>{};
      for (var i = 0; i < activeLayers.length; i++) {
        final image = await _decode(activeLayers[i].imagePath);
        if (image == null) continue;
        layerImages[i] = image;
        decoded.add(image);
      }
      final fallback = layerImages.values.isEmpty
          ? null
          : layerImages.values.first;
      final widthSource = base ?? fallback;
      if (widthSource == null) return null;
      final width = widthSource.width;
      final height = widthSource.height;
      if (width <= 0 || height <= 0) return null;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final size = ui.Size(width.toDouble(), height.toDouble());
      if (base != null) {
        _drawFitted(canvas, size, base, baseAdjustment, opacity: 1);
      }
      for (var i = 0; i < activeLayers.length; i++) {
        final image = layerImages[i];
        if (image == null) continue;
        final layer = activeLayers[i];
        _drawFitted(
          canvas,
          size,
          image,
          layer.adjustment,
          opacity: layer.opacity,
          cropRectJson: layer.cropRectJson,
        );
      }
      final picture = recorder.endRecording();
      final composed = await picture.toImage(width, height);
      final data = await composed.toByteData(format: ui.ImageByteFormat.png);
      composed.dispose();
      picture.dispose();
      if (data == null) return null;
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final target = outputPath ?? await _defaultOutputPath();
      await File(target).writeAsBytes(bytes, flush: true);
      return target;
    } catch (_) {
      return null;
    } finally {
      for (final image in decoded) {
        image.dispose();
      }
    }
  }

  Future<String> _defaultOutputPath() async {
    String directoryPath;
    try {
      final dir = await getApplicationDocumentsDirectory();
      directoryPath = dir.path;
    } catch (_) {
      directoryPath = Directory.systemTemp.path;
    }
    return p.join(
      directoryPath,
      'surface_bake_${DateTime.now().microsecondsSinceEpoch}.png',
    );
  }

  Future<ui.Image?> _decode(String? path) async {
    final trimmed = path?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    try {
      final file = File(trimmed);
      if (!file.existsSync()) return null;
      final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  void _drawFitted(
    ui.Canvas canvas,
    ui.Size size,
    ui.Image image,
    ImageUvAdjustment adjustment, {
    required double opacity,
    String? cropRectJson,
  }) {
    if (image.width <= 0 || image.height <= 0) return;
    var src = ui.Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    if (cropRectJson != null && cropRectJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(cropRectJson);
        if (decoded is List && decoded.length == 4) {
          final values = decoded
              .whereType<num>()
              .map((v) => v.toDouble())
              .toList();
          if (values.length == 4 &&
              values[2] > values[0] &&
              values[3] > values[1]) {
            src = ui.Rect.fromLTRB(
              src.left + src.width * values[0].clamp(0.0, 1.0),
              src.top + src.height * values[1].clamp(0.0, 1.0),
              src.left + src.width * values[2].clamp(0.0, 1.0),
              src.top + src.height * values[3].clamp(0.0, 1.0),
            );
          }
        }
      } catch (_) {}
    }
    final destW = size.width;
    final destH = size.height;
    double fitW;
    double fitH;
    final mode = normalizeImageFitMode(adjustment.fitMode);
    if (mode == 'stretch' || mode == 'tile') {
      fitW = destW;
      fitH = destH;
    } else {
      final sx = destW / src.width;
      final sy = destH / src.height;
      final factor = mode == 'contain'
          ? (sx < sy ? sx : sy)
          : (sx > sy ? sx : sy);
      fitW = src.width * factor;
      fitH = src.height * factor;
    }
    canvas.save();
    canvas.translate(
      size.width / 2 + adjustment.offsetX * size.width,
      size.height / 2 + adjustment.offsetY * size.height,
    );
    canvas.rotate(adjustment.rotationDeg * 3.141592653589793 / 180);
    canvas.scale(adjustment.scale);
    canvas.drawImageRect(
      image,
      src,
      ui.Rect.fromCenter(center: ui.Offset.zero, width: fitW, height: fitH),
      ui.Paint()
        ..filterQuality = ui.FilterQuality.medium
        ..color = const ui.Color(0xFFFFFFFF)
            .withValues(alpha: opacity.clamp(0.0, 1.0)),
    );
    canvas.restore();
  }
}
