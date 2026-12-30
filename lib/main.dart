import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/screens/start_graph_screen.dart';
import 'package:ske/theme/isekai_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.initDb();
  runApp(const SkeApp());
}

class SkeApp extends StatelessWidget {
  const SkeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spatial Knowledge Explorer',
      theme: buildIsekaiTheme(),
      navigatorObservers: [isekaiRouteObserver],
      home: const StartGraphScreen(),
    );
  }
}
