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
    final detail = await NativeTrackerBridge.getSessionDetail(sessionId);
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
                                    final receipt = CloudService.instance.receipts[sessionId];
                                    return Padding(padding: const EdgeInsets.only(top: 10), child: Text(receipt == null ? 'Private fitness · not verified for competition' : '${receipt['status'].toString().replaceAll('_', ' ')} · ${receipt['reason']}'));
                                  }),
                                  if (_cloud) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Private summary restored from cloud. Exact routes and GPX remain on the original phone.')),
                                  if (gpxPath.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      gpxPath,
                                      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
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
                                          final saved = await NativeTrackerBridge.exportToDownloads(sessionId);
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Saved to $saved')),
                                          );
                                        }),
                                        icon: const Icon(Icons.download, size: 18),
                                        label: const Text('Save to Downloads'),
                                      ),
                                      if (gpxPath.isNotEmpty)
                                        OutlinedButton.icon(
                                          onPressed: () => Share.shareXFiles([XFile(gpxPath)]),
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
