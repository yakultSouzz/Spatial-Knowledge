import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/screens/room_screen.dart';

void main() {
  testWidgets('quarto abre, anda e avisa quando está longe', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomScreen()));
    final view = find.byKey(const Key('room_view'));
    expect(view, findsOneWidget);

    await tester.tapAt(tester.getCenter(view));
    await tester.pump();
    expect(find.textContaining('Chegue mais perto'), findsOneWidget);

    await tester.drag(view, const Offset(0, -100));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
