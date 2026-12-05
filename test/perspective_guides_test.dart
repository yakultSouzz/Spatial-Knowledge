import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/widgets/perspective_guides_overlay.dart';

Widget _wrap(int mode) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 400,
        height: 400,
        child: PerspectiveGuidesOverlay(mode: mode),
      ),
    ),
  );
}

void main() {
  testWidgets('mode 0 não desenha nenhum VP', (tester) async {
    await tester.pumpWidget(_wrap(0));
    expect(find.byKey(const Key('vp_0')), findsNothing);
  });

  testWidgets('mode 1 desenha 1 VP', (tester) async {
    await tester.pumpWidget(_wrap(1));
    expect(find.byKey(const Key('vp_0')), findsOneWidget);
    expect(find.byKey(const Key('vp_1')), findsNothing);
  });

  testWidgets('mode 2 desenha 2 VPs', (tester) async {
    await tester.pumpWidget(_wrap(2));
    expect(find.byKey(const Key('vp_0')), findsOneWidget);
    expect(find.byKey(const Key('vp_1')), findsOneWidget);
    expect(find.byKey(const Key('vp_2')), findsNothing);
  });

  testWidgets('mode 3 desenha 3 VPs', (tester) async {
    await tester.pumpWidget(_wrap(3));
    expect(find.byKey(const Key('vp_0')), findsOneWidget);
    expect(find.byKey(const Key('vp_1')), findsOneWidget);
    expect(find.byKey(const Key('vp_2')), findsOneWidget);
  });

  testWidgets('arrastar VP altera posição sem lançar exceção', (tester) async {
    await tester.pumpWidget(_wrap(1));
    final vp = find.byKey(const Key('vp_0'));
    expect(vp, findsOneWidget);
    await tester.drag(vp, const Offset(50, 20));
    await tester.pump();
    expect(find.byKey(const Key('vp_0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
