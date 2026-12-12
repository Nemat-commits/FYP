import 'dart:async';
import 'dart:convert';
import 'dart:ui' show FontFeature;
import 'gpx_history_screen.dart';
import 'settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import '../../core/app_config.dart';
import '../../core/design.dart';
import '../../services/cloud_service.dart';
import '../../services/native_tracker_bridge.dart';

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key, this.active = true});
  final bool active;

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> with WidgetsBindingObserver {
  String? _locationMessage;
  bool _requestingLocation = false;
  bool _busy = false;
  MapboxMap? _mapboxMap;
  StreamSubscription<Map<String, dynamic>>? _sub;
  Map<String, dynamic> _telemetry = {
    'status': 'IDLE',
    'steps': 0,
    'distanceMeters': 0.0,
    'movingDurationMs': 0,
    'cadenceSpm': 0.0,
    'latitude': AppConfig.abbottabadLat,
    'longitude': AppConfig.abbottabadLon,
    'accuracyMeters': 0.0,
    'polylines': [],
  };

  bool _resumed = true;
  String? _renderedRoute, _cameraFix;
  bool _followUser = true;
  bool _is3DPitch = false;
  String _currentStyle = MapboxStyles.OUTDOORS;
  bool _layersInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sub = NativeTrackerBridge.telemetryStream.listen((data) {
      if (!mounted) return;
      setState(() => _telemetry = {..._telemetry, ...data});
      _updateMapLayersAndCamera(_telemetry);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    NativeTrackerBridge.stopLocationPreview();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _onMapCreated(MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;
    // Keep provider logo/attribution visible above, not behind, the bottom HUD.
    await mapboxMap.logo.updateSettings(LogoSettings(position: OrnamentPosition.TOP_LEFT,marginTop:130,marginLeft:16));
    await mapboxMap.attribution.updateSettings(AttributionSettings(position: OrnamentPosition.TOP_LEFT,marginTop:165,marginLeft:16));
  }

  @override
  void didUpdateWidget(covariant LiveMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) NativeTrackerBridge.stopLocationPreview();
    if (widget.active && !oldWidget.active) { _loadTerritory(); _updateMapLayersAndCamera(_telemetry); }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (_resumed) _updateMapLayersAndCamera(_telemetry);
    if (state == AppLifecycleState.resumed && widget.active && _telemetry['status'] == 'RECORDING') _enableLocation();
    if (state == AppLifecycleState.paused) NativeTrackerBridge.stopLocationPreview();
  }

  Future<bool> _enableLocation() async {
    if (_requestingLocation) return false;
    _requestingLocation = true;
    try {
      final permission = await Permission.locationWhenInUse.request();
      if (!mounted) return false;
      if (!permission.isGranted) {
        setState(() => _locationMessage = 'Enable precise location in Settings');
        return false;
      }
      final enabled = await Permission.locationWhenInUse.serviceStatus.isEnabled;
      if (!mounted) return false;
      setState(() => _locationMessage = enabled ? null : 'Turn on device location');
      await _mapboxMap?.location.updateSettings(LocationComponentSettings(
        enabled: false, // One native-fed blue dot, not a second Mapbox location feed.
      ));
      await NativeTrackerBridge.startLocationPreview();
      return enabled;
    } catch (e) {
      if (mounted) setState(() => _locationMessage = 'Location unavailable — use follow to retry');
      return false;
    } finally {
      _requestingLocation = false;
    }
  }

  Future<void> _startWalk() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!await _enableLocation()) return;
      final proceed = await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(
        title: const Text('Recording permissions'),content: const Text('Activity recognition reads your step sensor to corroborate walking. Notifications keep recording controls accessible while the screen is locked. Location is used only for preview or an explicitly started walk.'),actions: [
          TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('Continue')),
        ]));
      if (proceed != true) return;
      final permissions = await [Permission.activityRecognition, Permission.notification].request();
      if (permissions[Permission.activityRecognition]?.isGranted != true) {
        throw Exception('Allow physical activity permission to record steps.');
      }
      if (permissions[Permission.notification]?.isGranted != true) throw Exception('Allow notifications so tracking controls remain visible while you walk.');
      final result = await NativeTrackerBridge.startWalk(ownerId: CloudService.instance.userId, weightKg: CloudService.instance.profile?['age_band'] == '19_59' ? (CloudService.instance.profile?['weight_kg'] as num?)?.toDouble() : null);
      final id = result['sessionId'] as String?;
      if (id != null) await CloudService.instance.bindWalk(id);
      if (mounted && CloudService.instance.syncError != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(CloudService.instance.syncError!)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onStyleLoaded(StyleLoadedEventData event) async {
    final map = _mapboxMap;
    if (map == null) return;
    _layersInitialized = false;
    _renderedRoute = null; _cameraFix = null;

    try {
      await map.style.addSource(
        GeoJsonSource(
          id: 'walk-route-source',
          data: jsonEncode({'type': 'FeatureCollection', 'features': []}),
        ),
      );
      await map.style.addLayer(
        LineLayer(
          id: 'walk-route-layer',
          sourceId: 'walk-route-source',
          lineColor: 0xFF10B981,
          lineWidth: 5.5,
          lineCap: LineCap.ROUND,
          lineJoin: LineJoin.ROUND,
        ),
      );
      await map.style.addSource(GeoJsonSource(
        id: 'current-position', data: jsonEncode({'type': 'FeatureCollection', 'features': []}),
      ));
      await map.style.addLayer(CircleLayer(
        id: 'current-position-dot', sourceId: 'current-position',
        circleRadius: 8, circleColor: 0xFF2563EB,
        circleStrokeColor: 0xFFFFFFFF, circleStrokeWidth: 3,
      ));
      await map.style.addSource(GeoJsonSource(id: 'pilot-territory', data: jsonEncode({'type':'FeatureCollection','features':[]})));
      await map.style.addLayer(FillLayer(id: 'pilot-fill', sourceId: 'pilot-territory', fillColor: 0xFF12936B, fillOpacity: 0.22));
      await map.style.addLayer(LineLayer(id: 'pilot-outline', sourceId: 'pilot-territory', lineColor: 0xFF79E4B5, lineWidth: 1.5));
      await map.style.setStyleLayerProperty('pilot-fill', 'fill-color', ['case', ['==', ['get','owned'], true], ['match', ['get','color'], 'river', '#225EA8', 'sunrise', '#985218', 'neutral', '#71867C', '#12936B'], '#71867C']);
      await map.style.addLayer(SymbolLayer(id:'pilot-labels',sourceId:'pilot-territory',textField:'{name}',textSize:11,textColor:0xFF143C2D,textHaloColor:0xFFFFFFFF,textHaloWidth:1));
      _layersInitialized = true;
      await _loadTerritory();
      await _updateMapLayersAndCamera(_telemetry);
    } catch (_) {}
  }

  Future<void> _loadTerritory() async {
    if (_mapboxMap == null || !_layersInitialized) return;
    try {
      final data = CloudService.instance.signedIn ? await CloudService.instance.rpc('get_pilot_map') : {'type':'FeatureCollection','features':[]};
      await _mapboxMap!.style.setStyleSourceProperty('pilot-territory', 'data', jsonEncode(data));
    } catch (_) { /* Offline base map and native recording are independent of league reads. */ }
  }

  Future<void> _updateMapLayersAndCamera(Map<String, dynamic> data) async {
    final map = _mapboxMap;
    if (!mounted || !_resumed || !widget.active || map == null || !_layersInitialized) return;

    final routeVersion = data['routeVersion']?.toString() ?? jsonEncode(data['polylines']);
    if (_renderedRoute != routeVersion) {
    final rawPolylines = (data['polylines'] as List?) ?? [];
    final multiLineCoords = rawPolylines
        .map((seg) => (seg as List)
            .map((pt) => [(pt as List)[0] as num, pt[1] as num])
            .toList())
        .where((seg) => seg.length >= 2)
        .toList();

    final routeGeoJson = {
      'type': 'FeatureCollection',
      'features': [
        if (multiLineCoords.isNotEmpty)
          {
            'type': 'Feature',
            'geometry': {
              'type': 'MultiLineString',
              'coordinates': multiLineCoords,
            },
            'properties': {},
          }
      ],
    };

    try {
      await map.style.setStyleSourceProperty('walk-route-source', 'data', jsonEncode(routeGeoJson));

      _renderedRoute = routeVersion;
    } catch (_) {}
    }

    if (data['hasLocationFix'] == true) {
      await map.style.setStyleSourceProperty('current-position', 'data', jsonEncode({
        'type': 'FeatureCollection', 'features': [{
          'type': 'Feature', 'properties': {},
          'geometry': {'type': 'Point', 'coordinates': [data['longitude'], data['latitude']]},
        }],
      }));
    } else {
      await map.style.setStyleSourceProperty('current-position', 'data', jsonEncode({
        'type': 'FeatureCollection', 'features': [],
      }));
    }
    final fix = '${data['latitude']}:${data['longitude']}:$_is3DPitch';
    if (_followUser && data['hasLocationFix'] == true && _cameraFix != fix) {
      _cameraFix = fix;
      final lat = (data['latitude'] as num?)?.toDouble() ?? AppConfig.abbottabadLat;
      final lon = (data['longitude'] as num?)?.toDouble() ?? AppConfig.abbottabadLon;
      await map.flyTo(
        CameraOptions(
          center: Point(coordinates: Position(lon, lat)),
          zoom: 16.2,
          pitch: _is3DPitch ? 45.0 : 0.0,
        ),
        MapAnimationOptions(duration: MediaQuery.of(context).disableAnimations ? 0 : 500),
      );
    }
  }

  String _formatDuration(int ms) {
    final totalSec = ms ~/ 1000;
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _cycleStyle() {
    final styles = [
      MapboxStyles.OUTDOORS,
      MapboxStyles.DARK,
      MapboxStyles.SATELLITE_STREETS,
      MapboxStyles.STANDARD,
    ];
    final nextIdx = (styles.indexOf(_currentStyle) + 1) % styles.length;
    setState(() => _currentStyle = styles[nextIdx]);
    _mapboxMap?.loadStyleURI(_currentStyle);
  }

  Future<void> _finish() async {
    if (_busy) return;
    final confirm = await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(
      title: const Text('Finish this walk?'),content: const Text('Your walk will be saved and recording will stop. To take a break, use Pause instead.'),actions: [
        TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Keep walking')),
        FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('Finish & save')),
      ]));
    if (confirm != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final summary = await NativeTrackerBridge.finishWalk();
      unawaited(CloudService.instance.sync());
      if (mounted) await showModalBottomSheet<void>(context: context, builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(24),child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.stretch,children: [
        Text('Walk saved',style: Theme.of(ctx).textTheme.headlineMedium),
        const SizedBox(height:12),
        Text('${((summary['totalDistanceMeters'] as num? ?? _telemetry['distanceMeters'] as num? ?? 0)/1000).toStringAsFixed(2)} km · ${summary['totalSteps'] ?? _telemetry['steps'] ?? 0} steps'),
        const SizedBox(height:8),const Text('Your original is on this phone. Ranked results are pending until the server returns a decision.'),
        const SizedBox(height:16),FilledButton(onPressed: () { Navigator.pop(ctx); Navigator.push(context,MaterialPageRoute<void>(builder: (_) => const GpxHistoryScreen())); },child: const Text('View activity & GPX options')),
      ]))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not finish: $e. Your local checkpoints are retained.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final status = (_telemetry['status'] as String?) ?? 'IDLE';
    final steps = (_telemetry['steps'] as num?)?.toInt() ?? 0;
    final dist = (_telemetry['distanceMeters'] as num?)?.toDouble() ?? 0;
    final moving = (_telemetry['movingDurationMs'] as num?)?.toInt() ?? 0;
    final accuracy = (_telemetry['accuracyMeters'] as num?)?.toDouble() ?? 0;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(body: LayoutBuilder(builder: (context, box) => Stack(children: [
      MapWidget(key: const ValueKey('terrastep_mapbox_map'),styleUri: _currentStyle,
        cameraOptions: CameraOptions(center: Point(coordinates: Position(AppConfig.abbottabadLon,AppConfig.abbottabadLat)),zoom: 15.5),
        onMapCreated: _onMapCreated,onStyleLoadedListener: _onStyleLoaded,
        onScrollListener: (_) { if (mounted && _followUser) setState(() => _followUser = false); }),
      SafeArea(child: Padding(padding: const EdgeInsets.all(16),child: Column(crossAxisAlignment: CrossAxisAlignment.end,children: [GlassPanel(frosted:true,padding: const EdgeInsets.all(16),child: Row(children: [
        Icon(Icons.terrain_outlined,color: scheme.primary),const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,mainAxisSize: MainAxisSize.min,children: [
          Text('TERRASTEP',style: TextStyle(letterSpacing: 3,fontSize: 11,fontWeight: FontWeight.bold,color: scheme.primary)),
          const SizedBox(height: 4),Text(status == 'IDLE' ? 'Ready to walk' : status == 'PAUSED' ? 'Walk paused' : 'Recording walk',style: Theme.of(context).textTheme.titleMedium),
        ])),
        IconButton(tooltip: 'Settings',icon: const Icon(Icons.tune),onPressed: () => Navigator.push(context,MaterialPageRoute<void>(builder: (_) => const SettingsScreen()))),
      ])),
      const SizedBox(height:12),
      GlassPanel(frosted:true,padding: const EdgeInsets.all(4),child: Column(children: [
        IconButton(tooltip: 'Locate me',icon: const Icon(Icons.my_location),onPressed: () { setState(() => _followUser = true); _cameraFix = null; _enableLocation(); }),
        IconButton(tooltip: 'Tilt map',icon: const Icon(Icons.view_in_ar_outlined),onPressed: () { setState(() => _is3DPitch = !_is3DPitch); _updateMapLayersAndCamera(_telemetry); }),
        IconButton(tooltip: 'Map style',icon: const Icon(Icons.layers_outlined),onPressed: _cycleStyle),
        IconButton(tooltip: 'Refresh delayed territory',icon: const Icon(Icons.hexagon_outlined),onPressed: _loadTerritory),
      ])),
      ]))),
      Align(alignment: Alignment.bottomCenter,child: Padding(padding: const EdgeInsets.all(16),child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: box.maxHeight * .53),child: GlassPanel(frosted:true,child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.stretch,children: [
          Row(children: [Icon(_telemetry['hasLocationFix'] == true ? Icons.gps_fixed : Icons.gps_not_fixed,size: 18,color: scheme.primary),const SizedBox(width: 8),
            Expanded(child: Text(_locationMessage ?? (_telemetry['recoveryWarning'] as String?) ?? (_telemetry['hasLocationFix'] == true ? 'GPS ±${accuracy.toStringAsFixed(0)} m · ${accuracy > 25 ? 'weak signal' : 'ready'}' : 'Location starts when you choose'),style: Theme.of(context).textTheme.labelLarge))]),
          const SizedBox(height: 16),
          Wrap(spacing: 24,runSpacing: 12,children: [
            _MetricTile(label: 'STEPS',value: '$steps',icon: Icons.directions_walk),
            _MetricTile(label: 'DISTANCE',value: '${(dist/1000).toStringAsFixed(2)} km',icon: Icons.straighten),
            _MetricTile(label: 'ACTIVE',value: _formatDuration(moving),icon: Icons.timer_outlined),
          ]),const SizedBox(height: 16),
          if (status == 'IDLE') ...[
            FilledButton.icon(onPressed: _busy ? null : _startWalk,icon: const Icon(Icons.play_arrow_rounded),label: Text(_busy ? 'Preparing walk…' : 'Start walk')),
            const SizedBox(height: 8),const Text('Location and steps are used during recording, including screen-off. Finish stops recording. Ranked credit needs an online ticket, competition opt-in and reviewed pilot cells.',style: TextStyle(fontSize: 12)),
          ] else Wrap(spacing: 12,runSpacing: 8,children: [
            OutlinedButton.icon(onPressed: _busy ? null : () async {
              try { if (status == 'RECORDING') { await NativeTrackerBridge.pauseWalk(); } else { await NativeTrackerBridge.resumeWalk(); } }
              catch(e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
            },icon: Icon(status == 'RECORDING' ? Icons.pause : Icons.play_arrow),label: Text(status == 'RECORDING' ? 'Pause' : 'Resume')),
            FilledButton.icon(onPressed: _busy ? null : _finish,icon: const Icon(Icons.stop_rounded),label: const Text('Finish & save')),
          ]),
        ])))),
      )),
    ])));
  }
}

class _MetricTile extends StatelessWidget {
  final String label,value;
  final IconData icon;
  const _MetricTile({required this.label,required this.value,required this.icon});
  @override Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start,mainAxisSize: MainAxisSize.min,children: [
    Row(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:14),const SizedBox(width:4),Text(label,style: TextStyle(fontSize: 12,letterSpacing: .6,color: Theme.of(context).colorScheme.onSurfaceVariant))]),
    const SizedBox(height: 4),Text(value,style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
  ]);
}
