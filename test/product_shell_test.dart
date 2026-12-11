import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/core/design.dart';
import 'package:terrastep/services/cloud_service.dart';
import 'package:terrastep/ui/screens/account_screen.dart';
import 'package:terrastep/ui/screens/league_screen.dart';

void main() {
  test('sync summary keeps units and UTC dates, and excludes raw coordinates', () {
    final p=CloudService.activityPayload({
      'sessionId':'walk','title':'A walk','startTimeUtcMs':0,'endTimeUtcMs':60000,
      'movingDurationMs':59000,'totalDistanceMeters':42.5,'totalSteps':70,
      'points':[{'lat':34.1,'lon':73.2}],
    },'owner');
    expect(p['user_id'],'owner');
    expect(p['active_seconds'],59);
    expect(p['distance_m'],42.5);
    expect(p['started_at'],'1970-01-01T00:00:00.000Z');
    expect(p.containsKey('points'),false);
  });
  testWidgets('account validates before issuing network requests', (tester) async {
    await tester.pumpWidget(MaterialApp(theme:AppAppearance.theme(Brightness.dark),home:const AccountScreen()));
    await tester.tap(find.widgetWithText(FilledButton,'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'),findsOneWidget);
    expect(find.text('Use at least 8 characters'),findsOneWidget);
  });
  testWidgets('league has honest guest state, not fabricated winners', (tester) async {
    await tester.pumpWidget(MaterialApp(theme:AppAppearance.theme(Brightness.dark),home:const LeagueScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Your next chapter starts here'),findsOneWidget);
    expect(find.textContaining('Pine Crest'),findsNothing);
    expect(find.textContaining('Marketplace'),findsNothing);
  });
  testWidgets('glass respects reduced motion and large text in both themes', (tester) async {
    for(final brightness in Brightness.values) {
      await tester.pumpWidget(MaterialApp(theme:AppAppearance.theme(brightness),home:const MediaQuery(
        data:MediaQueryData(disableAnimations:true,textScaler:TextScaler.linear(2)),
        child:Scaffold(body:SingleChildScrollView(child:GlassPanel(child:PageIntro(eyebrow:'Private fitness',title:'Every walk matters.',subtitle:'Your pace is enough.')))),
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
      expect(find.byType(BackdropFilter),findsNothing);
    }
  });
}
