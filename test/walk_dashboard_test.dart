import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/core/design.dart';
import 'package:terrastep/ui/widgets/walk_dashboard.dart';

void main() {
  Widget dashboard({String status = 'IDLE', bool busy = false, VoidCallback? start, VoidCallback? finish}) =>
    WalkDashboard(status: status, steps: 1200, distanceMeters: 856, activeMs: 125000,
      busy: busy, signal: 'GPS ±5 m', onStart: start ?? () {}, onPause: () {}, onFinish: finish ?? () {});

  testWidgets('Start responds locally with no explanatory note', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: dashboard(start: () => taps++))));
    await tester.tap(find.text('Start walk'));
    expect(taps, 1);
    expect(find.textContaining('Ranked credit'), findsNothing);
    expect(find.text('0.86'), findsOneWidget);
    expect(find.text('02:05'), findsOneWidget);
  });

  testWidgets('Finish is a direct action without a confirmation or saved sheet', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: dashboard(status: 'RECORDING', finish: () => taps++))));
    await tester.tap(find.text('Finish'));
    await tester.pump();
    expect(taps, 1);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('save in progress blocks duplicate actions and shows feedback', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: dashboard(status: 'RECORDING', busy: true, finish: () => taps++))));
    await tester.tap(find.text('Saving…'));
    expect(taps, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('metrics and controls fit narrow, landscape and large text in both themes', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final size in [const Size(320, 640), const Size(780, 360)]) {
      tester.view.physicalSize = size;
      for (final brightness in Brightness.values) {
        for (final status in ['IDLE', 'RECORDING', 'PAUSED']) {
          await tester.pumpWidget(MaterialApp(theme: AppAppearance.theme(brightness), home: MediaQuery(
            data: MediaQueryData(size: size, textScaler: const TextScaler.linear(2), disableAnimations: true),
            child: Scaffold(body: SingleChildScrollView(child: dashboard(status: status))),
          )));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$size / $brightness / $status');
        }
      }
    }
  });

  testWidgets('map buttons have 48dp hit targets, selected state and immediate callback', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MapControlButton(
      tooltip: 'Territory', icon: Icons.hexagon_outlined, selected: true, onPressed: () => taps++))));
    final button = find.byType(IconButton);
    expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await tester.tap(find.byTooltip('Territory'));
    expect(taps, 1);
    expect(tester.widget<IconButton>(button).isSelected, isTrue);
  });
}
