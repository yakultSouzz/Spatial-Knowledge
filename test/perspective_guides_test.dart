import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/widgets/perspective_guides_overlay.dart';

Widget _wrap(
  int mode, {
  List<Offset> initialVps = const <Offset>[],
  void Function(int mode, List<Offset> vps)? onChanged,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 400,
        height: 400,
        child: PerspectiveGuidesOverlay(
          mode: mode,
          initialVps: initialVps,
          onChanged: onChanged,
        ),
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

  testWidgets('callback recebe VPs ao terminar o arraste', (tester) async {
    final calls = <List<Offset>>[];
    await tester.pumpWidget(
      _wrap(
        2,
        initialVps: const [Offset(0.2, 0.3), Offset(0.8, 0.3)],
        onChanged: (mode, vps) => calls.add(vps),
      ),
    );
    expect(find.byKey(const Key('vp_1')), findsOneWidget);

    await tester.drag(find.byKey(const Key('vp_0')), const Offset(40, 0));
    await tester.pump();

    expect(calls, isNotEmpty);
    final vps = calls.last;
    expect(vps.length, 2);
    expect(vps[0].dx, closeTo(0.3, 0.01));
    expect(vps[1].dx, closeTo(0.8, 0.01));
    expect(vps[1].dy, closeTo(vps[0].dy, 1e-9));
  });

  testWidgets('callback é chamado ao trocar o modo', (tester) async {
    final modes = <int>[];
    await tester.pumpWidget(
      _wrap(1, onChanged: (mode, vps) => modes.add(mode)),
    );
    await tester.pumpWidget(
      _wrap(2, onChanged: (mode, vps) => modes.add(mode)),
    );
    await tester.pump();

    expect(modes, contains(2));
    expect(find.byKey(const Key('vp_1')), findsOneWidget);
  });
}
