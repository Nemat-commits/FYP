import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/ui/screens/territory_screen.dart';
void main() {
 testWidgets('territory screen has clear controls without testing jargon', (tester) async {
  await tester.pumpWidget(const MaterialApp(home:TerritoryScreen()));
  expect(find.text('Claim territory'),findsOneWidget);
  expect(find.textContaining('Supervisor'),findsNothing);
  expect(find.textContaining('test mode'),findsNothing);
  await tester.scrollUntilVisible(find.text('Sync & refresh'), 180);
  expect(find.text('Sync & refresh'),findsOneWidget);
  await tester.scrollUntilVisible(find.textContaining('No territories yet'), 180);
  expect(find.textContaining('No territories yet'),findsOneWidget);
  expect(find.textContaining('Claimed!'),findsNothing);
 });
}
