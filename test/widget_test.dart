import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.seedDatabase();
  });

  testWidgets('SceneViewer opens associated memory', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SceneViewer()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('hotspot_1')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_2')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.text('O EIXO (Propósito)'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('Tornar-se um polímata'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('memory_back_button')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.byType(MemoryViewerScreen), findsNothing);
  });
}
