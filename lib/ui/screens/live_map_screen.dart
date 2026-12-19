import 'dart:async';
import 'dart:convert';
import 'account_screen.dart';
import 'demo_territory_screen.dart';
import '../widgets/walk_dashboard.dart';
import 'settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import '../../core/app_config.dart';
import '../../services/cloud_service.dart';
import '../../services/territory_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/native_tracker_bridge.dart';

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key, this.active = true, this.mapOverride});
  final bool active;
  /// Replaces only the platform map in widget tests; recorder/UI remain real.
  @visibleForTesting
  final Widget? mapOverride;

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
  String? _renderedRoute, _cameraFix, _renderedPosition;
  bool _followUser = true;
  bool _is3DPitch = false;
  String _currentStyle = MapboxStyles.OUTDOORS;
  final _territoryCache = TerritoryCache();
  Map? _territoryData;
  String? _territoryOwner;
  String? _territoryPosition;
  Map? _demoCurrent;
  bool _lastDemoMode = false;
  DateTime? _demoFetched;
  bool _layersInitialized = false;
  bool _styleLoading = true;
  bool _locating = false;
  bool _rendering = false;
  bool _renderPending = false;
  final _territoryMessage = ValueNotifier<String>('Loading published territory…');
  final _territoryLoading = ValueNotifier<bool>(false);
  final _territoryVisible = ValueNotifier<bool>(true);
  int _styleGeneration = 0;
  Timer? _styleDeadline;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CloudService.instance.addListener(_territoryAccountChanged);
    _restoreHexPreference();
    if (widget.mapOverride == null) { _armStyleDeadline(); } else { _styleLoading = false; }
    _sub = NativeTrackerBridge.telemetryStream.listen((data) {
      if (!mounted) return;
      setState(() => _telemetry = {..._telemetry, ...data});
      _updateMapLayersAndCamera(_telemetry);
    });
  }

  @override
  void dispose() {
    CloudService.instance.removeListener(_territoryAccountChanged);
    WidgetsBinding.instance.removeObserver(this);
    NativeTrackerBridge.stopLocationPreview();
    _sub?.cancel();
    _styleDeadline?.cancel();
    _territoryMessage.dispose();
    _territoryLoading.dispose();
    _territoryVisible.dispose();
    super.dispose();
  }

  Future<void> _onMapCreated(MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;
    // Keep provider logo/attribution visible above, not behind, the bottom HUD.
    await mapboxMap.logo.updateSettings(LogoSettings(position: OrnamentPosition.TOP_LEFT,marginTop:100,marginLeft:16));
    await mapboxMap.attribution.updateSettings(AttributionSettings(position: OrnamentPosition.TOP_LEFT,marginTop:130,marginLeft:16));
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
      final needsPermission = !await Permission.activityRecognition.isGranted || !await Permission.notification.isGranted;
      if (needsPermission) {
      final proceed = await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(
        title: const Text('Recording permissions'),content: const Text('Activity recognition reads your step sensor to corroborate walking. Notifications keep recording controls accessible while the screen is locked. Location is used only for preview or an explicitly started walk.'),actions: [
          TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('Continue')),
        ]));
      if (proceed != true || !mounted) return;
      }
      final permissions = await [Permission.activityRecognition, Permission.notification].request();
      if (permissions[Permission.activityRecognition]?.isGranted != true) {
        throw Exception('Allow physical activity permission to record steps.');
      }
      if (permissions[Permission.notification]?.isGranted != true) throw Exception('Allow notifications so tracking controls remain visible while you walk.');
      final result = await NativeTrackerBridge.startWalk(ownerId: CloudService.instance.userId, weightKg: CloudService.instance.profile?['age_band'] == '19_59' ? (CloudService.instance.profile?['weight_kg'] as num?)?.toDouble() : null);
      if (mounted) setState(() => _telemetry = {..._telemetry, ...result});
      final id = result['sessionId'] as String?;
      // Recording controls are local. Acquiring a ranked ticket must never hold
      // Start/Pause/Finish disabled while a network request times out.
      if (id != null) unawaited(_bindWalk(id));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bindWalk(String id) async {
    try { await CloudService.instance.bindWalk(id); }
    catch (_) { /* Native owner is persisted; backup can retry independently. */ }
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() { _locating = true; _followUser = true; _cameraFix = null; });
    try {
      if (await _enableLocation()) await _updateMapLayersAndCamera(_telemetry);
    } finally { if (mounted) setState(() => _locating = false); }
  }

  Future<void> _tilt() async {
    final map = _mapboxMap;
    if (map == null) return;
    final next = !_is3DPitch;
    setState(() => _is3DPitch = next);
    try {
      // Tilt the current viewport, even without permission or a GPS fix.
      await map.easeTo(CameraOptions(pitch: next ? 45 : 0),
        MapAnimationOptions(duration: MediaQuery.disableAnimationsOf(context) ? 0 : 220));
    } catch (_) {
      if (mounted) { setState(() => _is3DPitch = !next); _showError('Map is still loading. Try again.'); }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onStyleLoaded(StyleLoadedEventData event) async {
    final map = _mapboxMap;
    if (map == null) return;
    final generation = ++_styleGeneration;
    _layersInitialized = false;
    _renderedRoute = null; _cameraFix = null; _renderedPosition = null;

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
      if (!mounted || generation != _styleGeneration) return;
      _layersInitialized = true;
      _styleDeadline?.cancel();
      setState(() => _styleLoading = false);
      await _setTerritoryVisibility();
      unawaited(_loadTerritory());
      await _updateMapLayersAndCamera(_telemetry);
    } catch (_) {
      if (mounted && generation == _styleGeneration) {
        setState(() => _styleLoading = false);
        _showError('Map layers could not load. Choose another map style to retry.');
      }
    }
  }

  Future<void> _restoreHexPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _territoryVisible.value = prefs.getBool('show_territory') ?? true;
    await _setTerritoryVisibility();
  }

  void _territoryAccountChanged() {
    if (_territoryOwner == CloudService.instance.userId && _lastDemoMode == CloudService.instance.demoMode) return;
    _lastDemoMode = CloudService.instance.demoMode;
    _demoCurrent = null; _demoFetched = null;
    _territoryOwner = CloudService.instance.userId;
    _territoryCache.clear(); _territoryData = null; _territoryPosition = null;
    unawaited(_renderTerritory());
    if (CloudService.instance.demoMode) unawaited(_loadTerritory());
  }

  Future<void> _renderTerritory() async {
    if (!mounted || !_layersInitialized || _mapboxMap == null) return;
    final data = sparseTerritory(_territoryData ?? {},
      lon: _telemetry['hasLocationFix'] == true ? (_telemetry['longitude'] as num?)?.toDouble() : null,
      lat: _telemetry['hasLocationFix'] == true ? (_telemetry['latitude'] as num?)?.toDouble() : null);
    await _mapboxMap!.style.setStyleSourceProperty('pilot-territory', 'data', jsonEncode(data));
  }

  Future<void> _loadDemoTerritory() async {
    final cloud = CloudService.instance;
    if (_telemetry['hasLocationFix'] != true) {
      _territoryMessage.value = 'Supervisor test · use Locate me and wait for GPS.';
      return;
    }
    final owner = cloud.userId;
    final lat = (_telemetry['latitude'] as num).toDouble();
    final lon = (_telemetry['longitude'] as num).toDouble();
    _territoryLoading.value = true;
    try {
      final rings = _demoCurrent?['geometry']?['coordinates'] as List?;
      if (rings == null || !containsMapPoint(rings.first as List, lon, lat)) {
        final current = await cloud.demoCurrentCell(lat,lon);
        if (!mounted || owner != cloud.userId || !cloud.demoMode) return;
        _demoCurrent = (current['features'] as List).first as Map;
      }
      final data = await cloud.rpc('get_demo_map', {'p_lat':lat,'p_lon':lon}) as Map;
      if (!mounted || owner != cloud.userId || !cloud.demoMode) return;
      final features = List<dynamic>.from(data['features'] as List);
      if (_demoCurrent != null && !features.any((dynamic f) => f['properties']['cell_id'] == _demoCurrent!['properties']['cell_id'])) features.add(_demoCurrent);
      _territoryData = {'type':'FeatureCollection','features':features};
      _demoFetched = DateTime.now();
      await _renderTerritory();
      _territoryMessage.value = 'Supervisor test · ${features.where((dynamic f) => f['properties']['owned'] == true).length} nearby claims. Walk, finish, sync; name your claim in Supervisor test.';
    } catch(e) {
      if (mounted) { _demoFetched = DateTime.now(); _territoryMessage.value = 'Test map unavailable: $e'; }
    } finally { if(mounted) _territoryLoading.value = false; }
  }

  Future<void> _loadTerritory() async {
    if (_territoryLoading.value) return;
    if (!CloudService.instance.signedIn) {
      _territoryMessage.value = 'Sign in to view published territory.';
      return;
    }
    if (_mapboxMap == null || !_layersInitialized) {
      _territoryMessage.value = 'The map is loading. Try Refresh when it is ready.';
      return;
    }
    if (CloudService.instance.demoMode) { await _loadDemoTerritory(); return; }
    final generation = _styleGeneration;
    _territoryLoading.value = true;
    try {
      final owner = CloudService.instance.userId!;
      _territoryOwner = owner;
      final data = await _territoryCache.read(owner, () async => await CloudService.instance.rpc('get_pilot_map') as Object);
      if (owner != CloudService.instance.userId || CloudService.instance.demoMode) return;
      if (!mounted || generation != _styleGeneration) return;
      _territoryData = data as Map;
      await _renderTerritory();
      final count = ((data as Map)['features'] as List?)?.length ?? 0;
      _territoryMessage.value = count == 0
        ? 'No reviewed territory is published here yet. Private walks are always available.'
        : '$count published cells · updates are delayed by at least 30 minutes.';
    } catch (_) {
      if (mounted) _territoryMessage.value = 'Could not refresh. Check your connection and try again. Walking controls work offline.';
    } finally { if (mounted) _territoryLoading.value = false; }
  }

  Future<void> _setTerritoryVisibility() async {
    if (!_layersInitialized) return;
    try {
      for (final layer in ['pilot-fill', 'pilot-outline', 'pilot-labels']) {
        await _mapboxMap?.style.setStyleLayerProperty(layer, 'visibility', _territoryVisible.value ? 'visible' : 'none');
      }
    } catch (_) { _showError('The map is loading. Try again in a moment.'); }
  }

  void _openTerritory() {
    // Open immediately; never wait for a server before acknowledging a tap.
    unawaited(_loadTerritory());
    showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true,
      builder: (ctx) => SafeArea(child: SingleChildScrollView(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: AnimatedBuilder(animation: Listenable.merge([_territoryMessage, _territoryLoading, _territoryVisible]),
          builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(CloudService.instance.demoMode ? 'Territory · TEST MODE' : 'Territory & points', style: Theme.of(ctx).textTheme.headlineSmall),
            const SizedBox(height: 12), Text(_territoryMessage.value),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(icon: const Icon(Icons.science_outlined), label: const Text('Supervisor test · claims, names & colours'), onPressed: () async {
              Navigator.pop(ctx);
              await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DemoTerritoryScreen(
                latitude: _telemetry['hasLocationFix'] == true ? (_telemetry['latitude'] as num).toDouble() : null,
                longitude: _telemetry['hasLocationFix'] == true ? (_telemetry['longitude'] as num).toDouble() : null)));
              _demoFetched = null; if(mounted) unawaited(_loadTerritory());
            }),
            const SizedBox(height: 16),
            const Text('Earn 1 point per eligible walking minute inside a reviewed cell. Maximum 6 per cell/day and 45 per day. Steps alone do not award territory.'),
            const SizedBox(height: 8),
            Text(CloudService.instance.ranked ? 'Competition enabled. Each walk still needs an online start ticket and server verification.' : 'Competition is off. Enable adult competition in Settings to request ranked credit.'),
            const SizedBox(height: 8),
            const Text('Only owned cells and your current available cell appear. Map reads are cached for five minutes; ownership publication remains delayed. Walk decisions are shown in Activity history. No reviewed cells means no territorial points; private walking still works.'),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, title: const Text('Show territory on map'),
              value: _territoryVisible.value, onChanged: (v) { _territoryVisible.value = v; unawaited(SharedPreferences.getInstance().then((p) => p.setBool('show_territory', v))); unawaited(_setTerritoryVisibility()); }),
            const SizedBox(height: 12),
            if (CloudService.instance.signedIn)
              FilledButton.icon(onPressed: _territoryLoading.value ? null : _loadTerritory,
                icon: const Icon(Icons.refresh_rounded), label: Text(_territoryLoading.value ? 'Refreshing…' : 'Refresh'))
            else FilledButton(onPressed: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AccountScreen())); }, child: const Text('Sign in')),
          ])),
      ))));
  }

  Future<void> _updateMapLayersAndCamera(Map<String, dynamic> data) async {
    if (_rendering) { _renderPending = true; return; }
    _rendering = true;
    try { await _renderMapFrame(data); }
    catch (_) { /* Style changes can invalidate an in-flight platform call. */ }
    finally {
      _rendering = false;
      if (_renderPending && mounted) {
        _renderPending = false;
        unawaited(_updateMapLayersAndCamera(_telemetry));
      }
    }
  }

  Future<void> _renderMapFrame(Map<String, dynamic> data) async {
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

    final territoryPosition = '${data['hasLocationFix']}:${data['longitude']}:${data['latitude']}';
    if (_territoryPosition != territoryPosition) {
      _territoryPosition = territoryPosition;
      await _renderTerritory();
      if (CloudService.instance.demoMode && !_territoryLoading.value &&
          (_demoFetched == null || DateTime.now().difference(_demoFetched!) > const Duration(seconds:20))) {
        unawaited(_loadTerritory());
      }
    }
    final positionVersion = '${data['hasLocationFix']}:${data['longitude']}:${data['latitude']}';
    if (_renderedPosition != positionVersion) {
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
    _renderedPosition = positionVersion;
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
        MapAnimationOptions(duration: MediaQuery.of(context).disableAnimations ? 0 : 220),
      );
    }
  }

  void _armStyleDeadline() {
    _styleDeadline?.cancel();
    _styleDeadline = Timer(const Duration(seconds: 15), () {
      if (!mounted || !_styleLoading) return;
      setState(() => _styleLoading = false);
      _showError('Map loading is taking longer than expected. Try another style or check your connection.');
    });
  }

  Future<void> _cycleStyle() async {
    if (_styleLoading || _mapboxMap == null) return;
    const styles = [MapboxStyles.OUTDOORS, MapboxStyles.DARK, MapboxStyles.SATELLITE_STREETS];
    final previous = _currentStyle;
    final next = styles[(styles.indexOf(previous) + 1) % styles.length];
    setState(() { _currentStyle = next; _styleLoading = true; _layersInitialized = false; });
    ++_styleGeneration;
    _armStyleDeadline();
    try { await _mapboxMap!.loadStyleURI(next); }
    catch (_) {
      if (mounted) {
        setState(() { _styleLoading = false; _currentStyle = previous; });
        _showError('Could not load map style. Check your connection.');
      }
    }
  }

  Future<void> _pauseOrResume() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = _telemetry['status'] == 'RECORDING'
        ? await NativeTrackerBridge.pauseWalk() : await NativeTrackerBridge.resumeWalk();
      if (mounted) setState(() => _telemetry = {..._telemetry, ...result});
    } catch (e) { _showError('Could not change recording: $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await NativeTrackerBridge.finishWalk();
      if (mounted) setState(() => _telemetry = {..._telemetry,
        'status': 'IDLE', 'steps': 0, 'distanceMeters': 0.0, 'movingDurationMs': 0,
        'polylines': [], 'routeVersion': 'idle'});
      unawaited(CloudService.instance.sync());
    } catch (e) { _showError('Could not save your walk: $e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final status = _telemetry['status'] as String? ?? 'IDLE';
    final scheme = Theme.of(context).colorScheme;
    final accuracy = (_telemetry['accuracyMeters'] as num?)?.toDouble() ?? 0;
    final signal = (CloudService.instance.demoMode ? 'TEST · ' : '') + (_locationMessage ?? (_telemetry['recoveryWarning'] as String?) ??
      (_telemetry['hasLocationFix'] == true ? 'GPS ±${accuracy.toStringAsFixed(0)} m' : 'Waiting for GPS'));
    final dashboard = WalkDashboard(status: status,
      steps: (_telemetry['steps'] as num?)?.toInt() ?? 0,
      distanceMeters: (_telemetry['distanceMeters'] as num?)?.toDouble() ?? 0,
      activeMs: (_telemetry['movingDurationMs'] as num?)?.toInt() ?? 0,
      busy: _busy, signal: signal, onStart: _startWalk, onPause: _pauseOrResume, onFinish: _finish);
    final rail = Material(color: scheme.surface, elevation: 3, shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(5),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          MapControlButton(tooltip: 'Locate me', icon: _followUser ? Icons.my_location_rounded : Icons.location_searching_rounded,
            selected: _followUser, loading: _locating, onPressed: _locate),
          MapControlButton(tooltip: 'Tilt map', icon: Icons.view_in_ar_outlined, selected: _is3DPitch,
            onPressed: _mapboxMap == null ? null : _tilt),
          MapControlButton(tooltip: 'Map style', icon: Icons.layers_outlined, loading: _styleLoading, onPressed: _cycleStyle),
          MapControlButton(tooltip: 'Territory', icon: Icons.hexagon_outlined, onPressed: _openTerritory),
        ])));
    return Scaffold(body: LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > 650 && box.maxWidth > box.maxHeight;
      return Stack(children: [
        widget.mapOverride ?? RepaintBoundary(child: MapWidget(key: const ValueKey('terrastep_mapbox_map'), styleUri: MapboxStyles.OUTDOORS,
          cameraOptions: CameraOptions(center: Point(coordinates: Position(AppConfig.abbottabadLon, AppConfig.abbottabadLat)), zoom: 15.5),
          onMapCreated: (map) async { await _onMapCreated(map); if (mounted) setState(() {}); },
          onStyleLoadedListener: _onStyleLoaded,
          onScrollListener: (_) { if (mounted && _followUser) setState(() => _followUser = false); })),
        SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          Row(children: [
            const Spacer(),
            Material(color: scheme.surface, shape: const CircleBorder(), child: IconButton(tooltip: 'Settings', icon: const Icon(Icons.tune_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SettingsScreen())))),
          ]),
          const SizedBox(height: 12),
          if (wide) Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SizedBox(width: 340, child: SingleChildScrollView(child: dashboard)),
            const Spacer(), Align(alignment: Alignment.topRight, child: SingleChildScrollView(child: rail)),
          ]))
          else ...[
            Expanded(child: Align(alignment: Alignment.topRight, child: SingleChildScrollView(child: rail))),
            const SizedBox(height: 12),
            ConstrainedBox(constraints: BoxConstraints(maxWidth: 520, maxHeight: box.maxHeight * .48),
              child: SingleChildScrollView(child: dashboard)),
          ],
        ]))),
      ]);
    }));
  }
}
