import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import {syncGateway} from '../src/sync-gateway.js';
import worker from '../src/worker.js';
const old='https://ai-quota-bar.pages.dev', backend='https://aqb-example.pages.dev';
const key='k'.repeat(40);
const admin='test-administrator-token-at-least-32-characters';
const edge={SYNC_BACKEND_ORIGIN:backend,SYNC_GATEWAY_KEY:key,USAGE_ADMIN_TOKEN:admin,SYNC_TOKEN:'legacy-token'};
const upstream={SYNC_GATEWAY_KEY:key};
const migration=readFileSync(new URL('../migrations/0002_local_usage.sql',import.meta.url),'utf8');

function usageEnvironment() {
 const db=new DatabaseSync(':memory:'); db.exec(migration);
 const DB={
  prepare(sql) { const statement=db.prepare(sql); let args=[];
   return {bind(...values) {args=values;return this;},async all() {return {results:statement.all(...args)};},async run() {return {meta:{changes:Number(statement.run(...args).changes)}};}};
  },
  async batch(statements) { db.exec('BEGIN'); try {const result=[]; for(const statement of statements) result.push(await statement.run()); db.exec('COMMIT'); return result;} catch(error) {db.exec('ROLLBACK'); throw error;} }
 };
 return {db,env:{...upstream,USAGE_ADMIN_TOKEN:'distinct-target-admin-credential-long-enough',SYNC_TOKEN:'legacy-token',DB}};
}

test('old client keeps URL, body, credentials, origin, rate-limit identity and response',async()=>{
 const req=new Request(old+'/v1/team/test?q=%2F',{method:'POST',body:'payload',headers:{
   authorization:'Bearer fixture',cookie:'team=fixture',origin:old,'cf-connecting-ip':'192.0.2.3','x-aqb-gateway-client-ip':'untrusted'
 }});
 const response=await syncGateway(req,edge,assert.fail,async forwarded=>{
   assert.equal(forwarded.url,backend+'/v1/team/test?q=%2F');
   assert.equal(forwarded.redirect,'manual');
   return syncGateway(forwarded,upstream,async verified=>{
     assert.equal(verified.url,req.url);
     assert.equal(verified.headers.get('origin'),old);
     assert.equal(verified.headers.get('cookie'),'team=fixture');
     assert.equal(verified.headers.get('authorization'),'Bearer fixture');
     assert.equal(verified.headers.get('cf-connecting-ip'),'192.0.2.3');
     assert.equal(verified.headers.has('x-aqb-gateway-key'),false);
     assert.equal(await verified.text(),'payload');
     return new Response('ok',{status:201,headers:{'set-cookie':'team=updated; HttpOnly'}});
   });
 });
 assert.equal(response.status,201);
 assert.equal(response.headers.get('set-cookie'),'team=updated; HttpOnly');
});
test('private origin rejects direct calls; public static requests stay local',async()=>{
 const req=new Request(backend+'/v1/health');
 assert.equal((await syncGateway(req,upstream,assert.fail)).status,403);
 const asset=new Request(old+'/team');
 assert.equal(syncGateway(asset,edge,r=>r,assert.fail),asset);
});

test('legacy USAGE_ADMIN_TOKEN reaches the real device provisioning handler',async()=>{
 const {db,env}=usageEnvironment();
 const requestFor=(token,deviceID)=>new Request(old+'/v1/usage/devices',{method:'POST',headers:{authorization:`Bearer ${token}`,'content-type':'application/json'},body:JSON.stringify({teamID:'fixture-team',memberID:'fixture-member',memberName:'Fixture',deviceID})});
 let edgeRequest;
 const response=await syncGateway(requestFor(admin,'fixture-device'),edge,assert.fail,async forwarded=>{
  edgeRequest=forwarded;
  return worker.fetch(forwarded,env);
 });
 assert.equal(response.status,200);
 const body=await response.json();
 assert.equal(body.ok,true);
 assert.equal(body.identity.device_id,'fixture-device');
 assert.equal(edgeRequest.headers.has('authorization'),false);
 assert.equal(edgeRequest.headers.get('x-aqb-gateway-key'),key);
 const denied=await syncGateway(requestFor('legacy-token','rejected-device'),edge,assert.fail,forwarded=>worker.fetch(forwarded,env));
 assert.equal(denied.status,401);
 const forged=requestFor(env.USAGE_ADMIN_TOKEN,'forged-device');
 forged.headers.set('x-aqb-authorized-provisioning','1');
 assert.equal((await syncGateway(forged,edge,assert.fail,assert.fail)).status,401);
 const revoke=new Request(old+'/v1/usage/devices/revoke',{method:'POST',headers:{authorization:'Bearer '+admin},body:JSON.stringify({teamID:'fixture-team',deviceID:'fixture-device'})});
 assert.equal((await syncGateway(revoke,edge,assert.fail,f=>worker.fetch(f,env))).status,200);
 assert.equal(db.prepare('select revoked from usage_devices').get().revoked,1);
 db.close();
});
