import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/ui/screens/demo_territory_screen.dart';
void main() {
 testWidgets('test mode explains real walk rule and does not invent claims', (tester) async {
  await tester.pumpWidget(const MaterialApp(home:DemoTerritoryScreen()));
  expect(find.text('Supervisor test mode'),findsOneWidget);
  expect(find.textContaining('1 verified moving minute'),findsOneWidget);
  await tester.scrollUntilVisible(find.text('Sync & refresh test territories'), 180);
  expect(find.text('Sync & refresh test territories'),findsOneWidget);
  await tester.scrollUntilVisible(find.textContaining('No test territories loaded'), 180);
  expect(find.textContaining('No test territories loaded'),findsOneWidget);
  expect(find.textContaining('Claimed!'),findsNothing);
 });
}
