-- Assign each selected column to the typed PL/pgSQL row variable.
begin;

CREATE OR REPLACE FUNCTION public.get_published_quiz(p_lesson uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_quiz public.lesson_quizzes%rowtype; v_status text; v_questions jsonb;
begin
 select q.* into v_quiz
 from public.lesson_quizzes q join public.lessons l on l.id=q.lesson_id
 where q.lesson_id=p_lesson;
 select l.status into v_status from public.lessons l where l.id=v_quiz.lesson_id;
 if not found or v_status<>'published' or not public.is_org_member(v_quiz.organisation_id) then
   raise exception 'Quiz not available';
 end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',x.id,'prompt',x.prompt,'options',x.options) order by x.position),'[]'::jsonb)
 into v_questions from public.quiz_questions x where x.quiz_id=v_quiz.id;
 return jsonb_build_object('quiz_id',v_quiz.id,'pass_percent',v_quiz.pass_percent,'questions',v_questions);
end $function$;

CREATE OR REPLACE FUNCTION public.submit_quiz(p_quiz uuid, p_answers jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_quiz public.lesson_quizzes%rowtype; v_status text; v_total int; v_correct int; v_score int; v_pass boolean;
begin
 if (select auth.uid()) is null then raise exception 'Not signed in'; end if;
 select q.* into v_quiz from public.lesson_quizzes q
 join public.lessons l on l.id=q.lesson_id where q.id=p_quiz;
 select l.status into v_status from public.lessons l where l.id=v_quiz.lesson_id;
 if not found or v_status<>'published' or not public.is_org_member(v_quiz.organisation_id) then
  raise exception 'Quiz not available';
 end if;
 if jsonb_typeof(p_answers) <> 'object' then raise exception 'Invalid answer format'; end if;
 select count(*) into v_total from public.quiz_questions where quiz_id=p_quiz;
 if v_total=0 or v_total>100 or (select count(*) from jsonb_object_keys(p_answers))<>v_total then
  raise exception 'Answer every question once';
 end if;
 if exists(select 1 from jsonb_object_keys(p_answers) k
  where not exists(select 1 from public.quiz_questions x where x.quiz_id=p_quiz and x.id::text=k)) then
  raise exception 'Unknown question';
 end if;
 if exists(select 1 from public.quiz_questions x where x.quiz_id=p_quiz
  and (jsonb_typeof(p_answers->(x.id::text))<>'number'
   or (p_answers->>(x.id::text)) not in ('0','1','2','3'))) then
  raise exception 'Invalid answer choice';
 end if;
 select count(*) into v_correct from public.quiz_questions x
 where x.quiz_id=p_quiz and (p_answers->>(x.id::text))::int=x.correct_index;
 v_score:=round(100.0*v_correct/v_total);v_pass:=v_score>=v_quiz.pass_percent;
 insert into public.quiz_attempts(organisation_id,quiz_id,learner_id,correct_count,total_count,score_percent,passed)
 values(v_quiz.organisation_id,p_quiz,(select auth.uid()),v_correct,v_total,v_score,v_pass);
 return jsonb_build_object('correct',v_correct,'total',v_total,'score_percent',v_score,'passed',v_pass,'pass_percent',v_quiz.pass_percent);
end $function$;

commit;
