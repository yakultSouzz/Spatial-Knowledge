import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/screens/room_screen.dart';

void main() {
  setUp(RoomScreen.resetSession);

  testWidgets('avisa quando está longe e limpa o aviso ao andar',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    final view = find.byKey(const Key('room_view'));
    expect(view, findsOneWidget);

    await tester.tapAt(tester.getCenter(view));
    await tester.pump();
    expect(find.textContaining('Chegue mais perto'), findsOneWidget);

    await tester.drag(view, const Offset(0, -100));
    await tester.pump();
    expect(find.textContaining('Chegue mais perto'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('troca as medidas do ambiente', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    await tester.tap(find.text('3 × 3 × 2,7 m'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garagem'));
    await tester.pump();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(find.text('3 × 6 × 2,5 m'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cria coluna na planta, toca nela andando e remove',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    await tester.tap(find.text('Planta'));
    await tester.pump();
    final plan = find.byKey(const Key('plan_view'));
    await tester.tapAt(tester.getCenter(plan));
    await tester.pump();
    expect(find.text('Coluna 1 criada.'), findsOneWidget);

    await tester.tap(find.text('Andar'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('room_view'))));
    await tester.pumpAndSettle();
    expect(find.text('Coluna 1'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Planta'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('plan_view'))));
    await tester.pump();
    await tester.tap(find.text('Remover coluna'));
    await tester.pump();
    expect(find.text('Coluna 1 removida.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
