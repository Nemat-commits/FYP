// Canonical H3 geometry is computed server-side, never trusted from clients.
import {latLngToCell, cellToBoundary} from 'npm:h3-js@4.2.1';
Deno.serve(async req => {
 try {
  if(req.method !== 'POST') return new Response('POST required',{status:405});
  const origin=Deno.env.get('SUPABASE_URL')!;
  const service=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const auth=req.headers.get('Authorization') ?? '';
  const headers={apikey:service,Authorization:auth,'Content-Type':'application/json'};
  const user=await fetch(origin+'/auth/v1/user',{headers});
  if(!user.ok)return new Response('Sign in required',{status:401});
  const identity=await user.json();
  const member=await fetch(origin+'/rest/v1/demo_members?user_id=eq.'+identity.id+'&select=user_id',{headers:{...headers,Authorization:'Bearer '+service}});
  if(!member.ok || (await member.json()).length!==1)return new Response('Enable supervisor test mode first',{status:403});
  if(Number(req.headers.get('content-length') ?? 0)>6000000)return new Response('Too large',{status:413});
  const text=await req.text();if(text.length>6000000)return new Response('Too large',{status:413});
  const body=JSON.parse(text);
  const points=body.points ?? [{lat:body.lat,lon:body.lon}];
  if(!Array.isArray(points)||points.length>20000)throw Error('Invalid points');
  const ids=new Set<string>();
  for(const p of points){
   if(typeof p.lat!=='number'||typeof p.lon!=='number'||!Number.isFinite(p.lat)||!Number.isFinite(p.lon)||Math.abs(p.lat)>90||Math.abs(p.lon)>180)throw Error('Invalid coordinate');
   ids.add(latLngToCell(p.lat,p.lon,9));
   if(ids.size>256)throw Error('Test walk exceeds 256 cells');
  }
  const cells=[...ids].map(id=>({cell_id:id,boundary:{type:'Polygon',coordinates:[cellToBoundary(id,true)]}}));
  const save=await fetch(origin+'/rest/v1/rpc/register_demo_cells',{method:'POST',headers:{...headers,Authorization:'Bearer '+service},body:JSON.stringify({p_cells:cells})});
  if(!save.ok)throw Error('Could not prepare test cells');
  return Response.json({type:'FeatureCollection',features:cells.map(c=>({type:'Feature',geometry:c.boundary,properties:{cell_id:c.cell_id,name:'Unclaimed · test',owned:false,mine:false,color:'neutral',test:true}}))});
 }catch(e){return Response.json({error:e instanceof Error?e.message:'Test cells unavailable'},{status:400});}
});
