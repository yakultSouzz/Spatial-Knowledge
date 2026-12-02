import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/screens/scene_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.initDb();
  await DatabaseHelper.instance.seedDatabase();
  runApp(const SkeApp());
}

class SkeApp extends StatelessWidget {
  const SkeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spatial Knowledge Explorer',
      theme: ThemeData.dark(),
      home: const SceneListScreen(),
    );
  }
}
