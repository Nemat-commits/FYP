import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/ui/screens/app_updates_screen.dart';
void main() {
 TestWidgetsFlutterBinding.ensureInitialized();
 const channel=MethodChannel('com.terrastep.fyp/methods');
 final calls=<String>[];
 setUp(() {
  calls.clear();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {
   calls.add(call.method);
   if(call.method=='checkAppUpdate') return {'currentVersion':'0.4.4','currentCode':44,'latestVersion':'0.4.5+45','available':true,'releaseNotes':'Improved update review and safer downloads.'};
   if(call.method=='installAppUpdate') return {'permissionRequired':true};
   return {'ready':true};
  });
 });
 tearDown(()=>TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,null));
 testWidgets('checks never download or install without separate user actions',(tester) async {
  await tester.pumpWidget(const MaterialApp(home:AppUpdatesScreen()));
  expect(calls,isEmpty);
  await tester.tap(find.text('Check for updates'));await tester.pumpAndSettle();
  expect(calls,['checkAppUpdate']);
  await tester.ensureVisible(find.text('Download & verify APK'));
  await tester.tap(find.text('Download & verify APK'));await tester.pumpAndSettle();
  expect(find.text('Update to 0.4.5+45?'),findsOneWidget);
  expect(find.text('Improved update review and safer downloads.'),findsOneWidget);
  await tester.tap(find.text('Download update'));await tester.pumpAndSettle();
  expect(calls,['checkAppUpdate','prepareAppUpdate']);
  await tester.ensureVisible(find.text('Open Android installer'));
  await tester.tap(find.text('Open Android installer'));await tester.pumpAndSettle();
  expect(calls.last,'installAppUpdate');
  expect(find.textContaining('Allow updates from Terrastep'),findsOneWidget);
 });
 testWidgets('signing mismatch displays error and does not offer install',(tester) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {
   if(call.method=='checkAppUpdate')return {'currentVersion':'0.4.4','currentCode':44,'latestVersion':'0.4.5+45','available':true,'releaseNotes':'Improved update review and safer downloads.'};
   throw PlatformException(code:'APP_UPDATE',message:'Different signing key. Nothing was deleted.');
  });
  await tester.pumpWidget(const MaterialApp(home:AppUpdatesScreen()));
  await tester.tap(find.text('Check for updates'));await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Download & verify APK'));
  await tester.tap(find.text('Download & verify APK'));await tester.pumpAndSettle();
  expect(find.text('Update to 0.4.5+45?'),findsOneWidget);
  expect(find.text('Improved update review and safer downloads.'),findsOneWidget);
  await tester.tap(find.text('Download update'));await tester.pumpAndSettle();
  expect(find.textContaining('Nothing was deleted'),findsOneWidget);
  expect(find.text('Open Android installer'),findsNothing);
 });
 testWidgets('declining release review never downloads',(tester) async {
  await tester.pumpWidget(const MaterialApp(home:AppUpdatesScreen()));
  await tester.tap(find.text('Check for updates'));await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Download & verify APK'));
  await tester.tap(find.text('Download & verify APK'));await tester.pumpAndSettle();
  await tester.tap(find.text('Not now'));await tester.pumpAndSettle();
  expect(calls,['checkAppUpdate']);
 });
 testWidgets('offline error is recoverable and never offers install',(tester) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call) async {
   throw PlatformException(code:'APP_UPDATE',message:'Offline. Retry later.');
  });
  await tester.pumpWidget(const MaterialApp(home:AppUpdatesScreen()));
  await tester.tap(find.text('Check for updates'));await tester.pumpAndSettle();
  expect(find.text('Offline. Retry later.'),findsOneWidget);
  expect(find.text('Open Android installer'),findsNothing);
  await tester.tap(find.text('Check for updates'));await tester.pumpAndSettle();
  expect(find.text('Offline. Retry later.'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });
}
