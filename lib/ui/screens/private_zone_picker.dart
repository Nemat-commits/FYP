import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import '../../core/app_config.dart';

/// No location permission or route upload is needed to select a sensitive place.
class PrivateZonePicker extends StatefulWidget {
  const PrivateZonePicker({super.key});
  @override State<PrivateZonePicker> createState() => _PrivateZonePickerState();
}
class _PrivateZonePickerState extends State<PrivateZonePicker> {
  MapboxMap? _map;
  bool _ready = false;
  double _lat = AppConfig.abbottabadLat, _lon = AppConfig.abbottabadLon, _radius = 300;
  String? _error;
  Map<String,dynamic> _circle() {
    final coordinates = <List<double>>[];
    final distance = _radius/6371000;
    final lat = _lat*math.pi/180, lon = _lon*math.pi/180;
    for (var i=0;i<=64;i++) {
      final bearing = 2*math.pi*i/64;
      final a = math.asin(math.sin(lat)*math.cos(distance)+math.cos(lat)*math.sin(distance)*math.cos(bearing));
      final b = lon+math.atan2(math.sin(bearing)*math.sin(distance)*math.cos(lat),math.cos(distance)-math.sin(lat)*math.sin(a));
      coordinates.add([b*180/math.pi,a*180/math.pi]);
    }
    return {'type':'Feature','properties':<String,dynamic>{},'geometry':{'type':'Polygon','coordinates':[coordinates]}};
  }
  Future<void> _refresh() async {
    final map = _map;
    if (!_ready || map == null) return;
    try {
      final state = await map.getCameraState();
      if (!mounted) return;
      _lat = state.center.coordinates.lat.toDouble();
      _lon = state.center.coordinates.lng.toDouble();
      await map.style.setStyleSourceProperty('private-zone-preview','data',jsonEncode(_circle()));
    } catch (_) { if (mounted) setState(() => _error='Map preview unavailable. Try moving the map again.'); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title:const Text('Choose a private place')),
    body: Column(children:[
      const Padding(padding:EdgeInsets.all(16),child:Text('Move the map to place the pin. The circle excludes every intersecting ranked cell. No location permission is needed.')),
      Expanded(child:Stack(alignment:Alignment.center,children:[
        MapWidget(key:const ValueKey('private-zone-map'),styleUri:MapboxStyles.OUTDOORS,
          cameraOptions:CameraOptions(center:Point(coordinates:Position(_lon,_lat)),zoom:14),
          onMapCreated:(map) => _map=map,
          onCameraChangeListener:(_) => _refresh(),
          onStyleLoadedListener:(_) async {
            final map=_map;if(map==null)return;
            try {
              await map.style.addSource(GeoJsonSource(id:'private-zone-preview',data:jsonEncode(_circle())));
              await map.style.addLayer(FillLayer(id:'private-zone-fill',sourceId:'private-zone-preview',fillColor:0xFF12644A,fillOpacity:.25));
              await map.style.addLayer(LineLayer(id:'private-zone-border',sourceId:'private-zone-preview',lineColor:0xFF12644A,lineWidth:2));
              if(mounted)setState(()=>_ready=true);
            } catch (_) {if(mounted)setState(()=>_error='Could not load the private-zone preview. Check your connection.');}
          }),
        const IgnorePointer(child:Icon(Icons.location_pin,size:40,color:Color(0xFF12644A))),
      ])),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Exclusion radius: ${_radius.round()} m',style:Theme.of(context).textTheme.titleMedium),
        Slider(min:100,max:2000,divisions:19,value:_radius,label:'${_radius.round()} m',onChanged:(v){setState(()=>_radius=v);_refresh();}),
        if(_error!=null)Text(_error!),
        const Text('Adding this zone withdraws your existing ranked credit and owner styling in intersecting cells. Previously copied public results cannot be recalled.'),
        const SizedBox(height:12),
        FilledButton.icon(onPressed:!_ready?null:() async {
          await _refresh();if(context.mounted)Navigator.pop(context,{'latitude':_lat,'longitude':_lon,'radius_m':_radius.round()});
        },icon:const Icon(Icons.shield_outlined),label:const Text('Use this private zone')),
      ]))),
    ]),
  );
}
