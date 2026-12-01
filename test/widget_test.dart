import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Finder memoryContentContaining(String text) {
  return find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText().contains(text),
  );
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.seedDatabase();
  });

  testWidgets('SceneViewer edits and persists associated memory', (WidgetTester tester) async {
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
    expect(memoryContentContaining('Tornar-se um polímata'), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_edit_button')));
    await tester.pump();

    expect(find.byKey(const Key('memory_title_field')), findsOneWidget);
    expect(find.byKey(const Key('memory_save_button')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('memory_title_field')),
      'O EIXO (Editado)',
    );
    final editor = tester.widget<QuillEditor>(
      find.byKey(const Key('memory_editor')),
    );
    editor.controller.document.insert(
      editor.controller.document.length - 1,
      ' Novo texto persistido.',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('memory_save_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Memória salva com sucesso'), findsAtLeastNWidgets(1));
    expect(find.text('O EIXO (Editado)'), findsOneWidget);
    expect(memoryContentContaining('Novo texto persistido.'), findsOneWidget);
    expect(find.byKey(const Key('memory_edit_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_back_button')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.byType(MemoryViewerScreen), findsNothing);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(find.text('O EIXO (Editado)'), findsOneWidget);
    expect(memoryContentContaining('Novo texto persistido.'), findsOneWidget);
  });
}
