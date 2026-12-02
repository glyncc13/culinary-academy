const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const root=path.join(__dirname,'..');
function load(name,shared,overrides={},env={}){const exports={};const context={exports,require:n=>Object.hasOwn(overrides,n)?overrides[n]:n==='./_shared'?shared:n==='./_certificate-eligibility'?require('../netlify/functions/_certificate-eligibility'):n.startsWith('../../curriculum/')?require(path.join(root,'curriculum',path.basename(n))):require(n),Buffer,Date,console,process:{env:{STRIPE_MONTHLY_PRICE_ID:'price_test',...env}},encodeURIComponent};vm.runInNewContext(fs.readFileSync(path.join(root,'netlify/functions',name+'.js'),'utf8'),context);return exports.handler;}
const json=(statusCode,value)=>({statusCode,body:JSON.stringify(value)});
const event=(body={})=>({httpMethod:'POST',headers:{},body:JSON.stringify(body)});
test('browser module parses and referenced IDs exist',()=>{const html=fs.readFileSync(path.join(root,'membership.html'),'utf8');const ids=[...html.matchAll(/\bid="([^"]+)"/g)].map(m=>m[1]);assert.equal(new Set(ids).size,ids.length);for(const m of html.matchAll(/\$\('([^']+)'\)/g))assert.ok(ids.includes(m[1]),m[1]);const script=html.match(/<script type="module">([\s\S]*?)<\/script>/)[1].replace(/^\s*import .*;\s*/,'');new vm.Script('(async()=>{'+script+'})()');});
test('admin denies anonymous, non-admin and AAL1',async()=>{for(const [user,rows,mfa,status] of [[null,[],false,401],[{id:'u'},[],true,403],[{id:'u'},[{user_id:'u'}],false,403]]){const handler=load('academy-admin',{json,currentUser:async()=>{if(!user)throw Error();return user},db:async()=>rows,hasMfa:async()=>mfa});assert.equal((await handler(event({action:'audit'}))).statusCode,status);}});
test('assessment denies unpaid user',async()=>{const handler=load('academy-assessment',{json,currentUser:async()=>({id:'u'}),db:async()=>[]});assert.equal((await handler(event({level:1,action:'load'}))).statusCode,403);});
test('assessment rejects another user run',async()=>{const handler=load('academy-assessment',{json,currentUser:async()=>({id:'u'}),db:async p=>p.startsWith('subscriptions')?[{}]:[]});assert.equal((await handler(event({level:1,action:'submit',runId:'12345678-1234-1234-1234-123456789abc'}))).statusCode,400);});
test('certificate verification does not expose recipient',async()=>{const handler=load('academy-certificate',{json,site:()=> 'https://example.test',db:async()=>[{id:'12345678-1234-1234-1234-123456789abc',level:1,issued_at:'2026-01-01',recipient_name:'Private',user_id:'private'}]});const r=await handler({httpMethod:'GET',queryStringParameters:{id:'12345678-1234-1234-1234-123456789abc'}});assert.equal(r.statusCode,200);assert.ok(!r.body.includes('Private'));assert.ok(!r.body.includes('user_id'));});
test('existing certificate downloads as PDF',async()=>{const handler=load('academy-certificate',{json,site:()=> 'https://example.test',currentUser:async()=>({id:'u'}),db:async()=>[{id:'12345678-1234-1234-1234-123456789abc',level:1,issued_at:'2026-01-01',recipient_name:'Test Student'}]});const r=await handler(event({level:1}));assert.equal(r.statusCode,200);assert.equal(r.isBase64Encoded,true);const pdf=Buffer.from(r.body,'base64').toString();assert.ok(pdf.startsWith('%PDF-1.4'));assert.ok(pdf.includes('%%EOF'));const x=Number(pdf.match(/startxref\n(\d+)/)[1]);assert.equal(pdf.slice(x,x+4),'xref');});
test('privacy request rejects unknown type',async()=>{const handler=load('academy-privacy',{json,currentUser:async()=>({id:'u'}),db:async()=>{throw Error('must not write')}});assert.equal((await handler(event({kind:'invalid'}))).statusCode,400);});

test('concurrent checkout rejects second request and releases lease',async()=>{let locked=false;let count=0;let unblock;const wait=new Promise(r=>unblock=r);const handler=load('create-checkout-session',{json,currentUser:async()=>({id:'u'}),site:()=> 'https://example.test',db:async p=>{if(p.includes('acquire_lease')){if(locked)return false;locked=true;return true}if(p.includes('release_lease')){locked=false;return null}return [{stripe_customer_id:'cus_fixture'}]},stripe:{subscriptions:{list:async()=>({data:[]})},checkout:{sessions:{list:async()=>({data:[]}),create:async()=>{count++;await wait;return {url:'https://checkout.stripe.com/fixture'}}}}}});const first=handler(event());await new Promise(setImmediate);try{assert.equal((await handler(event())).statusCode,409)}finally{unblock()}assert.equal((await first).statusCode,200);assert.equal(count,1);assert.equal(locked,false)});
test('concurrent subscription webhook retries then deduplicates',async()=>{let locked=false,processed=false,calls=0,unblock;const wait=new Promise(r=>unblock=r);const handler=load('stripe-webhook',{json,db:async (p,o)=>{if(p.includes('acquire_lease')){if(locked)return false;locked=true;return true}if(p.includes('release_lease')){locked=false;return null}if(p.startsWith('stripe_webhook_events?on_conflict')){processed=true;return null}if(p.startsWith('stripe_webhook_events'))return processed?[{}]:[];if(p.startsWith('billing_customers'))return [{user_id:'u'}];return null},stripe:{webhooks:{constructEvent:()=>({id:'evt_fixture',type:'customer.subscription.updated',livemode:false,data:{object:{id:'sub_fixture'}}})},subscriptions:{retrieve:async()=>{calls++;await wait;return {id:'sub_fixture',customer:'cus_fixture',items:{data:[{price:{id:'price_test'}}]},status:'active'}}}}});const first=handler(event());await new Promise(setImmediate);try{assert.equal((await handler(event())).statusCode,503)}finally{unblock()}assert.equal((await first).statusCode,200);assert.equal(JSON.parse((await handler(event())).body).duplicate,true);assert.equal(calls,1);assert.equal(locked,false)});
test('administrator audit correlates successful and failed module creation',async()=>{for(const failure of [false,true]){const records=[];const handler=load('academy-admin',{json,currentUser:async()=>({id:'u'}),hasMfa:async()=>true,db:async(p,o)=>{if(p.startsWith('academy_admins'))return [{}];if(p==='academy_admin_audit'){records.push(JSON.parse(o.body));return null}if(failure)throw Error('fixture failure');return null}});assert.equal((await handler(event({action:'createModule',level:1,title:'Fixture',slug:'fixture',position:1}))).statusCode,failure?500:200);assert.deepEqual(records.map(r=>r.outcome),['attempted',failure?'failed':'succeeded']);assert.equal(records[0].request_id,records[1].request_id)}});
test('question rotation requires MFA and explicit confirmation',async()=>{for(const mfa of [false,true]){const handler=load('academy-rotate-questions',{json,currentUser:async()=>({id:'u'}),hasMfa:async()=>mfa,db:async p=>{assert.ok(p.startsWith('academy_admins'));return [{}]}});assert.equal((await handler(event())).statusCode,mfa?400:403)}});

test('curriculum contains 50 unique structured lessons',()=>{const rows=[1,2,3].flatMap(n=>require('../curriculum/level-'+n+'.json'));assert.equal(rows.length,50);assert.equal(new Set(rows.map(r=>r.title)).size,50);for(const r of rows){assert.equal(r.status,'draft');assert.ok(r.method.length>=4);assert.equal(r.knowledgeChecks.length,2);assert.ok(r.practical&&r.objectives.length&&r.equipment.length)}});
test('learning admin operations require MFA',async()=>{const handler=load('academy-learning',{json,currentUser:async()=>({id:'u'}),hasMfa:async()=>false,db:async()=>[{}]});for(const action of ['preview','import','queue','review','drafts','approve'])assert.equal((await handler(event({action}))).statusCode,403)});
test('curriculum import fails closed on a database with the legacy import RPC',async()=>{
 const previewFlags=[];
 const handler=load('academy-learning',{json,currentUser:async()=>({id:'admin'}),hasMfa:async()=>true,db:async(path,options)=>{
  if(path.startsWith('academy_admins?'))return [{}];
  assert.equal(path,'rpc/academy_import_curriculum');
  const {p_actor,p_rows,p_preview}=JSON.parse(options.body);
  assert.equal(p_actor,'admin');
  previewFlags.push(p_preview);
  return p_rows.map(lesson=>({title:lesson.title,action:'preserve existing ID'}));
 }});
 const response=await handler(event({action:'import',confirm:'IMPORT DRAFT CURRICULUM'}));
 assert.equal(response.statusCode,409);
 assert.match(JSON.parse(response.body).error,/approval-preserving database migration/);
 assert.deepEqual(previewFlags,[true]);
});
test('curriculum import requires explicit confirmation and reports applied draft actions',async()=>{
 const previewFlags=[];
 const handler=load('academy-learning',{json,currentUser:async()=>({id:'admin'}),hasMfa:async()=>true,db:async(path,options)=>{
  if(path.startsWith('academy_admins?'))return [{}];
  assert.equal(path,'rpc/academy_import_curriculum');
  const {p_actor,p_rows,p_preview}=JSON.parse(options.body);
  assert.equal(p_actor,'admin');
  assert.equal(p_rows.length,50);
  previewFlags.push(p_preview);
  return p_rows.map((lesson,index)=>({title:lesson.title,draft_action:index?'unchanged':p_preview?'update_unapproved':'retain_approved'}));
 }});
 assert.equal((await handler(event({action:'import'}))).statusCode,400);
 assert.deepEqual(previewFlags,[]);
 const response=await handler(event({action:'import',confirm:'IMPORT DRAFT CURRICULUM',p_actor:'other'}));
 assert.equal(response.statusCode,200);
 assert.equal(JSON.parse(response.body).rows[0].draft_action,'retain_approved');
 assert.deepEqual(previewFlags,[true,false]);
});
test('learning content denies unpaid student',async()=>{const handler=load('academy-learning',{json,currentUser:async()=>({id:'u'}),db:async()=>[]});assert.equal((await handler(event({action:'content',lesson_id:'12345678-1234-1234-1234-123456789abc'}))).statusCode,403)});
test('practical submission derives student identity from authenticated user',async()=>{const handler=load('academy-learning',{json,currentUser:async()=>({id:'u'}),db:async(p,o)=>{assert.equal(p,'rpc/academy_submit_practical');assert.equal(JSON.parse(o.body).p_user,'u');return 'fixture'}});assert.equal((await handler(event({action:'submit',user_id:'other',lesson_id:'12345678-1234-1234-1234-123456789abc',evidence:'Synthetic evidence for supervised exercise'}))).statusCode,200)});

test('competency status uses authenticated identity for all levels',async()=>{const calls=[];const handler=load('academy-learning',{json,currentUser:async()=>({id:'u'}),db:async(p,o)=>{if(p.startsWith('rpc/')){const x=JSON.parse(o.body);assert.equal(x.p_user,'u');calls.push(x.p_level);return x.p_level===1}assert.ok(p.includes('user_id=eq.u'));return []}});const r=await handler(event({action:'competency',user_id:'other'}));assert.equal(r.statusCode,200);assert.deepEqual(calls,[1,2,3]);assert.equal(JSON.parse(r.body).levels[0].practicalEligible,true)});
test('supervisor endpoints deny sessions without MFA',async()=>{const handler=load('academy-learning',{json,currentUser:async()=>({id:'u'}),hasMfa:async()=>false,db:async()=>{throw Error('must not query')}});for(const action of ['supervisorStatus','supervisorQueue','mark'])assert.equal((await handler(event({action}))).statusCode,403)});
test('supervisor queue restricts queries to allocated students',async()=>{const id='12345678-1234-1234-1234-123456789abc';const handler=load('academy-learning',{json,currentUser:async()=>({id:'u'}),hasMfa:async()=>true,db:async p=>{if(p.startsWith('academy_supervisors'))return [{}];if(p.startsWith('academy_supervisor_students')){assert.ok(p.includes('supervisor_id=eq.u'));return [{student_id:id}]}assert.ok(p.includes('user_id=in.('+id+')'));return []}});assert.equal((await handler(event({action:'supervisorQueue'}))).statusCode,200)});

test('certificate journey requires membership, theory, lessons and practical competency before issuance',async()=>{
for(const missing of ['membership','theory','lessons','practical',null]){
let issued=null,writes=0;
const handler=load('academy-certificate',{json,site:()=> 'https://example.test',currentUser:async()=>({id:'student'}),db:async(p,o)=>{
if(p.startsWith('academy_certificates?on_conflict')){assert.equal(missing,null);const x=JSON.parse(o.body);assert.equal(x.user_id,'student');writes++;issued={...x,id:'12345678-1234-1234-1234-123456789abc',issued_at:'2026-01-01'};return null}
if(p.startsWith('academy_certificates?'))return issued?[issued]:[];
if(p.startsWith('subscriptions'))return missing==='membership'?[]:[{}];
if(p.startsWith('academy_attempts'))return missing==='theory'?[]:[{}];
if(p.startsWith('academy_modules'))return [{slug:'module'}];
if(p.startsWith('academy_module_lessons'))return [{module_slug:'module',lesson_id:'lesson'}];
if(p.startsWith('academy_catalogue'))return [{lesson_id:'lesson'}];
if(p.startsWith('lessons?'))return [{id:'lesson'}];
if(p.startsWith('academy_progress'))return missing==='lessons'?[]:[{lesson_id:'lesson'}];
if(p==='rpc/academy_practical_eligible'){assert.equal(JSON.parse(o.body).p_user,'student');return missing!=='practical'}
throw Error('Unexpected query '+p);
}});
const result=await handler(event({level:1,name:'Test Student',consent:true,user_id:'other'}));
assert.equal(result.statusCode,missing?403:200,missing||'eligible');
assert.equal(writes,missing?0:1);
if(!missing)assert.ok(Buffer.from(result.body,'base64').toString().startsWith('%PDF-1.4'));
}
});

test('scheduled cleanup is opt-in and retains failed deletion records',async()=>{
const id='11111111-1111-4111-8111-111111111111',object_path=id+'/'+id+'/'+id;
for(const mode of ['disabled','invalid','failure','success']){
let deletes=0,patches=0,queries=0;
const handler=load('academy-evidence-cleanup',{json,db:async(p,o)=>{queries++;if(p.startsWith('rpc/'))return [{id,object_path:mode==='invalid'?'unsafe':object_path}];assert.ok(p.includes('attached=eq.false&cancelled_at=not.is.null'));assert.equal(o.method,'PATCH');patches++;return null}},{'@supabase/supabase-js':{createClient:()=>({storage:{from:bucket=>{assert.equal(bucket,'academy-evidence');return {remove:async paths=>{deletes++;assert.equal(paths[0],object_path);return {error:mode==='failure'?Error('fixture'):null}}}}}})}},{ACADEMY_ENABLE_EVIDENCE_CLEANUP:mode==='disabled'?'false':'true'});
const result=await handler();
assert.equal(result.statusCode,['invalid','failure'].includes(mode)?503:200);
assert.equal(deletes,['failure','success'].includes(mode)?1:0);
assert.equal(patches,mode==='success'?1:0);
if(mode==='disabled')assert.equal(queries,0);
}
});

test('learning rejects missing identity before database access',async()=>{
const handler=load('academy-learning',{json,currentUser:async()=>null,db:async()=>{assert.fail('Unexpected database access')}});
assert.equal((await handler(event({action:'mine'}))).statusCode,401);
});
test('invalid administrator approval cannot fall through to legacy marking',async()=>{
let writes=0;const handler=load('academy-learning',{json,currentUser:async()=>({id:'admin'}),hasMfa:async()=>true,db:async p=>{if(p.startsWith('academy_admins'))return [{}];writes++;return true}});
const id='12345678-1234-1234-1234-123456789abc';
assert.equal((await handler(event({action:'approve',id,status:'competent',feedback:'Legacy bypass attempt'}))).statusCode,400);
assert.equal((await handler(event({action:'review',id,status:'competent',feedback:'Legacy bypass attempt'}))).statusCode,403);
assert.equal(writes,0);
});
test('supervisor permission changes require MFA and explicit confirmation',async()=>{
const id='12345678-1234-1234-1234-123456789abc';for(const mfa of [false,true]){let writes=0;const handler=load('academy-learning',{json,currentUser:async()=>({id:'admin'}),hasMfa:async()=>mfa,db:async(p,o)=>{if(p.startsWith('academy_admins'))return [{}];assert.equal(p,'rpc/academy_change_supervisor');assert.equal(JSON.parse(o.body).p_actor,'admin');writes++;return true}});assert.equal((await handler(event({action:'changeSupervisor',operation:'revoke',supervisor_id:id}))).statusCode,mfa?400:403);assert.equal((await handler(event({action:'changeSupervisor',operation:'revoke',supervisor_id:id,confirm:'REVOKE'}))).statusCode,mfa?200:403);assert.equal(writes,mfa?1:0)}
});

test('concurrent certificate requests return the same persisted certificate',async()=>{
let issued=null,attempts=0,release;const barrier=new Promise(r=>release=r);
const handler=load('academy-certificate',{json,site:()=> 'https://example.test',currentUser:async()=>({id:'student'}),db:async(p,o)=>{
if(p.startsWith('academy_certificates?on_conflict')){assert.equal(o.headers.Prefer,'resolution=ignore-duplicates');attempts++;if(attempts===2)release();await barrier;if(!issued)issued={...JSON.parse(o.body),id:'12345678-1234-1234-1234-123456789abc',issued_at:'2026-01-01'};return null}
if(p.startsWith('academy_certificates?'))return issued?[issued]:[];
if(p.startsWith('subscriptions')||p.startsWith('academy_attempts'))return [{}];
if(p.startsWith('academy_modules'))return [{slug:'module'}];
if(p.startsWith('academy_module_lessons'))return [{module_slug:'module',lesson_id:'lesson'}];
if(p.startsWith('academy_catalogue')||p.startsWith('academy_progress'))return [{lesson_id:'lesson'}];
if(p.startsWith('lessons?'))return [{id:'lesson'}];
if(p==='rpc/academy_practical_eligible')return true;
throw Error('Unexpected query');
}});
const results=await Promise.all([handler(event({level:1,name:'First Student',consent:true})),handler(event({level:1,name:'Second Student',consent:true}))]);
assert.equal(attempts,2);assert.equal(results[0].statusCode,200);assert.equal(results[1].statusCode,200);assert.equal(results[0].body,results[1].body);
});

 test('certificate rejects malformed requests before accessing student records',async()=>{
 for(const [user,body,status] of [[null,'{}',401],[{id:'u'},'{',400],[{id:'u'},'null',400],[{id:'u'},'[]',400],[{id:'u'},' '.repeat(4097),413],[{id:'u'},'{"level":4}',400]]){
 const handler=load('academy-certificate',{json,currentUser:async()=>user,db:async()=>{assert.fail('Unexpected database access')}});
 assert.equal((await handler({httpMethod:'POST',body})).statusCode,status);
 }
 });

test('failed invoice queues only current unpaid academy invoice before recording event',async()=>{
 for(const paid of [false,true]){
  const writes=[];
  const invoice={id:'in_fixture',customer:'cus_fixture',subscription:'sub_fixture',livemode:false,status:paid?'paid':'open',paid,attempted:true};
  const handler=load('stripe-webhook',{json,stripe:{webhooks:{constructEvent:()=>({id:'evt_fixture',type:'invoice.payment_failed',livemode:false,data:{object:invoice}})},invoices:{retrieve:async()=>invoice}},db:async(p,o)=>{
   if(o?.method==='POST'){writes.push([p,JSON.parse(o.body)]);return null;}
   if(p.startsWith('subscriptions?')){assert.match(p,/stripe_price_id=eq.price_test/);return [{user_id:'student'}];}
   return [];
  }});
  assert.equal((await handler(event())).statusCode,200);
  assert.equal(writes.length,paid?1:2);
  if(!paid)assert.deepEqual(writes[0][1],{user_id:'student',kind:'payment_failed',event_key:'in_fixture'});
  assert.match(writes.at(-1)[0],/^stripe_webhook_events/);
 }
});

test('formative dashboard is disabled by default',async()=>{
 const h=load('academy-learning',{json,currentUser:async()=>({id:'student'}),db:async()=>{throw Error('no database read expected')}});
 assert.deepEqual(JSON.parse((await h(event({action:'formativeDashboard'}))).body),{enabled:false});
});
test('formative save is scoped to authenticated student and computes score server side',async()=>{
 const id='12345678-1234-1234-1234-123456789abc';
 const lesson=require('../curriculum/level-1.json')[0];
 const questions=require('../curriculum/level-1-formative-bank.json').filter(q=>q.lesson_title===lesson.title);
 const writes=[];
 const h=load('academy-learning',{json,currentUser:async()=>({id:'student'}),db:async(p,o)=>{
 if(p.startsWith('subscriptions?'))return [{}];
 if(p.startsWith('lessons?'))return [{id}];
 if(p.startsWith('academy_curriculum_drafts?'))return [{content:lesson}];
 if(o?.method==='POST'){writes.push(JSON.parse(o.body));return null}
 return [];
 }},{},{ACADEMY_ENABLE_LEVEL1_FORMATIVE:'true'});
 const result=await h(event({action:'saveFormative',lesson_id:id,user_id:'other',score:999,answers:questions.map(q=>q.correct_index)}));
 assert.equal(result.statusCode,200);assert.equal(writes.length,1);assert.equal(writes[0].user_id,'student');assert.equal(writes[0].score,5);
 assert.equal((await h(event({action:'saveFormative',lesson_id:id,answers:[99,99,99,99,99]}))).statusCode,400);
 assert.equal(writes.length,1);
});
test('formative practice requires active membership',async()=>{
 const h=load('academy-learning',{json,currentUser:async()=>({id:'student'}),db:async()=>[]},{},{ACADEMY_ENABLE_LEVEL1_FORMATIVE:'true'});
 assert.equal((await h(event({action:'formativeDashboard'}))).statusCode,403);
});

test('learner performance requires MFA and an exact UUID', async () => {
  for (const [mfa, expected] of [[false, 403], [true, 400]]) {
    const handler = load('academy-admin', {json, currentUser: async () => ({id: 'admin'}), hasMfa: async () => mfa,
      db: async path => {
        assert.match(path, /^academy_admins\?/);
        return [{}];
      }});
    assert.equal((await handler(event({action: 'studentPerformance', id: 'other&limit=1000'}))).statusCode, expected);
  }
});

test('learner performance is scoped, bounded and audited without private assessment evidence', async () => {
  const id = '12345678-1234-4234-8234-123456789abc';
  const records = [], reads = [];
  const handler = load('academy-admin', {json, currentUser: async () => ({id: 'admin'}), hasMfa: async () => true,
    db: async (path, options) => {
      if (path.startsWith('academy_admins?')) return [{}];
      if (path === 'academy_admin_audit') {records.push(JSON.parse(options.body));return null;}
      assert.ok(path.includes('&user_id=eq.' + id));
      assert.ok(path.endsWith('&limit=21'));
      assert.doesNotMatch(path, /evidence|feedback|answers|recipient_name|email/);
      reads.push(path.split('?')[0]);
      return path.startsWith('academy_attempts?') ? Array.from({length: 21}, () => ({level: 1, score: 90, passed: true})) : [];
    }});
  const response = await handler(event({action: 'studentPerformance', id}));
  assert.equal(response.statusCode, 200);
  const {report} = JSON.parse(response.body);
  assert.deepEqual(reads, ['academy_progress', 'academy_attempts', 'academy_practical_submissions']);
  assert.equal(report.theory.rows.length, 20);
  assert.equal(report.theory.hasMore, true);
  assert.deepEqual(report.lessons, {rows: [], hasMore: false});
  assert.deepEqual(records.map(record => [record.target, record.outcome]), [[id, 'attempted'], [id, 'succeeded']]);
  assert.equal(records[0].request_id, records[1].request_id);
});

test('publishing a missing lesson returns not found and records failure', async () => {
  const id = '12345678-1234-4234-8234-123456789abc';
  const records = [];
  const handler = load('academy-admin', {json, currentUser: async () => ({id: 'admin'}), hasMfa: async () => true,
    db: async (path, options) => {
      if (path.startsWith('academy_admins?')) return [{}];
      if (path === 'academy_admin_audit') {records.push(JSON.parse(options.body));return null;}
      assert.equal(path, 'lessons?id=eq.' + id + '&select=id');
      assert.equal(options.headers.Prefer, 'return=representation');
      assert.deepEqual(JSON.parse(options.body), {status: 'published'});
      return [];
    }});
  assert.equal((await handler(event({action: 'publishLesson', id, status: 'published'}))).statusCode, 404);
  assert.deepEqual(records.map(record => record.outcome), ['attempted', 'failed']);
});

test('certificate verification distinguishes valid, revoked and missing without identity data', async () => {
  const id = '12345678-1234-4234-8234-123456789abc';
  for (const [revoked, expected] of [[false, 'valid'], [true, 'revoked'], [null, 'not_found']]) {
    const handler = load('academy-certificate', {json, site:()=> 'https://example.test',
      db:async path => {
        assert.equal(path, 'academy_certificates?select=id,level,issued_at,revoked_at&id=eq.' + id);
        return revoked === null ? [] : [{id, level: 2, issued_at: '2026-01-01', revoked_at: revoked?'2026-02-01':null,
          recipient_name: 'Private learner', user_id: 'private'}];
      }});
    const response = await handler({httpMethod: 'GET', queryStringParameters: {id}});
    const body = JSON.parse(response.body);
    assert.equal(response.statusCode, 200);
    assert.equal(body.status, expected);
    assert.equal(body.valid, expected === 'valid');
    assert.doesNotMatch(response.body, /Private learner|recipient_name|user_id/);
  }
});

test('certificate PDF contains a clickable verification destination with valid object offsets', async () => {
  const id = '12345678-1234-4234-8234-123456789abc';
  const handler = load('academy-certificate', {json, site:()=> 'https://example.test',
    currentUser:async()=>({id:'fixture'}), db:async()=>[{id, level:1, issued_at:'2026-01-01', recipient_name:'Fixture Learner'}]});
  const response = await handler(event({level: 1}));
  assert.equal(response.statusCode, 200);
  const pdf = Buffer.from(response.body, 'base64').toString();
  assert.match(pdf, /\/Annots \[6 0 R\]/);
  assert.ok(pdf.includes('/Subtype /Link') && pdf.includes('/URI (https://example.test/?verify='+id+')'));
  const index = Number(pdf.match(/startxref\n(\d+)/)[1]);
  const [, start, , ...lines] = pdf.slice(index).split('\n');
  assert.equal(start, '0 7');
  for (let i=1;i<=6;i++) assert.ok(pdf.slice(Number(lines[i-1].slice(0,10))).startsWith(i+' 0 obj\n'));
});

test('advanced guided practice requires an approved published lesson and explicit feature enablement', async () => {
  const id='12345678-1234-4234-8234-123456789abc';
  for(const level of [2,3]){
    const expected=require('../curriculum/level-'+level+'.json')[0];
    for(const [flag,approved,visible,member,status,hasPractice] of [
      ['true',true,true,true,200,true],
      ['',true,true,true,200,false],
      ['true',false,true,true,200,false],
      ['true',true,false,true,404,false],
      ['true',true,true,false,403,false],
    ]){
      const handler=load('academy-learning',{json,currentUser:async()=>({id:'student'}),db:async query=>{
        if(query.startsWith('subscriptions?'))return member?[{}]:[];
        if(query.startsWith('lessons?')){assert.ok(query.includes('id=eq.'+id)&&query.includes('status=eq.published'));return visible?[{id}]:[]}
        assert.equal(query,'academy_curriculum_drafts?select=content&approved=eq.true&lesson_id=eq.'+id);
        return approved?[{content:expected}]:[];
      }},{},{ACADEMY_ENABLE_ADVANCED_PRACTICE:flag});
      const response=await handler(event({action:'content',lesson_id:id}));
      assert.equal(response.statusCode,status);
      const document=JSON.parse(response.body);
      assert.equal(Boolean(document.guidedPractice),hasPractice);
      if(hasPractice)assert.deepEqual(Object.keys(document.guidedPractice),['scenario','feedback','evidence','safety','criteria']);
    }
  }
});

test('supervisor queue checks allocation for a filtered learner before fetching evidence', async()=>{
  const id='12345678-1234-4234-8234-123456789abc';
  const handler=load('academy-learning',{json,currentUser:async()=>({id:'supervisor'}),hasMfa:async()=>true,db:async query=>{
    if(query.startsWith('academy_supervisors?'))return [{}];
    assert.equal(query,'academy_supervisor_students?select=student_id&supervisor_id=eq.supervisor&student_id=eq.'+id+'&limit=1');
    return [];
  }});
  const response=await handler(event({action:'supervisorQueue',student_id:id}));
  assert.equal(response.statusCode,200);
  assert.deepEqual(JSON.parse(response.body),{rows:[],hasMore:false,assignmentLimit:false});
});

test('supervisor marking validates the complete rubric and binds the decision to the authenticated account',async()=>{
  const id='12345678-1234-4234-8234-123456789abc';
  const calls=[];
  const handler=load('academy-learning',{json,currentUser:async()=>({id:'supervisor'}),hasMfa:async()=>true,db:async(query,options)=>{
    if(query.startsWith('academy_supervisors?'))return [{}];
    assert.equal(query,'rpc/academy_mark_practical');
    calls.push(JSON.parse(options.body));return false;
  }});
  const rubric={safety:1,preparation:2,technique:2,quality:3,organisation:2,reflection:2};
  assert.equal((await handler(event({action:'mark',id,rubric:{...rubric,safety:'1'},feedback:'Revise'}))).statusCode,400);
  assert.equal((await handler(event({action:'mark',id,rubric,feedback:'  '}))).statusCode,400);
  const result=await handler(event({action:'mark',id,rubric,feedback:' Repeat safely ',actor:'another'}));
  assert.equal(result.statusCode,200);
  assert.deepEqual(calls,[{p_actor:'supervisor',p_id:id,p_rubric:rubric,p_feedback:'Repeat safely'}]);
  assert.deepEqual(JSON.parse(result.body),{competent:false});
});

test('assessment eligibility and new issuance agree when practical work is outstanding or complete',async()=>{
 const student='11111111-1111-4111-8111-111111111111';
 for(const practical of [false,true]){
  let certificate=null;
  const lesson={module_slug:'foundation',lesson_id:'published'};
  const db=async(query,options)=>{
   if(query.startsWith('subscriptions?'))return [{}];
   if(query.startsWith('academy_questions?'))return [{id:'question'}];
   if(query==='rpc/academy_start_run')return {id:'run',questions:[]};
   if(query.startsWith('academy_attempts?'))return [{id:'pass',score:80,passed:true}];
   if(query.startsWith('academy_modules?'))return [{slug:'foundation'}];
   if(query.startsWith('academy_module_lessons?'))return [
    lesson,{...lesson,lesson_id:'draft'},{...lesson,lesson_id:'unlisted'},
    {module_slug:'other-level',lesson_id:'other'},
   ];
   if(query.startsWith('academy_catalogue?'))return ['published','draft','other'].map(lesson_id=>({lesson_id}));
   if(query.startsWith('lessons?')){
    assert.match(query,/status=eq\.published/);
    return ['published','unlisted','other'].map(id=>({id}));
   }
   if(query.startsWith('academy_progress?'))return [{lesson_id:'published'}];
   if(query==='rpc/academy_practical_eligible'){
    assert.deepEqual(JSON.parse(options.body),{p_user:student,p_level:1});
    return practical;
   }
   if(query.startsWith('academy_certificates?on_conflict')){
    assert.equal(practical,true);
    certificate={...JSON.parse(options.body),id:'22222222-2222-4222-8222-222222222222',issued_at:'2026-12-01'};
    return null;
   }
   if(query.startsWith('academy_certificates?'))return certificate?[certificate]:[];
   assert.fail('Unexpected query '+query);
  };
  const shared={json,db,currentUser:async()=>({id:student}),site:()=> 'https://example.test'};
  const assessment=await load('academy-assessment',shared)(event({action:'load',level:1}));
  assert.equal(assessment.statusCode,200);
  const result=JSON.parse(assessment.body);
  assert.equal(result.eligible,practical);
  assert.deepEqual(result.requirements,{theory:true,lessons:true,practical});
  const issue=await load('academy-certificate',shared)(event({level:1,name:'Fixture Learner',consent:true}));
  assert.equal(issue.statusCode,practical?200:403);
  if(!practical)assert.match(issue.body,/competent practical assignment/);
 }
});

test('repeat downloads work without a fresh eligibility check until an administrator revokes the certificate',async()=>{
 const issued={id:'22222222-2222-4222-8222-222222222222',level:1,issued_at:'2026-12-01',recipient_name:'Fixture Learner'};
 const audit=[];
 const db=async(query,options)=>{
  if(query==='academy_certificates?user_id=eq.student&level=eq.1')return [issued];
  if(query==='academy_certificates?select=id,level,issued_at,revoked_at&id=eq.'+issued.id)return [issued];
  if(query==='academy_admins?select=user_id&user_id=eq.admin')return [{user_id:'admin'}];
  if(query==='academy_admin_audit'){
   assert.equal(options.method,'POST');
   audit.push(JSON.parse(options.body));
   return null;
  }
  assert.equal(query,'academy_certificates?id=eq.'+issued.id+'&revoked_at=is.null');
  assert.equal(options.method,'PATCH');
  assert.equal(options.headers.Prefer,'return=representation');
  if(issued.revoked_at)return [];
  issued.revoked_at=JSON.parse(options.body).revoked_at;
  assert.ok(Number.isFinite(Date.parse(issued.revoked_at)));
  return [issued];
 };
 const handler=load('academy-certificate',{json,site:()=> 'https://example.test',currentUser:async()=>({id:'student'}),
  db});
 const first=await handler(event({level:1}));
 const repeat=await handler(event({level:1}));
 assert.equal(first.statusCode,200);
 assert.equal(repeat.statusCode,200);
 assert.equal(repeat.body,first.body);

 const verify=()=>handler({httpMethod:'GET',queryStringParameters:{id:issued.id}});
 assert.equal(JSON.parse((await verify()).body).status,'valid');
 const revoke=event({action:'revokeCertificate',id:issued.id});
 const unverified=load('academy-admin',{json,db,currentUser:async()=>({id:'admin'}),hasMfa:async()=>false});
 assert.equal((await unverified(revoke)).statusCode,403);
 assert.deepEqual(audit,[]);
 const verified=load('academy-admin',{json,db,currentUser:async()=>({id:'admin'}),hasMfa:async()=>true});
 assert.equal((await verified(revoke)).statusCode,200);
 assert.equal((await verified(revoke)).statusCode,404);
 assert.deepEqual(audit.map(row=>[row.actor,row.action,row.target,row.outcome]),[
  ['admin','revokeCertificate',issued.id,'attempted'],
  ['admin','revokeCertificate',issued.id,'succeeded'],
  ['admin','revokeCertificate',issued.id,'attempted'],
  ['admin','revokeCertificate',issued.id,'failed'],
 ]);
 const publicResult=JSON.parse((await verify()).body);
 assert.equal(publicResult.status,'revoked');
 assert.equal(publicResult.valid,false);
 assert.ok(!Object.hasOwn(publicResult,'recipient_name'));
 const blocked=await handler(event({level:1,name:'Fixture Learner',consent:true}));
 assert.equal(blocked.statusCode,403);
 assert.equal(JSON.parse(blocked.body).error,'Certificate unavailable');
});

test('the published lesson rule still requires a listed published lesson in each module',async()=>{
 const {certificateEligibility}=require('../netlify/functions/_certificate-eligibility');
 const db=async query=>{
  if(query.startsWith('academy_attempts?'))return [{}];
  if(query.startsWith('academy_modules?'))return [{slug:'covered'},{slug:'draft-only'}];
  if(query.startsWith('academy_module_lessons?'))return [{module_slug:'covered',lesson_id:'published'},{module_slug:'draft-only',lesson_id:'draft'}];
  if(query.startsWith('academy_catalogue?'))return [{lesson_id:'published'},{lesson_id:'draft'}];
  if(query.startsWith('lessons?'))return [{id:'published'}];
  if(query.startsWith('academy_progress?'))return [{lesson_id:'published'},{lesson_id:'draft'}];
  if(query==='rpc/academy_practical_eligible')return true;
  assert.fail('Unexpected query '+query);
 };
 assert.deepEqual(await certificateEligibility(db,'student',1),{
  eligible:false,requirements:{theory:true,lessons:false,practical:true},lessonsAvailable:false,
 });
});
