import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/design.dart';
import '../../services/cloud_service.dart';
import '../../services/native_tracker_bridge.dart';
import 'account_screen.dart';
import 'app_updates_screen.dart';
import 'demo_territory_screen.dart';
import 'private_zone_picker.dart';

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
      var avatar = cloud.profile?['avatar'] as String? ?? 'forest';
      var ageBand = cloud.profile?['age_band'] as String? ?? 'unspecified';
      final form = GlobalKey<FormState>();
      final patch = await showDialog<Map<String,dynamic>>(context: context,builder: (ctx) => AlertDialog(
        title: const Text('Your walking profile'),content: SingleChildScrollView(child: Form(key: form,child: Column(mainAxisSize: MainAxisSize.min,children: [
          TextFormField(controller: name,maxLength: 32,decoration: const InputDecoration(labelText: 'Nickname'),validator: (s) => (s?.trim().length ?? 0)<2 ? 'Use 2–32 characters' : null),
          const SizedBox(height:12),DropdownButtonFormField<String>(isExpanded:true,value:avatar,decoration:const InputDecoration(labelText:'Avatar palette'),items:['forest','river','sunrise'].map((v)=>DropdownMenuItem(value:v,child:Row(mainAxisSize:MainAxisSize.min,children:[CircleAvatar(radius:7,backgroundColor:avatarColor(v)),const SizedBox(width:8),Text('${v[0].toUpperCase()}${v.substring(1)}')]))).toList(),onChanged:(v){if(v!=null)avatar=v;}),
          const SizedBox(height: 12),TextFormField(controller: goal,keyboardType: TextInputType.number,decoration: const InputDecoration(labelText: 'Daily step goal (optional)'),validator: (s) => s!.isEmpty || (int.tryParse(s) != null && int.parse(s)>=1000 && int.parse(s)<=50000) ? null : 'Choose 1,000–50,000'),
          const SizedBox(height:12),DropdownButtonFormField<String>(isExpanded:true,value:ageBand,decoration:const InputDecoration(labelText:'Calorie model age band (optional)'),items:const [DropdownMenuItem(value:'unspecified',child:Text('Not provided — hide calories')),DropdownMenuItem(value:'19_59',child:Text('19–59 years')),DropdownMenuItem(value:'other',child:Text('Other — hide calories'))],onChanged:(v){if(v!=null)ageBand=v;}),
          const SizedBox(height: 12),TextFormField(controller: weight,keyboardType: const TextInputType.numberWithOptions(decimal: true),decoration: const InputDecoration(labelText: 'Weight in kg (optional, private)'),validator: (s) => s!.isEmpty || (double.tryParse(s) != null && double.parse(s)>=25 && double.parse(s)<=350) ? null : 'Choose 25–350 kg'),
        ]))),actions: [TextButton(onPressed: () => Navigator.pop(ctx),child: const Text('Cancel')),
          FilledButton(onPressed: () { if(form.currentState!.validate()) Navigator.pop(ctx,{'nickname':name.text.trim(),'daily_goal':int.tryParse(goal.text),'weight_kg':double.tryParse(weight.text),'avatar':avatar,'age_band':ageBand=='unspecified'?null:ageBand}); },child: const Text('Save'))]));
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
  Future<void> _territories() async {
    final rows=await cloud.rpc('my_territories') as List;
    if(!mounted)return;
    final selected=await showModalBottomSheet<Map<String,dynamic>>(context:context,builder:(ctx)=>SafeArea(child:ListView(shrinkWrap:true,children:[
      const ListTile(title:Text('Your verified territory'),subtitle:Text('Naming changes are also delayed publicly.')),
      if(rows.isEmpty)const ListTile(title:Text('No owned cells yet.'),subtitle:Text('Only the server can award reviewed pilot territory.')),
      ...rows.map((dynamic row)=>ListTile(leading:CircleAvatar(backgroundColor:avatarColor(row['color'] as String?),child:const Icon(Icons.hexagon_outlined,color:Colors.white)),title:Text(row['name'] as String),subtitle:Text(row['cell_id'] as String),onTap:()=>Navigator.pop(ctx,Map<String,dynamic>.from(row as Map)))),
    ])));
    if(selected==null||!mounted)return;
    final name=TextEditingController(text:selected['name'] as String);
    var color=selected['color'] as String;
    final patch=await showDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Name your territory'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:name,maxLength:32,decoration:const InputDecoration(labelText:'Name (2–32 characters)')),const SizedBox(height:12),
      DropdownButtonFormField<String>(isExpanded:true,value:color,decoration:const InputDecoration(labelText:'Color'),items:['forest','river','sunrise'].map((v)=>DropdownMenuItem(value:v,child:Row(mainAxisSize:MainAxisSize.min,children:[CircleAvatar(radius:7,backgroundColor:avatarColor(v)),const SizedBox(width:8),Text('${v[0].toUpperCase()}${v.substring(1)}')]))).toList(),onChanged:(v){if(v!=null)color=v;}),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:(){if(name.text.trim().length>=2)Navigator.pop(ctx,{'p_cell_id':selected['cell_id'],'p_name':name.text.trim(),'p_color':color});},child:const Text('Save'))]));
    Future<void>.delayed(const Duration(seconds:1),name.dispose);
    if(patch!=null)await cloud.rpc('customize_territory',patch);
  }
  Future<void> _blocked() async {
    final list = await cloud.getBlockedPlayers();
    if (!mounted) return;
    final id=await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:ListView(shrinkWrap:true,children:[
      const ListTile(title:Text('Blocked players'),subtitle:Text('Blocked identities are hidden in both directions.')),
      if(list.isEmpty)const ListTile(title:Text('No blocked players.')),
      ...list.map((row)=>ListTile(title:Text('Player ${(row['blocked_id'] as String).substring(0,8)}'),trailing:TextButton(child:const Text('Unblock'),onPressed:()async{
        Navigator.pop(ctx,row['blocked_id'] as String);
      }))),
    ])));
    if(id!=null)await cloud.unblock(id);
  }
  Future<void> _safetyReport() async {
    final text=TextEditingController();
    final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Report a safety concern'),content:TextField(controller:text,maxLength:2000,maxLines:5,decoration:const InputDecoration(labelText:'Area/cell and concern',hintText:'Do not include a private home address.')),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
      FilledButton(onPressed:(){if(text.text.trim().length>=5)Navigator.pop(ctx,text.text.trim());},child:const Text('Send to pilot organizer'))]));
    Future<void>.delayed(const Duration(seconds:1),text.dispose);
    if(result!=null)await cloud.report(null,'Safety concern: $result');
  }
  Future<void> _clearLocal() async {
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete this account’s local walks?'),content:const Text('This finishes any active recording and deletes local walks and GPX files belonging to the current account (or guest history when signed out). Other accounts’ originals are retained. Unsynced walks for this account will be lost. Cloud backups and files exported outside the app are unchanged. Export anything important first.'),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete local history'))]));
    if(yes==true)await _run(cloud.clearLocalHistory);
  }
  Future<void> _delete() async {
    final confirm = TextEditingController();
    final yes = await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(
      title: const Text('Permanently delete account?'),content: Column(mainAxisSize: MainAxisSize.min,children: [
        const Text('This removes your cloud identity, private activity, reports, blocks, privacy zones and competitive data. This account’s local walks and GPX files are also deleted. Guest history and other accounts’ originals are retained. Export first. Copies you exported outside the app cannot be removed automatically. Type DELETE to continue.'),
        const SizedBox(height: 16),TextField(controller: confirm,decoration: const InputDecoration(labelText: 'DELETE')),
      ]),actions: [TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Cancel')),
        TextButton(onPressed: () { if(confirm.text=='DELETE') Navigator.pop(ctx,true); },child: const Text('Delete permanently'))]));
    Future<void>.delayed(const Duration(seconds: 1),confirm.dispose);
    if (yes == true) await _run(() async { await cloud.deleteAccount(); if (mounted) setState(() => _message='Account deleted.'); });
  }
  @override Widget build(BuildContext context) => AnimatedBuilder(animation: cloud,builder: (context,_) => Scaffold(
    appBar: AppBar(title: const Text('Settings & privacy')),
    body: ListView(padding: const EdgeInsets.all(20),children: [
      Text('Appearance',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:12),
      if (_busy) const LinearProgressIndicator(),
      if (_message != null) Padding(padding: const EdgeInsets.all(12),child: Text(_message!)),
      GlassPanel(child: Column(children: [
        ListTile(contentPadding: EdgeInsets.zero,leading: const Icon(Icons.palette_outlined),title: const Text('Appearance'),subtitle: const Text('Readable outdoors. Respects reduced motion.')),
        ValueListenableBuilder<ThemeMode>(valueListenable: AppAppearance.mode,builder: (_,mode,__) => DropdownButtonFormField<ThemeMode>(isExpanded:true,value: mode,
          decoration: const InputDecoration(labelText: 'Theme'),items: ThemeMode.values.map((m) => DropdownMenuItem(value:m,child:Text(switch(m){ThemeMode.dark=>'Dark',ThemeMode.light=>'Light',ThemeMode.system=>'System default'}))).toList(),onChanged: (m) { if(m!=null) AppAppearance.setMode(m); })),
      ])),const SizedBox(height: 16),
      Card(child: Column(children: [
        ListTile(leading: const Icon(Icons.person_outline),title: Text(cloud.email ?? 'Private on this phone'),subtitle: Text(cloud.signedIn ? 'Email account • private fitness' : 'Sign in to back up new walks'),
          onTap: _busy ? null : () async { if(cloud.signedIn){await _editProfile();return;} await Navigator.push(context,MaterialPageRoute<void>(builder: (_) => const AccountScreen())); if(mounted) setState((){}); }),
        if(cloud.signedIn) ...[
          ListTile(leading: const Icon(Icons.link),title: const Text('Link Google account'),subtitle: const Text('Add Google as a sign-in method for this account'),onTap: _busy ? null : () => _run(() => cloud.continueWithGoogle(link: true))),
          ListTile(leading: const Icon(Icons.edit_outlined),title: const Text('Nickname, goal & weight'),onTap: _busy ? null : _editProfile),
          SwitchListTile(title: const Text('Local competition'),subtitle: const Text('Separate opt-in. Adults only. No public routes.'),value: cloud.ranked,onChanged: _busy ? null : (v) => _run(() => _competition(v))),
          ListTile(leading: const Icon(Icons.shield_outlined),title: const Text('Private exclusion zones'),subtitle: const Text('Suggested radius: 300 m around sensitive places'),onTap: _busy ? null : _zones),
          ListTile(leading: const Icon(Icons.science_outlined),title: const Text('Supervisor test'),onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DemoTerritoryScreen()))),
          ListTile(leading: const Icon(Icons.hexagon_outlined),title: const Text('Name & color my territory'),onTap: _busy ? null : () => _run(_territories)),
          ListTile(leading: const Icon(Icons.block),title: const Text('Manage blocked players'),onTap: _busy ? null : () => _run(_blocked)),
          ListTile(leading: const Icon(Icons.flag_outlined),title: const Text('Report unsafe cell / safety concern'),onTap: _busy ? null : () => _run(_safetyReport)),
          ListTile(leading: const Icon(Icons.sync),title: const Text('Sync saved walks'),subtitle: Text(cloud.syncError ?? 'Account-bound, retry-safe upload. Local originals remain.'),onTap: _busy ? null : () => _run(cloud.sync)),
          ListTile(leading: const Icon(Icons.file_download_outlined),title: const Text('Export my cloud data'),onTap: _busy ? null : () => _run(() async { final path=await cloud.exportAccountFile(); await Share.shareXFiles([XFile(path)],subject:'Terrastep private account export'); })),
          ListTile(leading: const Icon(Icons.logout),title: const Text('Sign out'),onTap: _busy ? null : () => _run(cloud.signOut)),
          ListTile(leading: const Icon(Icons.delete_forever_outlined),title: const Text('Delete account & app history'),onTap: _busy ? null : _delete),
        ],
      ])),
      Card(child: Column(children: [
        ListTile(leading: const Icon(Icons.delete_sweep_outlined),title: const Text('Delete this account’s local history'),onTap: _busy ? null : _clearLocal),
        ListTile(leading: const Icon(Icons.health_and_safety_outlined),title: const Text('Safety, privacy & game rules'),onTap: () => showDialog<void>(context: context,builder: (ctx) => AlertDialog(title: const Text('Walk safely. Rest freely.'),
          content: const SingleChildScrollView(child: Text('Start, pause and finish walks explicitly. Location is used while previewing the map or recording your walk. A visible notification accompanies recording.\n\nFitness history is private. Only new walks started while signed in are bound to that account. Offline walks remain on-device until you reconnect. Start online with competition enabled to receive a ranked ticket; otherwise the walk is personal fitness only.\n\nRules v1: 1 point per verified moving minute; 6 points per cell per day, 45 per person per day (Asia/Karachi). Scores decay over 7 days. Seasons last 28 days, with a 24-hour upload grace. Speed and body weight do not multiply points. Public results are delayed at least 30 minutes.\n\nExact route evidence is sent to the referee but is not stored in application tables. Supabase infrastructure logs follow the project retention settings. Local routes remain until you delete app history. Public territory can still suggest places you visit: use exclusion zones or leave competition.\n\nTerritory grants no rights to land. Avoid roads, homes, restricted areas and unsafe places. Do not use the map while crossing roads. No health or anti-cheat guarantees. Report unsafe cells through support.\n\nTo report or block a player, open their League entry. Operators review reports in Supabase player_reports. Contact your pilot organizer for help or an appeal.')),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Understood'))]))),
        ListTile(leading: const Icon(Icons.system_update_alt_rounded),title: const Text('App updates'),subtitle: const Text('Check, download and install the latest validated APK'),onTap: () => Navigator.push(context,MaterialPageRoute<void>(builder: (_) => const AppUpdatesScreen()))),
        ListTile(leading: const Icon(Icons.info_outline),title: const Text('About Terrastep'),subtitle: const Text('0.4.4+44 · Android evaluation build'),onTap: () => showAboutDialog(context:context,applicationName:'Terrastep',applicationVersion:'0.4.4+44',children:[const Text('Private walking and an optional adult territory pilot. Not a medical device or proof of land ownership.') ])),
        ListTile(leading: const Icon(Icons.gavel_outlined),title: const Text('Open-source licenses'),onTap: () => showLicensePage(context:context,applicationName:'Terrastep',applicationVersion:'0.4.4+44')),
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
    const Text('Every pilot cell intersecting a circle is excluded. Adding a zone also withdraws your existing credit and published identity/styles in those cells. Copies others already saved cannot be recalled. Coordinates stay private.'),const SizedBox(height:16),
    if(error!=null)Text(error!),if(busy)const LinearProgressIndicator(),
    ...zones.map((z)=>Card(child:ListTile(title:Text('${z['radius_m']} m exclusion'),subtitle:Text('${z['latitude']}, ${z['longitude']}'),trailing:IconButton(tooltip:'Delete zone',icon:const Icon(Icons.delete_outline),onPressed:busy?null:()=>run(()=>CloudService.instance.deleteZone(z['id'] as String)))))),
    FilledButton.icon(onPressed:busy?null:() async {
      final selected=await Navigator.push<Map<String,dynamic>>(context,MaterialPageRoute(builder:(_)=>const PrivateZonePicker()));
      if(selected!=null)await run(()=>CloudService.instance.addZone(selected['latitude'] as double,selected['longitude'] as double,selected['radius_m'] as int));
    },icon:const Icon(Icons.map_outlined),label:const Text('Choose a place on the map')),
    const SizedBox(height:16),
    ExpansionTile(title:const Text('Advanced: enter coordinates'),children:[Form(key:form,child:Column(children:[
      TextFormField(controller:lat,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Latitude'),validator:(s){final n=double.tryParse(s??'');return n!=null&&n.isFinite&&n>=-90&&n<=90?null:'Enter −90 to 90';}),const SizedBox(height:12),
      TextFormField(controller:lon,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Longitude'),validator:(s){final n=double.tryParse(s??'');return n!=null&&n.isFinite&&n>=-180&&n<=180?null:'Enter −180 to 180';}),const SizedBox(height:12),
      TextFormField(controller:radius,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Radius in meters'),validator:(s){final n=int.tryParse(s??'');return n!=null&&n>=100&&n<=5000?null:'Enter 100–5,000';}),const SizedBox(height:16),
      FilledButton.icon(onPressed:busy?null:(){if(form.currentState!.validate())run(()=>CloudService.instance.addZone(double.parse(lat.text),double.parse(lon.text),int.parse(radius.text)));},icon:const Icon(Icons.add_location_alt_outlined),label:const Text('Add private zone')),
    ]))]),
  ]));
}
