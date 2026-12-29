const String defaultImageFitMode = 'cover';

const Set<String> imageFitModes = {
  'cover',
  'contain',
  'stretch',
  'tile',
};

String normalizeImageFitMode(String? value) {
  if (value == null) return defaultImageFitMode;
  final normalized = value.trim().toLowerCase();
  return imageFitModes.contains(normalized) ? normalized : defaultImageFitMode;
}

class ImageUvAdjustment {
  const ImageUvAdjustment({
    this.offsetX = 0,
    this.offsetY = 0,
    this.scale = 1,
    this.rotationDeg = 0,
    this.fitMode = defaultImageFitMode,
  });

  final double offsetX;
  final double offsetY;
  final double scale;
  final double rotationDeg;
  final String fitMode;

  factory ImageUvAdjustment.fromColumns(Map<String, dynamic> map) {
    final rawScale = (map['scale'] as num?)?.toDouble() ?? 1.0;
    return ImageUvAdjustment(
      offsetX: (map['offset_x'] as num?)?.toDouble() ?? 0.0,
      offsetY: (map['offset_y'] as num?)?.toDouble() ?? 0.0,
      scale: rawScale > 0 ? rawScale : 1.0,
      rotationDeg: (map['rotation_deg'] as num?)?.toDouble() ?? 0.0,
      fitMode: normalizeImageFitMode(map['fit_mode'] as String?),
    );
  }

  Map<String, dynamic> toColumns() => {
    'offset_x': offsetX,
    'offset_y': offsetY,
    'scale': scale,
    'rotation_deg': rotationDeg,
    'fit_mode': fitMode,
  };

  bool get isDefault =>
      offsetX == 0 &&
      offsetY == 0 &&
      scale == 1 &&
      rotationDeg == 0 &&
      fitMode == defaultImageFitMode;

  ImageUvAdjustment copyWith({
    double? offsetX,
    double? offsetY,
    double? scale,
    double? rotationDeg,
    String? fitMode,
  }) {
    return ImageUvAdjustment(
      offsetX: offsetX ?? this.offsetX,
      offsetY: offsetY ?? this.offsetY,
      scale: scale ?? this.scale,
      rotationDeg: rotationDeg ?? this.rotationDeg,
      fitMode: fitMode ?? this.fitMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ImageUvAdjustment &&
        other.offsetX == offsetX &&
        other.offsetY == offsetY &&
        other.scale == scale &&
        other.rotationDeg == rotationDeg &&
        other.fitMode == fitMode;
  }

  @override
  int get hashCode =>
      Object.hash(offsetX, offsetY, scale, rotationDeg, fitMode);
}
