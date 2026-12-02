const {db,json,currentUser,hasMfa}=require('./_shared');
const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const bank=[...require('../../curriculum/level-1.json'),...require('../../curriculum/level-2.json'),...require('../../curriculum/level-3.json')];
const draftActions=['create','update_unapproved','unchanged','retain_approved'];
exports.handler=async event=>{
 if(event.httpMethod!=='POST')return json(405,{error:'POST required'});
 let u;try{u=await currentUser(event)}catch{return json(401,{error:'Sign in required'})}
 if(!u?.id)return json(401,{error:'Sign in required'});
 try{
 if((event.body||'').length>20000)return json(413,{error:'Request too large'});
 const x=JSON.parse(event.body||'{}');
 const rpc=(name,args)=>db('rpc/'+name,{method:'POST',body:JSON.stringify(args)});
 if(['supervisorQueue','mark','supervisorStatus'].includes(x.action)){
 if(!await hasMfa(event,u)||!(await db('academy_supervisors?select=user_id&user_id=eq.'+u.id)).length)return json(403,{error:'Supervisor MFA required'});
 if(x.action==='supervisorStatus')return json(200,{ok:true});
 if(x.action==='supervisorQueue'){
 const student=x.student_id;
 if(student!==undefined&&!uuid(student))return json(400,{error:'Invalid learner account UUID'});
 const assignments=await db('academy_supervisor_students?select=student_id&supervisor_id=eq.'+u.id+
   (student?'&student_id=eq.'+student+'&limit=1':'&order=student_id.asc&limit=101'));
 const ids=assignments.slice(0,100).map(a=>a.student_id).filter(uuid);
 const limit=50;
 const rows=ids.length?await db('academy_practical_submissions?select=id,user_id,lesson_id,evidence,created_at,lessons(title)&status=eq.pending&user_id=in.('+
   ids.join(',')+')&order=created_at.asc,id.asc&limit='+(limit+1)):[];
 return json(200,{rows:rows.slice(0,limit),hasMore:rows.length>limit,assignmentLimit:assignments.length>100});
 }
 const keys=['safety','preparation','technique','quality','organisation','reflection'];
 const feedback=typeof x.feedback==='string'?x.feedback.trim():'';
 if(!uuid(x.id)||!x.rubric||Object.keys(x.rubric).length!==keys.length||
   keys.some(key=>![0,1,2,3].includes(x.rubric[key]))||!feedback||feedback.length>4000)
  return json(400,{error:'Complete all six ratings and supervisor feedback'});
 return json(200,{competent:await rpc('academy_mark_practical',{p_actor:u.id,p_id:x.id,p_rubric:x.rubric,p_feedback:feedback})});
 }
 if(['preview','import','queue','review','drafts','approve','allocate','allocations','changeSupervisor'].includes(x.action)){
 if(!(await db('academy_admins?select=user_id&user_id=eq.'+u.id)).length||!await hasMfa(event,u))return json(403,{error:'Administrator MFA required'});
 if(x.action==='allocations')return json(200,{rows:await db('academy_supervisor_students?select=supervisor_id,student_id&order=supervisor_id,student_id&limit=200'),supervisors:await db('academy_supervisors?select=user_id&order=user_id&limit=200')});
 if(x.action==='changeSupervisor'){
 const a=x.operation;
 if(!['remove','reassign','revoke'].includes(a)||!uuid(x.supervisor_id)||x.confirm!==a.toUpperCase()||(a!=='revoke'&&!uuid(x.student_id))||(a==='reassign'&&(!uuid(x.replacement_id)||x.replacement_id===x.student_id||x.replacement_id===x.supervisor_id)))return json(400,{error:'Invalid permission change'});
 return json(200,{ok:await rpc('academy_change_supervisor',{p_actor:u.id,p_supervisor:x.supervisor_id,p_student:a==='revoke'?null:x.student_id,p_replacement:a==='reassign'?x.replacement_id:null,p_action:a})});
 }
 if(x.action==='allocate'){
 if(!uuid(x.supervisor_id)||!uuid(x.student_id)||x.supervisor_id===x.student_id||x.confirm!=='ALLOCATE')return json(400,{error:'Invalid allocation'});
 return json(200,{ok:await rpc('academy_allocate_supervisor',{p_actor:u.id,p_supervisor:x.supervisor_id,p_student:x.student_id})});
 }
 if(x.action==='preview'||x.action==='import'){
 if(x.action==='import'&&x.confirm!=='IMPORT DRAFT CURRICULUM')return json(400,{error:'Confirmation required'});
 const args={p_actor:u.id,p_rows:bank};
 const preview=await rpc('academy_import_curriculum',{...args,p_preview:true});
 if(!Array.isArray(preview)||preview.length!==bank.length||preview.some(row=>!draftActions.includes(row?.draft_action)))
  return json(409,{error:'Curriculum import requires the approval-preserving database migration'});
 const rows=x.action==='preview'?preview:await rpc('academy_import_curriculum',{...args,p_preview:false});
 return json(200,{rows});
 }
 if(x.action==='drafts')return json(200,{rows:await db('academy_curriculum_drafts?select=lesson_id,content,approved&limit=100')});
 if(x.action==='approve'&&uuid(x.lesson_id)&&x.confirm==='REVIEWED')return json(200,{ok:await rpc('academy_approve_curriculum',{p_actor:u.id,p_lesson:x.lesson_id})});
 if(x.action==='review')return json(403,{error:'Use assigned supervisor rubric'});
 if(x.action==='queue')return json(200,{rows:await db('academy_practical_submissions?select=*&status=eq.pending&order=created_at.asc&limit=100')});
 return json(400,{error:'Invalid administrator operation'});
 }
 if(x.action==='formativeDashboard'){
 if(process.env.ACADEMY_ENABLE_LEVEL1_FORMATIVE!=='true')return json(200,{enabled:false});
 const paid=await db('subscriptions?select=user_id&user_id=eq.'+u.id+'&status=in.(active,trialing)&current_period_end=gt.'+encodeURIComponent(new Date().toISOString())+'&limit=1');
 if(!paid.length)return json(403,{error:'Membership required'});
 const visible=await db('lessons?select=id,title,academy_catalogue!inner(lesson_id)&status=eq.published&limit=1000');
 const approved=await db('academy_curriculum_drafts?select=lesson_id,content&approved=eq.true&limit=1000');
 const saved=await db('academy_formative_progress?select=lesson_id,bank_version,answers,score,updated_at&user_id=eq.'+u.id+'&limit=1000');
 const formative=require('../../curriculum/level-1-formative-bank.json');
 const lessons=require('../../curriculum/level-1.json');
 const progress=lessons.map(l=>{
 const matches=approved.filter(a=>a.content?.level===1&&a.content.title===l.title&&visible.some(v=>v.id===a.lesson_id));
 const id=matches.length===1?matches[0].lesson_id:null;
 const practice=formative.filter(q=>q.lesson_title===l.title).map(({prompt,options,correct_index,feedback})=>({prompt,options,correct_index,feedback}));
 const version=require('node:crypto').createHash('sha256').update(JSON.stringify(practice)).digest('hex');
 const row=id&&saved.find(r=>r.lesson_id===id&&r.bank_version===version);
 const score=row?practice.filter((q,i)=>q.correct_index===row.answers[i]).length:0;
 return {id,title:l.title,module:l.module,available:!!id,score,mastered:score===5,revision:row?practice.filter((q,i)=>row.answers[i]!=null&&row.answers[i]!==q.correct_index).map(q=>q.prompt):[]};
 });
 const mastered=progress.filter(p=>p.mastered).length;
 return json(200,{enabled:true,mastered,total:progress.length,xp:mastered*50,badges:[...(mastered>=1?['First lesson']:[]),...(mastered>=5?['Five lessons']:[]),...(mastered>=9?['Halfway']:[]),...(mastered===17?['Foundation practice mastery']:[])],lessons:progress,next:progress.find(p=>p.available&&!p.mastered)?.id||null});
 }
 if(['content','saveFormative'].includes(x.action)&&uuid(x.lesson_id)){
 const paid=await db('subscriptions?select=user_id&user_id=eq.'+u.id+'&status=in.(active,trialing)&current_period_end=gt.'+encodeURIComponent(new Date().toISOString())+'&limit=1');
 if(!paid.length)return json(403,{error:'Membership required'});
 const visible=await db('lessons?select=id,academy_catalogue!inner(lesson_id)&id=eq.'+x.lesson_id+'&status=eq.published');
 if(!visible.length)return json(404,{error:'Lesson unavailable'});
 const rows=await db('academy_curriculum_drafts?select=content&approved=eq.true&lesson_id=eq.'+x.lesson_id);
 const content=rows[0]?.content||null;
 // Formative resources remain disabled until separate content review and approval.
 let practice=[];
 if(process.env.ACADEMY_ENABLE_LEVEL1_FORMATIVE==='true'&&content?.level===1&&typeof content.title==='string'){
 const formative=require('../../curriculum/level-1-formative-bank.json');
 practice=formative.filter(q=>q.lesson_title===content.title).map(({prompt,options,correct_index,feedback})=>({prompt,options,correct_index,feedback}));
 }
 let guidedPractice=null;
 if(x.action==='content'&&process.env.ACADEMY_ENABLE_ADVANCED_PRACTICE==='true'&&[2,3].includes(content?.level)&&
   bank.some(lesson=>lesson.level===content.level&&lesson.module===content.module&&lesson.title===content.title)){
  const cases=content.level===2?require('../../curriculum/level-2-practice-bank.json'):require('../../curriculum/level-3-practice-bank.json');
  const exercise=cases.find(item=>item.lesson_title===content.title);
  if(exercise)guidedPractice={
   scenario:exercise.scenario,
   feedback:exercise.feedback,
   evidence:exercise.assessment_evidence,
   safety:exercise.practical_rubric.safety,
   criteria:exercise.practical_rubric.criteria,
  };
 }
 if(x.action==='saveFormative'&&practice.length!==5)return json(403,{error:'Formative practice unavailable'});
 let saved=null;
 if(practice.length===5){
 const bankVersion=require('node:crypto').createHash('sha256').update(JSON.stringify(practice)).digest('hex');
 const filter='academy_formative_progress?user_id=eq.'+u.id+'&lesson_id=eq.'+x.lesson_id+'&bank_version=eq.'+bankVersion+'&select=answers,score,updated_at';
 if(x.action==='saveFormative'){
 if(!Array.isArray(x.answers)||x.answers.length!==5||!x.answers.every((v,i)=>v===null||Number.isInteger(v)&&v>=0&&v<practice[i].options.length))return json(400,{error:'Invalid answers'});
 const score=practice.filter((q,i)=>q.correct_index===x.answers[i]).length;
 await db('academy_formative_progress?on_conflict=user_id,lesson_id,bank_version',{method:'POST',headers:{Prefer:'resolution=merge-duplicates'},body:JSON.stringify({user_id:u.id,lesson_id:x.lesson_id,bank_version:bankVersion,answers:x.answers,score,updated_at:new Date().toISOString()})});
 return json(200,{score,answers:x.answers});
 }
 saved=(await db(filter))[0]||null;
 }
 return json(200,{content,practice,saved,guidedPractice});
 }
 if(x.action==='competency'){
 const levels=await Promise.all([1,2,3].map(async level=>({level,practicalEligible:await rpc('academy_practical_eligible',{p_user:u.id,p_level:level})===true})));
 const rows=await db('academy_practical_submissions?select=id,lesson_id,status,feedback,rubric,reviewed_at&user_id=eq.'+u.id+'&order=created_at.desc&limit=100');
 return json(200,{levels,rows});
 }
 if(x.action==='mine')return json(200,{rows:await db('academy_practical_submissions?select=*&user_id=eq.'+u.id+'&order=created_at.desc&limit=100')});
 if(x.action==='submit'&&uuid(x.lesson_id)&&typeof x.evidence==='string'&&x.evidence.trim().length>=20&&x.evidence.length<=4000)return json(200,{id:await rpc('academy_submit_practical',{p_user:u.id,p_lesson:x.lesson_id,p_evidence:x.evidence.trim()})});
 return json(400,{error:'Invalid request'});
 }catch{return json(409,{error:'Learning operation unavailable or rejected'})}
};
