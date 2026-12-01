import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ske/screens/scene_viewer.dart';

void main() {
  testWidgets('SceneViewer opens mocked memory sheet', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SceneViewer()));

    expect(find.byKey(const Key('hotspot_1')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_2')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.pumpAndSettle();

    expect(find.text('Memória 1'), findsOneWidget);
  });
}
