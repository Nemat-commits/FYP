import 'package:flutter/material.dart';
import '../../services/cloud_service.dart';
import '../../core/design.dart';
import '../../services/native_tracker_bridge.dart';

class TerritoryScreen extends StatefulWidget {
  const TerritoryScreen({super.key, this.latitude, this.longitude});
  final double? latitude, longitude;
  @override State<TerritoryScreen> createState() => _TerritoryScreenState();
}
class _TerritoryScreenState extends State<TerritoryScreen> {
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
    final fix = await NativeTrackerBridge.getDiagnostics();
    final lat = widget.latitude ?? (fix['lastLat'] as num?)?.toDouble();
    final lon = widget.longitude ?? (fix['lastLon'] as num?)?.toDouble();
    if(lat == null || lon == null) throw const CloudException('Use Locate me on Start and wait for GPS.');
    await cloud.rpc('join_demo');
    final data = await cloud.rpc('get_demo_map', {'p_lat':lat,'p_lon':lon}) as Map;
    if(mounted) setState(() => cells = data['features'] as List);
  }
  Future<void> edit(Map props) async {
    final controller = TextEditingController(text: props['name'] as String);
    var color = props['color'] as String;
    final save = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Name your territory'),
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
    appBar: AppBar(title: const Text('Territory')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      SwitchListTile.adaptive(contentPadding:EdgeInsets.zero, title:const Text('Claim territory'),
        subtitle:const Text('Share claimed cells, names and colours. Routes stay private.'),
        value:cloud.demoMode, onChanged:busy ? null : (v) => run(() async { await cloud.setDemoMode(v); if(v) await refresh(); })),
      const SizedBox(height:20),
      if(error != null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      FilledButton.icon(onPressed:busy || !cloud.demoMode ? null : () => run(() async { await cloud.sync(); if(cloud.syncError != null) throw CloudException(cloud.syncError!); await refresh(); }),
        icon:const Icon(Icons.sync), label:Text(busy ? 'Working…' : 'Sync & refresh')),
      const SizedBox(height:20),
      ...cloud.demoReceipts.values.map((r) => ListTile(contentPadding:EdgeInsets.zero, leading:const Icon(Icons.receipt_long_outlined), title:Text('${r['status'].toString().replaceAll('_',' ')}'),subtitle:Text(cloud.territoryReceiptReason(r)))),
      if(cells.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('No territories yet. Claim a cell on a walk, then name it here.')),
      ...cells.map((f) { final p = f['properties'] as Map; return Card(child:ListTile(
        leading:CircleAvatar(backgroundColor:avatarColor(p['color'] as String?),child:const Icon(Icons.hexagon_outlined,color:Colors.white)),
        title:Text(p['name'] as String), subtitle:Text('${p['mine'] == true ? 'Yours' : 'Another participant'} · ${p['cell_id']}'),
        trailing:p['mine'] == true ? const Icon(Icons.edit_outlined) : null,
        onTap:p['mine'] == true && !busy ? () => run(() => edit(p)) : null)); }),
    ]));
}
