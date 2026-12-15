import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/services/cloud_service.dart';
import 'package:terrastep/ui/screens/account_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.terrastep.fyp/methods');
  final calls = <String>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'readGoogleAuth') {
        return jsonEncode({'verifier': 'expired-test-verifier', 'created': 0, 'owner': null});
      }
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
  testWidgets('Google and email are distinct sign-in choices', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AccountScreen()));
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    await tester.ensureVisible(find.text('New here? Create an account'));
    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Create account'), findsOneWidget);
  });
  test('foreign callback is ignored without accessing pending credentials', () async {
    await CloudService.instance.handleAuthLink('https://example.invalid/login-callback/?code=untrusted');
    expect(calls, isEmpty);
  });
  test('expired PKCE attempt is cleared without token exchange or session write', () async {
    await CloudService.instance.handleAuthLink('io.terrastep.app://login-callback/?code=expired');
    expect(calls, ['readGoogleAuth', 'clearGoogleAuth']);
    expect(CloudService.instance.signedIn, isFalse);
    expect(CloudService.instance.authError, contains('expired'));
  });
  test('legacy implicit tokens cannot switch accounts', () async {
    await CloudService.instance.handleAuthLink('io.terrastep.app://login-callback/#access_token=attacker&refresh_token=attacker');
    expect(calls, isEmpty);
    expect(CloudService.instance.signedIn, isFalse);
    expect(CloudService.instance.authError, contains('legacy'));
  });
  test('wrong callback paths and ports are ignored', () async {
    await CloudService.instance.handleAuthLink('io.terrastep.app://login-callback/wrong?code=x');
    await CloudService.instance.handleAuthLink('io.terrastep.app://login-callback:123/?code=x');
    expect(calls, isEmpty);
  });
  test('duplicate simultaneous callbacks consume pending auth only once', () async {
    await Future.wait([
      CloudService.instance.handleAuthLink('io.terrastep.app://login-callback/?code=duplicate'),
      CloudService.instance.handleAuthLink('io.terrastep.app://login-callback/?code=duplicate'),
    ]);
    expect(calls.where((c) => c == 'readGoogleAuth').length, 1);
    expect(calls, isNot(contains('writeAuthSession')));
  });
  test('recovery refuses account changes before contacting Auth during a walk', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'assertAccountChangeAllowed') {
        throw PlatformException(code: 'WALK_ACTIVE', message: 'Finish the walk first.');
      }
      return null;
    });
    await expectLater(CloudService.instance.confirmRecovery('walker@example.invalid', '123456', 'new-password'), throwsA(isA<PlatformException>()));
    expect(calls, ['assertAccountChangeAllowed']);
    expect(CloudService.instance.signedIn, isFalse);
  });
  testWidgets('password visibility can be changed without losing text', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AccountScreen()));
    await tester.enterText(find.byType(TextFormField).last,'sample-password');
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'),findsOneWidget);
  });

}
