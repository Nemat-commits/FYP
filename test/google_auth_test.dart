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
    expect(CloudService.instance.syncError, contains('expired'));
  });
}
