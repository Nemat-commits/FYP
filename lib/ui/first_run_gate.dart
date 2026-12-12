import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Explains privacy and permissions without requesting any permission at launch.
class FirstRunGate extends StatefulWidget {
  final Widget child;
  const FirstRunGate({super.key,required this.child});
  @override State<FirstRunGate> createState()=>_FirstRunGateState();
}
class _FirstRunGateState extends State<FirstRunGate> {
  bool? _done;
  int _page=0;
  String? _error;
  static const _pages = [
    ('Walk, on your terms','Record real walks, save GPX originals and keep your fitness private. No account is needed for a private walk on this phone.',Icons.directions_walk_outlined),
    ('Competition is your choice','The adult-only Abbottabad pilot is a separate opt-in. Only reviewed walking areas can earn territory. Public changes are delayed; routes and live opponent locations are not shared.',Icons.shield_outlined),
    ('Before your first walk','Start outdoors with a clear view of the sky. Location, activity recognition and notifications are explained when you choose Start. Pause for breaks; Finish stops recording. Optional step goals, weight and calorie settings are in Me → Settings.',Icons.checklist_outlined),
  ];
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    try {final p=await SharedPreferences.getInstance();if(mounted)setState(()=>_done=p.getBool('onboarding_v1')??false);}
    catch(_){if(mounted)setState(()=>_done=false);}
  }
  Future<void> _finish() async {
    try {
      final ok=await (await SharedPreferences.getInstance()).setBool('onboarding_v1',true);
      if(!ok)throw StateError('save');
      if(mounted)setState(()=>_done=true);
    }catch(_){if(mounted)setState(()=>_error='Could not save this preference. Check storage and try again.');}
  }
  @override Widget build(BuildContext context){
    if(_done==true)return widget.child;
    if(_done==null)return const Scaffold(body:Center(child:CircularProgressIndicator()));
    final page=_pages[_page];
    return Scaffold(appBar:AppBar(title:const Text('Terrastep'),actions:[TextButton(onPressed:_finish,child:const Text('Skip'))]),
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:ListView(padding:const EdgeInsets.all(28),children:[
        Text('${_page+1} / ${_pages.length}',style:Theme.of(context).textTheme.labelLarge),
        const SizedBox(height:48),Align(alignment:Alignment.centerLeft,child:Icon(page.$3,size:56,color:Theme.of(context).colorScheme.primary)),
        const SizedBox(height:28),Text(page.$1,style:Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height:16),Text(page.$2,style:Theme.of(context).textTheme.bodyLarge),
        if(_error!=null)Text(_error!),const SizedBox(height:40),
        FilledButton(onPressed:_page==_pages.length-1?_finish:()=>setState(()=>_page++),child:Text(_page==_pages.length-1?'Open Terrastep':'Continue')),
        if(_page>0)TextButton(onPressed:()=>setState(()=>_page--),child:const Text('Back')),
      ])))));
  }
}
