import 'package:flutter/material.dart';
import '../../core/design.dart';
import '../../services/cloud_service.dart';
import 'settings_screen.dart';
import 'account_screen.dart';

class LeagueScreen extends StatefulWidget {
  const LeagueScreen({super.key});
  @override State<LeagueScreen> createState()=>_LeagueScreenState();
}
class _LeagueScreenState extends State<LeagueScreen> {
  Map<String,dynamic>? data;
  String? error;
  bool loading=false,previous=false,weekly=false;
  @override void initState(){super.initState();CloudService.instance.addListener(_accountChanged);_load();}
  @override void dispose(){CloudService.instance.removeListener(_accountChanged);super.dispose();}
  String? _lastUser;
  void _accountChanged(){if(_lastUser!=CloudService.instance.userId){_lastUser=CloudService.instance.userId;_load();}}
  Future<void> _load() async {
    if(!mounted)return;
    if(!CloudService.instance.signedIn){setState(()=>data=null);return;}
    setState((){loading=true;error=null;});
    try{final result=await CloudService.instance.rpc('get_league',{'p_previous':previous});if(mounted)setState(()=>data=Map<String,dynamic>.from(result as Map));}
    catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> _player(Map<String,dynamic> row) async {
    if(row['id']==CloudService.instance.userId)return;
    final action=await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      ListTile(title:Text(row['nickname'] as String),subtitle:const Text('No route or live location is shared.')),
      ListTile(leading:const Icon(Icons.flag_outlined),title:const Text('Report player'),onTap:()=>Navigator.pop(ctx,'report')),
      ListTile(leading:const Icon(Icons.block),title:const Text('Block player'),onTap:()=>Navigator.pop(ctx,'block')),
    ])));
    if(!mounted||action==null)return;
    try{
      if(action=='block'){await CloudService.instance.block(row['id'] as String);await _load();}
      else {
        final reason=TextEditingController();
        final text=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Report for review'),content:TextField(controller:reason,maxLength:2000,maxLines:4,decoration:const InputDecoration(labelText:'Reason (at least 5 characters)')),actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
          FilledButton(onPressed:(){if(reason.text.trim().length>=5)Navigator.pop(ctx,reason.text.trim());},child:const Text('Send report'))]));
        Future<void>.delayed(const Duration(seconds:1),reason.dispose);
        if(text!=null)await CloudService.instance.report(row['id'] as String,text);
      }
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Done. Your safety controls have been saved.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  }
  @override Widget build(BuildContext context){
    final rows=(data?[weekly?'weekly':'entries'] as List?)??[];
    return Scaffold(appBar:AppBar(title:const Text('League'),actions:[IconButton(tooltip:'Settings',icon:const Icon(Icons.tune),onPressed:()async{await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const SettingsScreen()));_load();})]),
      body:RefreshIndicator(onRefresh:_load,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(20),children:[
        const PageIntro(eyebrow:'Abbottabad / Adult pilot',title:'Local standings',subtitle:'Weekly minutes and season territory. No routes or live locations.'),
        GlassPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Icon(Icons.workspace_premium_outlined,color:Theme.of(context).colorScheme.primary),const SizedBox(width:12),Expanded(child:Text(previous?'Previous season':'Season ${((data?['season'] as num?)?.toInt()??0)+1}',style:Theme.of(context).textTheme.titleLarge))]),
          const SizedBox(height:12),const Text('28-day seasons · 7-day rolling influence\nPublic updates in delayed hourly batches'),
          const SizedBox(height:12),Wrap(spacing:8,children:[ChoiceChip(label:const Text('Territory'),selected:!weekly,onSelected:(_)=>setState(()=>weekly=false)),ChoiceChip(label:const Text('Weekly minutes'),selected:weekly,onSelected:(_)=>setState(()=>weekly=true))]),const SizedBox(height:12),DropdownButtonFormField<bool>(value:previous,decoration:const InputDecoration(labelText:'Season'),items:const [DropdownMenuItem(value:false,child:Text('Current season')),DropdownMenuItem(value:true,child:Text('Previous season'))],onChanged:(v){if(v!=null){setState(()=>previous=v);_load();}}),if(data?['as_of']!=null)...[const SizedBox(height:8),Text('Published cutoff: ${data!['as_of']} · not an activity timestamp',style:Theme.of(context).textTheme.bodySmall)],
        ])),const SizedBox(height:20),
        if(loading)const LinearProgressIndicator(),
        if(error!=null)Card(child:ListTile(title:Text(error!),trailing:IconButton(tooltip:'Retry',icon:const Icon(Icons.refresh),onPressed:_load))),
        if(!CloudService.instance.signedIn)Card(child:ListTile(leading:const Icon(Icons.lock_outline),title:const Text('Sign in to view standings'),subtitle:const Text('Competition is optional.'),trailing:TextButton(onPressed:()async{await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const AccountScreen()));_load();},child:const Text('Sign in'))))
        else if(data?['reviewed_cells']==0)const Card(child:Padding(padding:EdgeInsets.all(20),child:Text('Ranked pilot not open yet. Walking areas must be reviewed for access and safety before territory can be awarded. Your private walks still count as fitness.')))
        else if(rows.isEmpty&&!loading)const Card(child:Padding(padding:EdgeInsets.all(24),child:Text('No published results yet. Verified territory appears after the privacy delay.'))),
        ...rows.asMap().entries.map((entry){final row=Map<String,dynamic>.from(entry.value as Map);final me=row['id']==CloudService.instance.userId;
          return Card(child:ListTile(minVerticalPadding:16,leading:CircleAvatar(backgroundColor:avatarColor(row['avatar'] as String?),foregroundColor:Colors.white,child:Text('${entry.key+1}')),title:Text('${row['nickname']}${me?' · You':''}'),subtitle:Text(weekly?'${row['minutes']} ranked minutes · ${row['active_days'] ?? 0} active days':'${(row['area_km2'] as num? ?? 0).toStringAsFixed(3)} km² · ${row['cells']} cells'),trailing:me?const Icon(Icons.person_outline):const Icon(Icons.more_horiz),onTap:()=>_player(row)));}),
        const SizedBox(height:20),const Text('Daily limits: 6 minutes per cell · 45 minutes total. Fitness continues beyond the cap. Tap another player for report and block controls.'),
      ])));
  }
}
