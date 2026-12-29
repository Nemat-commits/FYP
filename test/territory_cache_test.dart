import 'package:flutter_test/flutter_test.dart';
import 'package:terrastep/services/territory_cache.dart';
void main() {
 test('same account reads reuse cache, new account fetches again', () async {
  final cache = TerritoryCache(); var calls = 0;
  Future<Object> fetch() async => ++calls;
  expect(await cache.read('a', fetch), 1);
  expect(await cache.read('a', fetch), 1);
  expect(await cache.read('b', fetch), 2);
  cache.clear();
  expect(await cache.read('b', fetch), 3);
 });
 test('sparse display retains owned and current cell, not the whole grid', () {
  Map cell(bool owned, double x) => {'properties': {'owned': owned}, 'geometry': {'type':'Polygon','coordinates': [[[x,0],[x+1,0],[x+1,1],[x,1],[x,0]]]}};
  final data = {'features': [cell(true, 5),cell(false, 0),cell(false, 10)]};
  expect((sparseTerritory(data)['features'] as List).length, 1);
  expect((sparseTerritory(data, lon:.5, lat:.5)['features'] as List).length, 2);
 });
}
