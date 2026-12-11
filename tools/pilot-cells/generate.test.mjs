import { test } from 'node:test';
import assert from 'node:assert/strict';
import { candidateSql } from './generate.mjs';
test('generates genuine res9 H3 polygons but never enables them',()=>{
  const sql=candidateSql({type:'Polygon',coordinates:[[[73.22,34.16],[73.23,34.16],[73.23,34.17],[73.22,34.17],[73.22,34.16]]]});
  assert.match(sql,/values\('89[0-9a-f]{13}'/);
  assert.doesNotMatch(sql,/enabled\s*=\s*true|reviewed_at\s*=/);
  assert.match(sql,/on conflict do nothing/);
});
test('rejects locations outside the pilot review region',()=>{
  assert.throws(()=>candidateSql({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]]}));
});
test('rejects route evidence as review input',()=>assert.throws(()=>candidateSql({type:'LineString',coordinates:[]})));
