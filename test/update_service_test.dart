import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/services/update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.terrastep.fyp/methods');
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  for (final status in ['RECORDING', 'PAUSED', 'SAVING', 'IDLE']) {
    testWidgets('launch check respects $status without downloading', (tester) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'getDiagnostics') return {'status': status};
        return {'available': true, 'latestVersion': '0.4.6+46'};
      });
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (ctx) {
        context = ctx;
        return const Text('Walk');
      }))));
      await UpdateService.notifyIfAvailable(context);
      await tester.pump();
      expect(calls.map((c) => c.method).toList(),
          status == 'IDLE' ? ['getDiagnostics', 'checkAppUpdate'] : ['getDiagnostics']);
      if (status == 'IDLE') {
        expect(calls.last.arguments, {'automatic': true});
        expect(find.text('Terrastep 0.4.6+46 is available'), findsOneWidget);
      }
      expect(calls.any((c) => c.method == 'prepareAppUpdate' || c.method == 'installAppUpdate'), isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('offline launch never interrupts the app', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: 'OFFLINE'));
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (ctx) {
      context = ctx;
      return const Text('Walk');
    }))));
    await UpdateService.notifyIfAvailable(context);
    expect(find.text('Walk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
