import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terrastep/core/design.dart';
import 'package:terrastep/ui/screens/live_map_screen.dart';
import 'package:terrastep/ui/screens/demo_territory_screen.dart';
import 'package:terrastep/ui/screens/app_updates_screen.dart';
import 'package:terrastep/ui/screens/account_screen.dart';
import 'package:terrastep/ui/screens/league_screen.dart';
import 'package:terrastep/ui/screens/settings_screen.dart';
import 'package:terrastep/ui/screens/user_screen.dart';

void main() {
  testWidgets('render real guest screens without invented activity', (tester) async {
    // Flutter tests use Ahem by default. Load the pinned SDK's real fonts so
    // previews show actual UI text/icons rather than misleading glyph boxes.
    await tester.runAsync(() async {
      var root = Platform.environment['FLUTTER_ROOT'];
      var ancestor = File(Platform.resolvedExecutable).parent;
      while (root == null && ancestor.path != ancestor.parent.path) {
        if (File('${ancestor.path}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf').existsSync()) root = ancestor.path;
        ancestor = ancestor.parent;
      }
      if (root == null) throw StateError('Cannot locate the pinned Flutter SDK fonts; set FLUTTER_ROOT.');
      final fonts = '$root/bin/cache/artifacts/material_fonts';
      final text = FontLoader('Roboto');
      for (final name in ['Roboto-Regular.ttf','Roboto-Bold.ttf']) {
        text.addFont(File('$fonts/$name').readAsBytes().then((b)=>ByteData.sublistView(b)));
      }
      await text.load();
      final icons=FontLoader('MaterialIcons')..addFont(File('$fonts/MaterialIcons-Regular.otf').readAsBytes().then((b)=>ByteData.sublistView(b)));
      await icons.load();
    });
    tester.view.physicalSize=const Size(390,844);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    const channel=MethodChannel('com.terrastep.fyp/methods');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async => call.method=='getSavedSessions'?<dynamic>[]:null);
    addTearDown(()=>TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,null));
    const events = MethodChannel('com.terrastep.fyp/telemetry');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(events, (_) async => null);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(events, null));
    final pages=<String,Widget>{'app-updates':const AppUpdatesScreen(),'supervisor-test':const DemoTerritoryScreen(),'start-layout':const LiveMapScreen(mapOverride: ColoredBox(color: Color(0xFF293A32))),'me':const UserScreen(active:true),'league':const LeagueScreen(),'account':const AccountScreen(),'settings':const SettingsScreen()};
    for(final entry in pages.entries){
      final key=GlobalKey();
      await tester.pumpWidget(MaterialApp(theme:AppAppearance.theme(Brightness.dark),home:RepaintBoundary(key:key,child:entry.value)));
      await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
      await tester.runAsync(() async {
        final boundary=key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image=await boundary.toImage(pixelRatio:2);
        final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
        await Directory('previews').create(recursive:true);
        await File('previews/${entry.key}.png').writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
