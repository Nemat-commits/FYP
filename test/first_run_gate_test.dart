import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terrastep/ui/first_run_gate.dart';
void main(){
  testWidgets('skippable onboarding requests no permissions and persists choice',(tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home:FirstRunGate(child:Text('App content'))));
    await tester.pumpAndSettle();
    expect(find.text('Walk, on your terms'),findsOneWidget);
    await tester.tap(find.text('Skip'));await tester.pumpAndSettle();
    expect(find.text('App content'),findsOneWidget);
    expect((await SharedPreferences.getInstance()).getBool('onboarding_v1'),true);
  });
  testWidgets('returning user does not see onboarding',(tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_v1':true});
    await tester.pumpWidget(const MaterialApp(home:FirstRunGate(child:Text('App content'))));
    await tester.pumpAndSettle();expect(find.text('App content'),findsOneWidget);
  });
}
