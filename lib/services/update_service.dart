import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../ui/screens/app_updates_screen.dart';

class UpdateService {
  static const channel = MethodChannel('com.terrastep.fyp/methods');
  static Future<Map<String,dynamic>> check({bool automatic = false}) async =>
    Map<String,dynamic>.from(await channel.invokeMethod('checkAppUpdate', {'automatic':automatic}) as Map);
  static Future<void> notifyIfAvailable(BuildContext context) async {
    try {
      final state = await channel.invokeMethod('getDiagnostics') as Map?;
      if (['RECORDING','PAUSED','SAVING'].contains(state?['status'])) return;
      final info = await check(automatic:true);
      if (!context.mounted || info['available'] != true) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text('Terrastep ${info['latestVersion']} is available'),
        action:SnackBarAction(label:'View',onPressed:() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AppUpdatesScreen()))),
      ));
    } catch (_) { /* Offline, rate limits or platform not available: never block walking. */ }
  }
}
