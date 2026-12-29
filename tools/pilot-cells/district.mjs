// Offline candidate generator. Requires an independently sourced district boundary.
import {polygonToCells, cellToBoundary} from 'h3-js';
import {readFileSync, writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
export function districtCandidates(geometry) {
 if (!['Polygon','MultiPolygon'].includes(geometry?.type)) throw Error('A district Polygon/MultiPolygon is required.');
 const polygons = geometry.type === 'Polygon' ? [geometry.coordinates] : geometry.coordinates;
 for (const polygon of polygons) for (const ring of polygon) for (const [lon,lat] of ring) {
  if (!Number.isFinite(lon)||!Number.isFinite(lat)||lon<72.5||lon>74||lat<33.5||lat>35.5) throw Error('Outside Abbottabad district candidate bounds.');
 }
 const ids=[...new Set(polygons.flatMap(p=>polygonToCells(p,9,true)))].sort();
 if(ids.length>100000) throw Error('Boundary exceeds candidate limit.');
 return {type:'FeatureCollection',features:ids.map(id=>({type:'Feature',geometry:{type:'Polygon',coordinates:[cellToBoundary(id,true)]},properties:{cell_id:id,reviewed:false,test_only:true,owned:false}}))};
}
if(process.argv[1]===fileURLToPath(import.meta.url)) {
 if(!process.argv[2]||!process.argv[3]) throw Error('Usage: node district.mjs district-boundary.geojson test-candidates.geojson');
 const f=JSON.parse(readFileSync(process.argv[2],'utf8'));
 writeFileSync(process.argv[3],JSON.stringify(districtCandidates(f.type==='Feature'?f.geometry:f)));
}
