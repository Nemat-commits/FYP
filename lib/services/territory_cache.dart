/// Short-lived memory cache only: never persists owner/location data to disk.
/// A single in-flight fetch is shared; switching accounts invalidates results.
class TerritoryCache {
  TerritoryCache({this.ttl = const Duration(minutes: 5)});
  final Duration ttl;
  String? _owner;
  Object? _value;
  DateTime? _loaded;
  Future<Object>? _pending;
  int _generation = 0;
  void clear() {
    _generation++;
    _owner = null; _value = null; _loaded = null; _pending = null;
  }
  Future<Object> read(String owner, Future<Object> Function() fetch) async {
    if (_owner != owner) { clear(); _owner = owner; }
    if (_value != null && _loaded != null && DateTime.now().difference(_loaded!) < ttl) return _value!;
    if (_pending != null) return _pending!;
    final generation = _generation;
    final future = fetch();
    _pending = future;
    try {
      final value = await future;
      if (generation == _generation) { _value = value; _loaded = DateTime.now(); }
      return value;
    } finally { if (generation == _generation) _pending = null; }
  }
}

/// Retain neutral geometry for blocked owners as returned by the server.
/// Never infer that an absent public owner is a live/unpublished claim.
bool containsMapPoint(List<dynamic> ring, double lon, double lat) {
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i] as List; final b = ring[j] as List;
    final ax = (a[0] as num).toDouble(), ay = (a[1] as num).toDouble();
    final bx = (b[0] as num).toDouble(), by = (b[1] as num).toDouble();
    if ((ay > lat) != (by > lat) && lon < (bx - ax) * (lat - ay) / (by - ay) + ax) inside = !inside;
  }
  return inside;
}

Map<String, dynamic> sparseTerritory(Map data, {double? lon, double? lat}) => {
  'type': 'FeatureCollection',
  'features': (data['features'] as List? ?? []).where((dynamic f) {
    if ((f['properties'] as Map?)?['owned'] == true) return true;
    if (lon == null || lat == null || f['geometry']?['type'] != 'Polygon') return false;
    final rings = f['geometry']['coordinates'] as List;
    return rings.isNotEmpty && containsMapPoint(rings.first as List, lon, lat) &&
      !rings.skip(1).any((dynamic r) => containsMapPoint(r as List, lon, lat));
  }).toList(),
};
