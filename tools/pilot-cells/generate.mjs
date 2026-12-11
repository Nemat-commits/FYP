import { polygonToCells, cellToBoundary, getResolution, isValidCell } from 'h3-js';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export function candidateSql(geometry) {
  if (geometry?.type !== 'Polygon') throw new Error('Provide one GeoJSON Polygon, not tracks or user locations.');
  for (const ring of geometry.coordinates) for (const [lon, lat] of ring) {
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || lat < 34 || lat > 34.35 || lon < 73.05 || lon > 73.4)
      throw new Error('Outside the bounded Abbottabad review area.');
  }
  const cells = polygonToCells(geometry.coordinates, 9, true).sort();
  if (cells.length > 5000) throw new Error('Review batch too large.');
  return '-- Candidate cells ONLY. Disabled until local access/safety review.\n' + cells.map(id => {
    if (!isValidCell(id) || getResolution(id) !== 9) throw new Error('Invalid H3 index.');
    const boundary = cellToBoundary(id, true);
    // h3-js GeoJSON boundaries are already closed.
    const geo = JSON.stringify({type:'Polygon',coordinates:[boundary]});
    return `insert into public.pilot_cells(cell_id,boundary) values('${id}',extensions.st_setsrid(extensions.st_geomfromgeojson('${geo}'),4326)) on conflict do nothing;`;
  }).join('\n')+'\n';
}
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (!process.argv[2]) throw new Error('Usage: node generate.mjs reviewed-area.geojson > candidate-cells.sql');
  const input=JSON.parse(readFileSync(process.argv[2],'utf8'));
  process.stdout.write(candidateSql(input.type==='Feature'?input.geometry:input));
}
