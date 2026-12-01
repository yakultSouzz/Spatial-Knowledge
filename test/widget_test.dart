import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.seedDatabase();
  });

  testWidgets('SceneViewer opens seeded hotspot label', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SceneViewer()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('hotspot_1')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_2')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.text('Marco de Orientação'), findsOneWidget);
  });
}
