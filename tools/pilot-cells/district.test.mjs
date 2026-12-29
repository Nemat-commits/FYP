import {test} from 'node:test';
import assert from 'node:assert/strict';
import {districtCandidates} from './district.mjs';
test('district candidates support multipolygons without enabling competitive cells',()=>{
 const ring=[[73.22,34.16],[73.23,34.16],[73.23,34.17],[73.22,34.17],[73.22,34.16]];
 const data=districtCandidates({type:'MultiPolygon',coordinates:[[ring]]});
 assert.ok(data.features.length>0);
 assert.ok(data.features.every(f=>f.properties.test_only && !f.properties.reviewed && !f.properties.owned));
});
