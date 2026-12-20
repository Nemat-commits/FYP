import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/native_tracker_bridge.dart';
import '../../services/cloud_service.dart';

class GpxHistoryScreen extends StatefulWidget {
  const GpxHistoryScreen({super.key});

  @override
  State<GpxHistoryScreen> createState() => _GpxHistoryScreenState();
}

class _GpxHistoryScreenState extends State<GpxHistoryScreen> {
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;
  String? _error;
  bool _cloud = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    List<Map<String,dynamic>> list;
    try {
      list = _cloud ? await CloudService.instance.getCloudActivities() : await NativeTrackerBridge.getSavedSessions();
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
      return;
    }
    if (!mounted) return;
    setState(() {
      _error = null;
      _sessions = list;
      _loading = false;
    });
  }

  Future<void> _inspectGpx(String sessionId, String title) async {
    final detail = _cloud ? <String,dynamic>{'gpxXml': await CloudService.instance.getCloudGpx(sessionId)} : await NativeTrackerBridge.getSessionDetail(sessionId);
    if (!mounted) return;
    final xml = (detail['gpxXml'] as String?) ?? '';
    final path = (detail['gpxFilePath'] as String?) ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, controller) => Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy),
                    tooltip: 'Copy Raw GPX XML',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: xml));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied GPX 1.1 XML to clipboard')),
                      );
                    },
                  ),
                ],
              ),
              Text(
                'File: $path',
                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const Divider(height: 20),
              Expanded(
                child: SingleChildScrollView(
                  controller: controller,
                  child: SelectableText(
                    xml,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _share(String id, Map<String,dynamic> session) async {
    final choice = await showModalBottomSheet<String>(context: context, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const ListTile(title: Text('Share activity'), subtitle: Text('GPX can reveal where you live and when you walked. Shared copies cannot be recalled.')),
      ListTile(leading: const Icon(Icons.shield_outlined), title: const Text('Trimmed GPX'), subtitle: const Text('Remove points near start/end and exclusions; omit timestamps. Review before sharing.'), onTap: () => Navigator.pop(ctx,'trimmed')),
      ListTile(leading: const Icon(Icons.route_outlined), title: const Text('Full original GPX'), subtitle: const Text('Includes exact coordinates, start/finish and timestamps.'), onTap: () => Navigator.pop(ctx,'full')),
      ListTile(leading: const Icon(Icons.text_snippet_outlined), title: const Text('Stats only — no location'), onTap: () => Navigator.pop(ctx,'stats')),
    ])));
    if (choice == null) return;
    if (choice == 'stats') {
      await Share.share('Terrastep walk: ${((session['totalDistanceMeters'] as num? ?? 0)/1000).toStringAsFixed(2)} km · ${session['totalSteps'] ?? 0} steps');
      return;
    }
    final zones = choice == 'trimmed' && CloudService.instance.signedIn ? await CloudService.instance.privacyZones() : <dynamic>[];
    final path = await NativeTrackerBridge.prepareShareGpx(id, trimmed: choice == 'trimmed', zones: zones);
    await Share.shareXFiles([XFile(path, mimeType: 'application/gpx+xml')], subject: 'Terrastep walk');
  }

  Future<bool> _confirmOriginal() async => await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
    title: const Text('Save original route?'), content: const Text('This GPX includes precise coordinates and timestamps. Anyone with the file can inspect them. Your private original remains in the app.'), actions: [
      TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Choose save location')),
    ])) ?? false;

  Future<void> _safe(Future<void> Function() action) async {
    try { await action(); } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_cloud ? 'Private cloud history' : 'Activity history'),
        actions: [
          if (CloudService.instance.signedIn) IconButton(tooltip: _cloud ? 'Show local originals' : 'Show cloud backup', icon: Icon(_cloud ? Icons.phone_android : Icons.cloud_outlined), onPressed: () { setState(() => _cloud = !_cloud); _refresh(); }),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), TextButton(onPressed: _refresh, child: const Text('Retry'))])) : _loading
                ? const Center(child: CircularProgressIndicator())
                : _sessions.isEmpty
                    ? const Center(
                        child: Text('No saved walks yet. Finish a walk to save its GPX file.'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _sessions.length,
                        itemBuilder: (ctx, idx) {
                          final s = _sessions[idx];
                          final sessionId = s['sessionId'] as String;
                          final title = (s['title'] as String?) ?? 'Walk';
                          final steps = (s['totalSteps'] as num?)?.toInt() ?? 0;
                          final distM = (s['totalDistanceMeters'] as num?)?.toDouble() ?? 0.0;
                          final gpxPath = (s['gpxFilePath'] as String?) ?? '';

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$steps steps • ${(distM / 1000.0).toStringAsFixed(2)} km',
                                    style: TextStyle(color: Theme.of(context).colorScheme.primary),
                                  ),
                                  if ((s['observedMovingMs'] as num? ?? 0)>0) Text('${((s['observedMovingMs'] as num)/60000).toStringAsFixed(1)} min observed walking'),
                                  if (s['estimatedActiveKcal'] != null) Text('${(s['estimatedActiveKcal'] as num).toStringAsFixed(0)} estimated active kcal · MET 3.8 model, not a measurement'),
                                  AnimatedBuilder(animation: CloudService.instance, builder: (_, __) {
                                    final receipt = CloudService.instance.demoReceipts[sessionId] ?? CloudService.instance.receipts[sessionId];
                                    return Padding(padding: const EdgeInsets.only(top: 10), child: Text(receipt == null ? 'Private fitness · not verified for competition' : '${receipt['status'].toString().replaceAll('_', ' ')} · ${CloudService.instance.territoryReceiptReason(receipt)}'));
                                  }),
                                  if (_cloud) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Account history · GPX available only if route backup completed on the original phone.')),
                                  const SizedBox(height: 10),
                                  if (_cloud) OutlinedButton.icon(
                                    onPressed: () => _safe(() async {
                                      if (!await _confirmOriginal()) return;
                                      final path = await CloudService.instance.restoreCloudGpxFile(sessionId);
                                      if (!mounted) return;
                                      await Share.shareXFiles([XFile(path, mimeType: 'application/gpx+xml')]);
                                    }), icon: const Icon(Icons.download_outlined), label: const Text('Restore / save GPX…')),
                                  if (_cloud) FilledButton.tonalIcon(
                                    onPressed: () => _safe(() => _inspectGpx(sessionId, title)),
                                    icon: const Icon(Icons.code), label: const Text('Open backed-up GPX')),
                                  if (!_cloud) Wrap(
                                    spacing: 8,
                                    children: [
                                      FilledButton.tonalIcon(
                                        onPressed: () => _safe(() => _inspectGpx(sessionId, title)),
                                        icon: const Icon(Icons.code, size: 18),
                                        label: const Text('Inspect GPX XML'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () => _safe(() async {
                                          if (!await _confirmOriginal()) return;
                                          final saved = await NativeTrackerBridge.exportToDownloads(sessionId);
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Saved to $saved')),
                                          );
                                        }),
                                        icon: const Icon(Icons.download, size: 18),
                                        label: const Text('Save GPX…'),
                                      ),
                                      if (gpxPath.isNotEmpty)
                                        OutlinedButton.icon(
                                          onPressed: () => _safe(() => _share(sessionId, s)),
                                          icon: const Icon(Icons.share, size: 18),
                                          label: const Text('Share .gpx'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
