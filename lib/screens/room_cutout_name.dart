import 'package:path/path.dart' as p;

String suggestCutoutName(String path, {required int nextNumber}) {
  var base = p.basenameWithoutExtension(path).trim();
  base = base.replaceAll(RegExp(r'\s+'), ' ');
  base = base.replaceFirst(
    RegExp(r'^(scene|img|image|photo)[_-]?', caseSensitive: false),
    '',
  );
  base = base.replaceFirst(RegExp(r'^\d{6,}[_-]?'), '');
  base = base.trim();
  if (base.isEmpty || RegExp(r'^\d+$').hasMatch(base)) {
    return 'Recorte $nextNumber';
  }
  return base;
}
