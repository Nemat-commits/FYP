import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/ui/screens/live_map_screen.dart';
import 'package:terrastep/core/design.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const methods = MethodChannel('com.terrastep.fyp/methods');
  const events = MethodChannel('com.terrastep.fyp/telemetry');
  final calls = <String>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call.method);
      return <String, dynamic>{};
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(events, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(methods, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(events, null);
  });
  Widget screen() => MaterialApp(theme: AppAppearance.theme(Brightness.dark),
    home: const LiveMapScreen(mapOverride: ColoredBox(color: Colors.black)));

  testWidgets('hex control opens immediately and explains guest state instead of silently doing nothing', (tester) async {
    await tester.pumpWidget(screen());
    await tester.tap(find.byTooltip('Territory'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to view published territory.'), findsOneWidget);
    expect(find.text('Show territory on map'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.textContaining('Ranked credit needs'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('real Finish handler saves locally without confirmation, note or summary', (tester) async {
    await tester.pumpWidget(screen());
    await tester.pump();
    // Synthetic telemetry is confined to this test; no saved walk is fabricated.
    tester.binding.defaultBinaryMessenger.handlePlatformMessage('com.terrastep.fyp/telemetry',
      const StandardMethodCodec().encodeSuccessEnvelope({'status': 'RECORDING', 'steps': 42}), (_) {});
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c == 'finishWalk').length, 1);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Start walk'), findsOneWidget);
    expect(find.text('Walk saved'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('full walking screen has no overlay overflow in narrow and landscape layouts', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in [const Size(320, 568), const Size(780, 360)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Territory'), findsOneWidget);
      expect(find.text('Start walk'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
