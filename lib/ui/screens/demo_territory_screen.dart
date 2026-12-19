import 'package:flutter/material.dart';
import '../../services/cloud_service.dart';
import '../../core/design.dart';

class DemoTerritoryScreen extends StatefulWidget {
  const DemoTerritoryScreen({super.key, this.latitude, this.longitude});
  final double? latitude, longitude;
  @override State<DemoTerritoryScreen> createState() => _DemoTerritoryScreenState();
}
class _DemoTerritoryScreenState extends State<DemoTerritoryScreen> {
  final cloud = CloudService.instance;
  bool busy = false;
  String? error;
  List<dynamic> cells = [];
  Future<void> run(Future<void> Function() action) async {
    setState(() { busy = true; error = null; });
    try { await action(); } catch(e) { if(mounted) setState(() => error = '$e'); }
    finally { if(mounted) setState(() => busy = false); }
  }
  Future<void> refresh() async {
    if(widget.latitude == null || widget.longitude == null) throw const CloudException('Use Locate me on Start and wait for a GPS fix first.');
    final data = await cloud.rpc('get_demo_map', {'p_lat': widget.latitude, 'p_lon': widget.longitude}) as Map;
    if(mounted) setState(() => cells = data['features'] as List);
  }
  Future<void> edit(Map props) async {
    final controller = TextEditingController(text: props['name'] as String);
    var color = props['color'] as String;
    final save = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Name your test territory'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: controller, maxLength: 32, decoration: const InputDecoration(labelText: 'Name')),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(value: color, items: ['forest','river','sunrise'].map((c) => DropdownMenuItem(value:c, child:Text(c))).toList(),
          onChanged: (v) { if(v != null) color = v; }),
      ])), actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child:const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx,true), child:const Text('Save'))]));
    final name = controller.text.trim();
    // Wait until the dialog finishes unmounting its TextField.
    Future<void>.delayed(const Duration(seconds:1), controller.dispose);
    if(save != true) return;
    await cloud.rpc('customize_demo', {'p_cell_id':props['cell_id'], 'p_name':name, 'p_color':color});
    await refresh();
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Supervisor test')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const PageIntro(eyebrow:'Real walking · test claims', title:'Walk. Claim. Make it yours.',
        subtitle:'Separate from the league. Claims, names and colours are visible immediately to signed-in test participants nearby. Exact routes and live players are not shown.'),
      SwitchListTile.adaptive(contentPadding:EdgeInsets.zero, title:const Text('Supervisor test mode'),
        subtitle:const Text('Sign in, enable, then start a new walk online. Use public walking paths only; a hex is not permission to enter land.'),
        value:cloud.demoMode, onChanged:busy ? null : (v) => run(() async { await cloud.setDemoMode(v); if(v) await refresh(); })),
      const SizedBox(height:16),
      const Text('Claim rule: accumulate 1 verified moving minute inside one resolution-9 hex, then Finish and Sync. Allow about 2–3 minutes of real walking for GPS filtering. More verified minutes can take over a test cell. Test totals do not decay.'),
      const SizedBox(height:20),
      if(error != null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      FilledButton.icon(onPressed:busy || !cloud.demoMode ? null : () => run(() async { await cloud.sync(); if(cloud.syncError != null) throw CloudException(cloud.syncError!); await refresh(); }),
        icon:const Icon(Icons.sync), label:Text(busy ? 'Working…' : 'Sync & refresh test territories')),
      const SizedBox(height:20),
      ...cloud.demoReceipts.values.map((r) => ListTile(contentPadding:EdgeInsets.zero, leading:const Icon(Icons.receipt_long_outlined), title:Text('Test walk · ${r['status']}'),subtitle:Text('${r['reason']}'))),
      if(cells.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('No test territories loaded. Refresh after a verified walk; the owner can then name and colour their cell.')),
      ...cells.map((f) { final p = f['properties'] as Map; return Card(child:ListTile(
        leading:CircleAvatar(backgroundColor:avatarColor(p['color'] as String?),child:const Icon(Icons.hexagon_outlined,color:Colors.white)),
        title:Text(p['name'] as String), subtitle:Text('${p['mine'] == true ? 'Yours' : 'Another participant'} · ${p['cell_id']}'),
        trailing:p['mine'] == true ? const Icon(Icons.edit_outlined) : null,
        onTap:p['mine'] == true && !busy ? () => run(() => edit(p)) : null)); }),
    ]));
}
