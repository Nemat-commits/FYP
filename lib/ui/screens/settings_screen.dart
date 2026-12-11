import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/design.dart';
import '../../services/cloud_service.dart';
import '../../services/native_tracker_bridge.dart';
import 'account_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override State<SettingsScreen> createState() => _SettingsScreenState();
}
class _SettingsScreenState extends State<SettingsScreen> {
  final cloud = CloudService.instance;
  bool _busy = false;
  String? _message;
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() { _busy = true; _message = null; });
    try { await action(); } catch (e) { if (mounted) setState(() => _message = e.toString()); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _editProfile() async {
    await _run(() async {
      await cloud.loadProfile();
      if (!mounted) return;
      final name = TextEditingController(text: cloud.profile?['nickname'] as String? ?? 'Walker');
      final goal = TextEditingController(text: cloud.profile?['daily_goal']?.toString() ?? '');
      final weight = TextEditingController(text: cloud.profile?['weight_kg']?.toString() ?? '');
      final form = GlobalKey<FormState>();
      final patch = await showDialog<Map<String,dynamic>>(context: context,builder: (ctx) => AlertDialog(
        title: const Text('Your walking profile'),content: SingleChildScrollView(child: Form(key: form,child: Column(mainAxisSize: MainAxisSize.min,children: [
          TextFormField(controller: name,maxLength: 32,decoration: const InputDecoration(labelText: 'Nickname'),validator: (s) => (s?.trim().length ?? 0)<2 ? 'Use 2–32 characters' : null),
          const SizedBox(height: 12),TextFormField(controller: goal,keyboardType: TextInputType.number,decoration: const InputDecoration(labelText: 'Daily step goal (optional)'),validator: (s) => s!.isEmpty || (int.tryParse(s) != null && int.parse(s)>=1000 && int.parse(s)<=50000) ? null : 'Choose 1,000–50,000'),
          const SizedBox(height: 12),TextFormField(controller: weight,keyboardType: const TextInputType.numberWithOptions(decimal: true),decoration: const InputDecoration(labelText: 'Weight in kg (optional, private)'),validator: (s) => s!.isEmpty || (double.tryParse(s) != null && double.parse(s)>=25 && double.parse(s)<=350) ? null : 'Choose 25–350 kg'),
        ]))),actions: [TextButton(onPressed: () => Navigator.pop(ctx),child: const Text('Cancel')),
          FilledButton(onPressed: () { if(form.currentState!.validate()) Navigator.pop(ctx,{'nickname':name.text.trim(),'daily_goal':int.tryParse(goal.text),'weight_kg':double.tryParse(weight.text)}); },child: const Text('Save'))]));
      // Dialog routes animate out after their Future resolves.
      Future<void>.delayed(const Duration(seconds: 1),() { name.dispose(); goal.dispose(); weight.dispose(); });
      if (patch != null) await cloud.updateProfile(patch);
    });
  }
  Future<void> _competition(bool enabled) async {
    if (!enabled) { await cloud.updateProfile({'competition_opt_in':false}); return; }
    if (!mounted) return;
    final accepted = await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(
      title: const Text('Join the adult pilot?'),content: const Text('I am 18 or older. I understand my nickname and delayed territory results may be visible to other participants. Exact routes and live locations stay private. Competition is only enabled in reviewed Abbottabad cells. Walking more than the daily cap gives no ranked advantage. I can leave at any time.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Not now')),
        FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('I confirm & join'))]));
    if (accepted == true) await cloud.updateProfile({'adult_confirmed':true,'competition_opt_in':true});
  }
  Future<void> _zones() async {
    await _run(() async {
      final zones = await cloud.privacyZones();
      if (!mounted) return;
      await Navigator.push(context,MaterialPageRoute<void>(builder: (_) => _PrivacyZones(initial: zones)));
    });
  }
  Future<void> _delete() async {
    final confirm = TextEditingController();
    final yes = await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(
      title: const Text('Permanently delete account?'),content: Column(mainAxisSize: MainAxisSize.min,children: [
        const Text('This removes your cloud identity, private activity, reports, blocks, privacy zones and competitive data. All walks and GPX files stored inside this app on this phone are also deleted, including guest history. Export first. Copies you exported outside the app cannot be removed automatically. Type DELETE to continue.'),
        const SizedBox(height: 16),TextField(controller: confirm,decoration: const InputDecoration(labelText: 'DELETE')),
      ]),actions: [TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Cancel')),
        TextButton(onPressed: () { if(confirm.text=='DELETE') Navigator.pop(ctx,true); },child: const Text('Delete permanently'))]));
    Future<void>.delayed(const Duration(seconds: 1),confirm.dispose);
    if (yes == true) await _run(() async { await cloud.deleteAccount(); if (mounted) setState(() => _message='Account deleted.'); });
  }
  @override Widget build(BuildContext context) => AnimatedBuilder(animation: cloud,builder: (context,_) => Scaffold(
    appBar: AppBar(title: const Text('Settings & privacy')),
    body: ListView(padding: const EdgeInsets.all(20),children: [
      const PageIntro(eyebrow: 'Your pace. Your privacy.',title: 'Make it yours.',subtitle: 'A walking companion, not another reason to rush.'),
      if (_busy) const LinearProgressIndicator(),
      if (_message != null) Padding(padding: const EdgeInsets.all(12),child: Text(_message!)),
      GlassPanel(child: Column(children: [
        ListTile(contentPadding: EdgeInsets.zero,leading: const Icon(Icons.palette_outlined),title: const Text('Appearance'),subtitle: const Text('Readable outdoors. Respects reduced motion.')),
        ValueListenableBuilder<ThemeMode>(valueListenable: AppAppearance.mode,builder: (_,mode,__) => DropdownButtonFormField<ThemeMode>(value: mode,
          decoration: const InputDecoration(labelText: 'Theme'),items: ThemeMode.values.map((m) => DropdownMenuItem(value:m,child:Text(m.name))).toList(),onChanged: (m) { if(m!=null) AppAppearance.setMode(m); })),
      ])),const SizedBox(height: 16),
      Card(child: Column(children: [
        ListTile(leading: const Icon(Icons.person_outline),title: Text(cloud.email ?? 'Private on this phone'),subtitle: Text(cloud.signedIn ? 'Email account • private fitness' : 'Sign in to back up new walks'),
          onTap: _busy ? null : () async { await Navigator.push(context,MaterialPageRoute<void>(builder: (_) => const AccountScreen())); if(mounted) setState((){}); }),
        if(cloud.signedIn) ...[
          ListTile(leading: const Icon(Icons.edit_outlined),title: const Text('Nickname, goal & weight'),onTap: _busy ? null : _editProfile),
          SwitchListTile(title: const Text('Local competition'),subtitle: const Text('Separate opt-in. Adults only. No public routes.'),value: cloud.ranked,onChanged: _busy ? null : (v) => _run(() => _competition(v))),
          ListTile(leading: const Icon(Icons.shield_outlined),title: const Text('Private exclusion zones'),subtitle: const Text('Suggested radius: 300 m around sensitive places'),onTap: _busy ? null : _zones),
          ListTile(leading: const Icon(Icons.sync),title: const Text('Sync saved walks'),subtitle: Text(cloud.syncError ?? 'Account-bound, retry-safe upload. Local originals remain.'),onTap: _busy ? null : () => _run(cloud.sync)),
          ListTile(leading: const Icon(Icons.file_download_outlined),title: const Text('Export my cloud data'),onTap: _busy ? null : () => _run(() async { final text=await cloud.exportAccount(); await Share.share(text,subject:'Terrastep private account export'); })),
          ListTile(leading: const Icon(Icons.logout),title: const Text('Sign out'),onTap: _busy ? null : () => _run(cloud.signOut)),
          ListTile(leading: const Icon(Icons.delete_forever_outlined),title: const Text('Delete account & app history'),onTap: _busy ? null : _delete),
        ],
      ])),
      Card(child: Column(children: [
        ListTile(leading: const Icon(Icons.health_and_safety_outlined),title: const Text('Safety, privacy & game rules'),onTap: () => showDialog<void>(context: context,builder: (ctx) => AlertDialog(title: const Text('Walk safely. Rest freely.'),
          content: const SingleChildScrollView(child: Text('Start, pause and finish walks explicitly. Location is used while previewing the map or recording your walk. A visible notification accompanies recording.\n\nFitness history is private. Only new walks started while signed in are bound to that account. Offline walks remain on-device until you reconnect. Start online with competition enabled to receive a ranked ticket; otherwise the walk is personal fitness only.\n\nRules v1: 1 point per verified moving minute; 6 points per cell per day, 45 per person per day (Asia/Karachi). Scores decay over 7 days. Seasons last 28 days, with a 24-hour upload grace. Speed and body weight do not multiply points. Public results are delayed at least 30 minutes.\n\nExact evidence is processed transiently by the referee, not stored on the server. Local routes remain until you delete app history. Public territory can still suggest places you visit: use exclusion zones or leave competition.\n\nTerritory grants no rights to land. Avoid roads, homes, restricted areas and unsafe places. Do not use the map while crossing roads. No health or anti-cheat guarantees. Report unsafe cells through support.\n\nTo report or block a player, open their League entry. Operators review reports in Supabase player_reports. Contact your pilot organizer for help or an appeal.')),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Understood'))]))),
        ListTile(leading: const Icon(Icons.monitor_heart_outlined),title: const Text('Tracking diagnostics'),onTap: _busy ? null : () => _run(() async {
          final d=await NativeTrackerBridge.getDiagnostics(); if(!mounted) return;
          await showDialog<void>(context: context,builder:(ctx)=>AlertDialog(title:const Text('Device diagnostics'),content:SingleChildScrollView(child:SelectableText(const JsonEncoder.withIndent('  ').convert(d))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));
        })),
      ])),
    ]),
  ));
}

class _PrivacyZones extends StatefulWidget {
  final List<dynamic> initial;
  const _PrivacyZones({required this.initial});
  @override State<_PrivacyZones> createState()=>_PrivacyZonesState();
}
class _PrivacyZonesState extends State<_PrivacyZones> {
  late List<dynamic> zones=widget.initial;
  final lat=TextEditingController(),lon=TextEditingController(),radius=TextEditingController(text:'300');
  final form=GlobalKey<FormState>();
  bool busy=false; String? error;
  @override void dispose(){lat.dispose();lon.dispose();radius.dispose();super.dispose();}
  Future<void> run(Future<void> Function() action) async {
    setState((){busy=true;error=null;});
    try{await action();final list=await CloudService.instance.privacyZones();if(mounted)setState(()=>zones=list);}
    catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Exclusion zones')),body:ListView(padding:const EdgeInsets.all(20),children:[
    const Text('No ranked credit is awarded within these circles. Existing public results are not retroactively hidden. Leave competition to hide your public identity. Coordinates stay private.'),const SizedBox(height:16),
    if(error!=null)Text(error!),if(busy)const LinearProgressIndicator(),
    ...zones.map((z)=>Card(child:ListTile(title:Text('${z['radius_m']} m exclusion'),subtitle:Text('${z['latitude']}, ${z['longitude']}'),trailing:IconButton(tooltip:'Delete zone',icon:const Icon(Icons.delete_outline),onPressed:busy?null:()=>run(()=>CloudService.instance.deleteZone(z['id'] as String)))))),
    Form(key:form,child:Column(children:[
      TextFormField(controller:lat,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Latitude'),validator:(s){final n=double.tryParse(s??'');return n!=null&&n.isFinite&&n>=-90&&n<=90?null:'Enter −90 to 90';}),const SizedBox(height:12),
      TextFormField(controller:lon,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Longitude'),validator:(s){final n=double.tryParse(s??'');return n!=null&&n.isFinite&&n>=-180&&n<=180?null:'Enter −180 to 180';}),const SizedBox(height:12),
      TextFormField(controller:radius,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Radius in meters'),validator:(s){final n=int.tryParse(s??'');return n!=null&&n>=100&&n<=5000?null:'Enter 100–5,000';}),const SizedBox(height:16),
      FilledButton.icon(onPressed:busy?null:(){if(form.currentState!.validate())run(()=>CloudService.instance.addZone(double.parse(lat.text),double.parse(lon.text),int.parse(radius.text)));},icon:const Icon(Icons.add_location_alt_outlined),label:const Text('Add private zone')),
    ])),
  ]));
}
