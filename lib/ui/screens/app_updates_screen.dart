import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/update_service.dart';
import '../../core/design.dart';

class AppUpdatesScreen extends StatefulWidget {
  const AppUpdatesScreen({super.key});
  @override State<AppUpdatesScreen> createState() => _AppUpdatesScreenState();
}
class _AppUpdatesScreenState extends State<AppUpdatesScreen> {
  Map<String,dynamic>? info;
  bool busy = false, ready = false, reviewing = false;
  String? message;
  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() { busy=true; message=null; });
    try { await action(); }
    on PlatformException catch(e) { if(mounted) setState(() => message=e.message ?? 'Update unavailable. Retry later.'); }
    catch (_) { if(mounted) setState(() => message='Could not reach the update service. Check your connection and retry.'); }
    finally { if(mounted) setState(() => busy=false); }
  }
  Future<void> check() async {
    final data = await UpdateService.check();
    if(mounted) setState(() { info=data; ready=false; });
  }
  Future<void> install() async {
    final result = await UpdateService.channel.invokeMethod('installAppUpdate') as Map;
    if(!mounted) return;
    setState(() => message = result['permissionRequired'] == true
      ? 'Allow updates from Terrastep in Android Settings, then return and tap Open Android installer.'
      : 'Android installer opened. Confirm there to finish. This app does not silently install updates.');
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('App updates')),
    body:ListView(padding:const EdgeInsets.all(24),children:[
      const PageIntro(eyebrow:'App updates',title:'Stay up to date.',
        subtitle:'Review what’s new before downloading. Android asks before installing.'),
      GlassPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Icon(Icons.system_update_alt_rounded,size:36),const SizedBox(height:20),
        Text(info == null ? 'Ready to check' : info!['available'] == true ? 'Update available' : 'No newer build available',style:Theme.of(context).textTheme.titleLarge),
        if(info != null) ...[const SizedBox(height:8),Text('Installed: ${info!['currentVersion']} · build ${info!['currentCode']}\nLatest: ${info!['latestVersion']}')],
        const SizedBox(height:20),
        OutlinedButton.icon(onPressed:busy ? null : () => run(check),icon:const Icon(Icons.refresh_rounded),label:const Text('Check for updates')),
        if(info?['available'] == true && !ready) ...[const SizedBox(height:12),FilledButton.icon(onPressed:busy ? null : () => run(() async {
          final version = info!['latestVersion'] as String;
          setState(() => reviewing=true);
          final accepted = await showDialog<bool>(context:context,builder:(ctx) => AlertDialog(
            title:Text('Update to $version?'),
            content:SingleChildScrollView(child:Text((info!['releaseNotes'] as String?)?.trim().isNotEmpty == true
              ? info!['releaseNotes'] as String : 'A newer Terrastep build is available. Download the ARM64 APK now?')),
            actions:[TextButton(onPressed:() => Navigator.pop(ctx,false),child:const Text('Not now')),
              FilledButton(onPressed:() => Navigator.pop(ctx,true),child:const Text('Download update'))]));
          if(mounted) setState(() => reviewing=false);
          if(accepted != true || !mounted) return;
          await UpdateService.channel.invokeMethod('prepareAppUpdate', {'expectedVersion':version});
          if(mounted) setState(() => ready=true);
        }),icon:const Icon(Icons.download_outlined),label:const Text('Download & verify APK'))],
        if(ready) ...[const SizedBox(height:12),FilledButton(onPressed:busy ? null : () => run(install),child:const Text('Open Android installer'))],
        if(busy && !reviewing) ...[const SizedBox(height:16),const LinearProgressIndicator(),const SizedBox(height:8),const Text('Working… Keep this screen open. Wi-Fi is recommended for the APK download.')],
        if(message != null) ...[const SizedBox(height:16),Text(message!,style:TextStyle(color:Theme.of(context).colorScheme.primary))],
      ])),
      const SizedBox(height:24),
      const Text('Checks automatically on launch, at most once every six hours. No automatic downloads or forced updates. Finish your walk before updating.'),
    ]));
}
