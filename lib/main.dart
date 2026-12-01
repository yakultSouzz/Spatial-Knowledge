import 'package:material_ui/material_ui.dart';
import 'package:ske/screens/scene_viewer.dart';

void main() {
  runApp(const SkeApp());
}

class SkeApp extends StatelessWidget {
  const SkeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spatial Knowledge Explorer',
      theme: ThemeData.dark(),
      home: const SceneViewer(),
    );
  }
}
