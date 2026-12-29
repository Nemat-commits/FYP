import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/native_tracker_bridge.dart';
import '../../services/cloud_service.dart';
import '../../core/design.dart';
import 'settings_screen.dart';
import 'gpx_history_screen.dart';
import 'account_screen.dart';

class UserScreen extends StatefulWidget {
  const UserScreen({super.key, required this.active});
  final bool active;

  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  String? _owner;
  String _name = 'Walker';
  double _distance = 0;
  List<Map<String,dynamic>> _sessions = [];
  int _period = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _owner = CloudService.instance.userId;
    CloudService.instance.addListener(_accountChanged);
    _load();
  }
  void _accountChanged() {
    if (_owner == CloudService.instance.userId) return;
    _owner = CloudService.instance.userId;
    setState(() { _sessions = []; _distance = 0; _loading = true; });
    _load();
  }
  @override void dispose() { CloudService.instance.removeListener(_accountChanged); super.dispose(); }

  @override
  void didUpdateWidget(covariant UserScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  Future<void> _load() async {
    try {
      final owner = CloudService.instance.userId;
      final prefs = await SharedPreferences.getInstance();
      final local = await NativeTrackerBridge.getSavedSessions();
      final merged = {for (final s in local) s['sessionId']: s};
      if (CloudService.instance.signedIn) {
        try {
          for (final s in await CloudService.instance.getCloudActivities()) { merged.putIfAbsent(s['sessionId'], () => s); }
        } catch (_) { /* Retain local fitness when offline. */ }
      }
      final sessions = merged.values.toList();
      double distance = 0;
      for (final session in sessions) {
        // Demo fixtures must not count as the user's walking history.
        if ((session['title'] ?? '').toString().startsWith('Abbottabad Pilot Trail')) continue;
        if (session['status'] != 'COMPLETED') continue;
        distance += (session['totalDistanceMeters'] as num?)?.toDouble() ?? 0;
      }
      if (!mounted || owner != CloudService.instance.userId) return;
      setState(() {
        _name = prefs.getString('user_name') ?? 'Walker';
        _distance = distance;
        _sessions = sessions.where((s) => s['status'] == 'COMPLETED' && !(s['title'] ?? '').toString().startsWith('Abbottabad Pilot Trail')).toList();
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'Could not load your activities. Pull down to retry.';
      });
    }
  }

  Future<void> _editName() async {
    final controller = TextEditingController(text: CloudService.instance.signedIn ? (CloudService.instance.profile?['nickname'] as String? ?? 'Walker') : _name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller, autofocus: true, maxLength: 32,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    Future<void>.delayed(const Duration(seconds: 1), controller.dispose);
    if (name == null || name.isEmpty) return;
    try {
      if (CloudService.instance.signedIn) await CloudService.instance.updateProfile({'nickname':name});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', name);
      if (mounted) setState(() => _name = name);
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e'))); }
  }

  Widget _fitnessSummary() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = _period == 3 ? DateTime(1970) : _period == 0 ? today : _period == 1 ? today.subtract(Duration(days: today.weekday-1)) : DateTime(now.year,now.month);
    final selected = _sessions.where((s) {
      final time = s['startTimeUtcMs'];
      return time is num && !DateTime.fromMillisecondsSinceEpoch(time.toInt()).isBefore(from);
    }).toList();
    final steps = selected.fold<int>(0,(n,s) => n+((s['totalSteps'] as num?)?.toInt()??0));
    final minutes = selected.fold<int>(0,(n,s) => n+((s['observedMovingMs'] as num?)?.toInt()??0))~/60000;
    final goal = (CloudService.instance.profile?['daily_goal'] as num?)?.toInt();
    return GlassPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
      Text('Activity',style: Theme.of(context).textTheme.titleLarge),const SizedBox(height: 12),
      Wrap(spacing: 8,children: ['Today','Week','Month','All time'].asMap().entries.map((e) => ChoiceChip(label: Text(e.value),selected: _period==e.key,onSelected: (_) => setState(() => _period=e.key))).toList()),
      const SizedBox(height: 16), Text('$steps measured steps · $minutes active min'),
      const SizedBox(height: 8),Text('${selected.length} saved walks · device calendar time'),
      if (goal != null && _period==0) ...[
        const SizedBox(height: 12),LinearProgressIndicator(value: (steps/goal).clamp(0.0,1.0)),const SizedBox(height: 8),Text('Daily goal: $steps / $goal steps'),
      ],
      AnimatedBuilder(animation:CloudService.instance,builder:(_,__) {
        final labels={'first_walk':'First steps · walk saved','ten_walks':'Finding rhythm · 10 walks','ten_km':'Explorer · 10 recorded km','first_claim':'First verified territory'};
        final badges=CloudService.instance.achievements;
        return Wrap(spacing:8,children:[
          ...badges.map((id)=>Chip(avatar:const Icon(Icons.eco_outlined,size:18),label:Text(labels[id]??id))),
          if(badges.isEmpty&&_sessions.isNotEmpty)const Chip(avatar:Icon(Icons.eco_outlined,size:18),label:Text('First steps · walk saved on device')),
        ]);
      }),
      const SizedBox(height: 8),const Text('Active time excludes pauses. Calorie estimates and measurement details are in each activity.',style: TextStyle(fontSize: 12)),
    ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Me'), actions: [IconButton(tooltip: 'Settings & privacy', icon: const Icon(Icons.tune), onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SettingsScreen())))]),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          AnimatedBuilder(animation: CloudService.instance,builder: (_, __) {
            final name = CloudService.instance.signedIn ? (CloudService.instance.profile?['nickname'] as String? ?? 'Walker') : _name;
            return Card(child: ListTile(leading: CircleAvatar(backgroundColor:avatarColor(CloudService.instance.profile?['avatar'] as String?),foregroundColor:Colors.white,child: Text(name.trim().isEmpty ? 'W' : name.characters.first.toUpperCase())),
              title: Text(name,style: const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
              trailing: IconButton(tooltip:'Edit name',icon:const Icon(Icons.edit_outlined),onPressed:_editName)));
          }),
          const SizedBox(height: 16),
          Card(child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Total distance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              if (_loading) const Center(child: CircularProgressIndicator())
              else if (_error != null) Text(_error!)
              else ...[
                Text('${(_distance / 1000).toStringAsFixed(2)} km', style: TextStyle(fontSize: 30, color: Theme.of(context).colorScheme.primary)),
              ],
            ]),
          )),
          const SizedBox(height: 16),
          _fitnessSummary(),
          const SizedBox(height: 16),
          AnimatedBuilder(animation: CloudService.instance, builder: (_, __) {
            final cloud = CloudService.instance;
            return GlassPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cloud.signedIn ? 'Private backup' : 'Account & backup', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8), Text(cloud.signedIn ? (cloud.syncError ?? (cloud.syncing ? 'Syncing saved walks…' : 'New walks are backed up when you reconnect.')) : 'Guest walks stay on this phone. Sign in before your next walk to enable private backup.'),
              if (cloud.signedIn) FutureBuilder<bool>(future: cloud.gpxBackupEnabled(), builder: (context, snapshot) => SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero, title: const Text('Back up original GPX'),
                subtitle: const Text('Stores exact routes privately in your account. Enable, then sync before uninstalling. Turning off does not delete existing backups.'),
                value: snapshot.data ?? false, onChanged: cloud.syncing ? null : (v) async { await cloud.setGpxBackupEnabled(v); })),
              const SizedBox(height: 12), FilledButton.tonalIcon(onPressed: cloud.syncing ? null : () async {
                if (cloud.signedIn) { await cloud.sync(); } else if (context.mounted) { await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AccountScreen())); }
              }, icon: Icon(cloud.signedIn ? Icons.sync : Icons.lock_outline), label: Text(cloud.signedIn ? 'Sync now' : 'Sign in / Create account')),
            ]));
          }),
          const SizedBox(height: 16),
          Card(child: ListTile(leading: const Icon(Icons.route_outlined), title: const Text('Activity history'), subtitle: const Text('Saved walks, GPX files and verification'), trailing: const Icon(Icons.arrow_forward), onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const GpxHistoryScreen())))),
        ],
      ),
    ),
  );
}
