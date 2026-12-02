const {db,json,currentUser}=require('./_shared');
const {hasActiveMembership,certificateEligibility}=require('./_certificate-eligibility');
exports.handler=async event=>{
 if(event.httpMethod!=='POST')return json(405,{error:'POST required'});
 let user;try{user=await currentUser(event)}catch{return json(401,{error:'Sign in required'})}
 try{
 const input=JSON.parse(event.body||'{}');const level=input.level;
 if(![1,2,3].includes(level))return json(400,{error:'Invalid level'});
 const uid=encodeURIComponent(user.id);
 if(!await hasActiveMembership(db,user.id))return json(403,{error:'Active membership required'});
 let questions,runId;
 if(input.action==='submit'){
 if(typeof input.runId!=='string'||! /^[0-9a-f-]{36}$/i.test(input.runId))return json(400,{error:'Invalid assessment session'});
 const runs=await db('academy_assessment_runs?select=id,level&id=eq.'+input.runId+'&user_id=eq.'+uid);
 if(!runs.length||runs[0].level!==level)return json(400,{error:'Invalid assessment session'});
 try{await db('rpc/academy_grade_run',{method:'POST',body:JSON.stringify({p_user:user.id,p_run:input.runId,p_answers:input.answers})});}catch{return json(409,{error:'Assessment expired, already submitted or invalid; reload to retry'})}
 }else if(input.action!=='load')return json(400,{error:'Invalid action'});
 if(input.action==='load'){
 questions=await db('academy_questions?select=id,prompt,options,correct_index&level=eq.'+level+'&order=position');
 if(!questions.length)return json(409,{error:'Assessment unavailable'});
 const result=await db('rpc/academy_start_run',{method:'POST',body:JSON.stringify({p_user:user.id,p_level:level})});if(!result)return json(429,{error:'Assessment limit reached or unavailable; try again later'});runId=result.id;questions=result.questions;}else{questions=[];runId=null;}
 const [attempts,eligibility]=await Promise.all([
  db('academy_attempts?select=id,score,passed,submitted_at&user_id=eq.'+uid+'&level=eq.'+level+'&order=submitted_at.desc&limit=100'),
  certificateEligibility(db,user.id,level),
 ]);
 return json(200,{runId,questions:questions.map(({id,prompt,options})=>({id,prompt,options})),attempts,...eligibility});
 }catch(e){return json(500,{error:'Assessment service unavailable'})}
};