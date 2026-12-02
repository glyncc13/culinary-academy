\set ON_ERROR_STOP on
begin;
insert into auth.users values ('11111111-1111-4111-8111-111111111111'),('22222222-2222-4222-8222-222222222222');
insert into public.subscriptions(stripe_subscription_id,user_id,stripe_customer_id,status,current_period_end) values ('ci-sub','11111111-1111-4111-8111-111111111111','ci-customer','active',now()+interval '1 day');
do $$ begin
if has_table_privilege('authenticated','public.academy_assessment_runs','select') or has_table_privilege('anon','public.academy_privacy_requests','select') or has_function_privilege('authenticated','public.academy_grade_run(uuid,uuid,jsonb)','execute') then raise exception 'privilege leak'; end if;
end $$;
set local role service_role;
insert into public.academy_assessment_runs(id,user_id,level,snapshot) values ('33333333-3333-4333-8333-333333333333','11111111-1111-4111-8111-111111111111',1,'[{"id":"q1","correct_index":1},{"id":"q2","correct_index":0},{"id":"q3","correct_index":2},{"id":"q4","correct_index":1},{"id":"q5","correct_index":0}]');
do $$ declare s integer; begin
begin perform public.academy_grade_run('22222222-2222-4222-8222-222222222222','33333333-3333-4333-8333-333333333333','{}'); raise exception 'cross-user grading succeeded'; exception when no_data_found then null; end;
s:=public.academy_grade_run('11111111-1111-4111-8111-111111111111','33333333-3333-4333-8333-333333333333','{"q1":1,"q2":0,"q3":2,"q4":1,"q5":1}');
if s<>80 then raise exception 'expected 80, got %',s; end if;
if not exists(select 1 from public.academy_attempts where run_id='33333333-3333-4333-8333-333333333333' and passed) then raise exception 'missing passed attempt'; end if;
begin perform public.academy_grade_run('11111111-1111-4111-8111-111111111111','33333333-3333-4333-8333-333333333333','{}'); raise exception 'replay succeeded'; exception when no_data_found then null; end;
end $$;
insert into public.academy_privacy_requests(user_id,kind) values ('11111111-1111-4111-8111-111111111111','access');
reset role;

-- Additional isolated fixtures and assertions.
insert into public.lessons(id,title,category,status) values
('44444444-4444-4444-8444-444444444444','CI published','Level 1','published'),
('55555555-5555-4555-8555-555555555555','CI draft','Level 1','draft'),
('66666666-6666-4666-8666-666666666666','CI unlisted','Level 1','published');
insert into public.academy_catalogue values ('44444444-4444-4444-8444-444444444444'),('55555555-5555-4555-8555-555555555555');
insert into public.academy_certificates(user_id,level,recipient_name) values ('11111111-1111-4111-8111-111111111111',1,'CI Student');
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $ci$ begin
if not public.has_paid_access(auth.uid()) then raise exception 'paid entitlement missing'; end if;
if (select count(*) from public.lessons where title like 'CI %')<>1 then raise exception 'draft or unlisted lesson exposure'; end if;
perform public.academy_complete('44444444-4444-4444-8444-444444444444');
if not exists(select 1 from public.academy_progress where lesson_id='44444444-4444-4444-8444-444444444444') then raise exception 'progress not stored'; end if;
if (select count(*) from public.academy_certificates)<>1 then raise exception 'own certificate missing'; end if;
end $ci$;
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
do $ci$ begin
if public.has_paid_access(auth.uid()) or exists(select 1 from public.lessons) or exists(select 1 from public.academy_progress) or exists(select 1 from public.academy_certificates) then raise exception 'unpaid or cross-account data exposure'; end if;
end $ci$;
reset role;
update public.subscriptions set current_period_end=now()-interval '1 second' where stripe_subscription_id='ci-sub';
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $ci$ begin
if public.has_paid_access(auth.uid()) or exists(select 1 from public.lessons) then raise exception 'expired membership retains lesson access'; end if;
if (select count(*) from public.academy_certificates)<>1 then raise exception 'expired member lost existing certificate'; end if;
end $ci$;
reset role;
do $ci$ begin
if has_table_privilege('authenticated','public.academy_admins','insert') or has_table_privilege('authenticated','public.academy_questions','select') or has_table_privilege('authenticated','public.academy_attempts','insert') or has_table_privilege('authenticated','public.academy_privacy_requests','select') then raise exception 'privileged table grant exposed'; end if;
if not exists(select 1 from storage.buckets where id='academy-videos' and not public) then raise exception 'video bucket not private'; end if;
end $ci$;

insert into public.academy_admins(user_id) values ('11111111-1111-4111-8111-111111111111');
insert into public.academy_assessment_runs(user_id,level,snapshot) values ('11111111-1111-4111-8111-111111111111',1,'[]');
do $rotation$
declare bank jsonb; original jsonb; attempts_before bigint; certs_before bigint; unused_before bigint; n integer;
begin
select jsonb_agg(to_jsonb(q) order by id) into original from public.academy_questions q;
select count(*) into attempts_before from public.academy_attempts;
select count(*) into certs_before from public.academy_certificates;
select count(*) into unused_before from public.academy_assessment_runs where used_at is null;
select jsonb_agg(jsonb_build_object('level',l,'prompt','Synthetic fixture '||l||'-'||i,'options',jsonb_build_array('A','B','C'),'correct_index',0)) into bank from generate_series(1,3) l cross join generate_series(1,5) i;
begin
perform public.academy_rotate_questions('11111111-1111-4111-8111-111111111111',jsonb_set(bank,'{0,correct_index}','9'));
raise exception 'invalid rotation accepted';
exception when check_violation then null;
end;
if original is distinct from (select jsonb_agg(to_jsonb(q) order by id) from public.academy_questions q) or unused_before<>(select count(*) from public.academy_assessment_runs where used_at is null) then raise exception 'failed rotation altered data'; end if;
n:=public.academy_rotate_questions('11111111-1111-4111-8111-111111111111',bank);
if n<>15 or (select count(*) from public.academy_questions)<>15 or exists(select 1 from public.academy_questions where prompt not like 'Synthetic fixture %') then raise exception 'replacement incomplete'; end if;
if exists(select 1 from public.academy_assessment_runs where used_at is null) or attempts_before<>(select count(*) from public.academy_attempts) or certs_before<>(select count(*) from public.academy_certificates) then raise exception 'history preservation failed'; end if;
if not exists(select 1 from public.academy_admin_audit a join public.academy_admin_audit b using(request_id) where a.action='rotateQuestions' and a.outcome='attempted' and b.outcome='succeeded') then raise exception 'rotation audit missing'; end if;
if has_function_privilege('authenticated','public.academy_rotate_questions(uuid,jsonb)','execute') or has_function_privilege('anon','public.academy_acquire_lease(text,uuid)','execute') then raise exception 'privileged RPC exposed'; end if;
end $rotation$;

update public.subscriptions set current_period_end=now()+interval '1 day' where stripe_subscription_id='ci-sub';
insert into auth.users values ('77777777-7777-4777-8777-777777777777');
do $practical$
declare sid uuid; fid uuid; denied boolean; f jsonb;
begin
if has_table_privilege('authenticated','public.academy_evidence_files','select') or has_function_privilege('authenticated','public.academy_reserve_evidence(uuid,uuid,text)','execute') then raise exception 'evidence privilege leak'; end if;
if not exists(select 1 from storage.buckets where id='academy-evidence' and not public) then raise exception 'evidence bucket public or missing'; end if;
sid:=public.academy_submit_practical('11111111-1111-4111-8111-111111111111','44444444-4444-4444-8444-444444444444','Synthetic practical evidence for CI');
denied:=false;
begin perform public.academy_reserve_evidence('22222222-2222-4222-8222-222222222222',sid,'image/jpeg'); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'cross-user reservation accepted'; end if;
for i in 1..5 loop
f:=public.academy_reserve_evidence('11111111-1111-4111-8111-111111111111',sid,'image/jpeg');
fid:=(f->>'id')::uuid;
end loop;
denied:=false;
begin perform public.academy_reserve_evidence('11111111-1111-4111-8111-111111111111',sid,'image/jpeg'); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'evidence quota bypass'; end if;
denied:=false;
begin perform public.academy_attach_evidence('22222222-2222-4222-8222-222222222222',fid); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'cross-user attachment accepted'; end if;
perform public.academy_attach_evidence('11111111-1111-4111-8111-111111111111',fid);
denied:=false;
begin perform public.academy_cancel_evidence('11111111-1111-4111-8111-111111111111',sid,fid); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'attached evidence cancelled'; end if;
select id into fid from public.academy_evidence_files where submission_id=sid and not attached limit 1;
denied:=false;
begin perform public.academy_cancel_evidence('22222222-2222-4222-8222-222222222222',sid,fid); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'cross-user cancellation accepted'; end if;
perform public.academy_cancel_evidence('11111111-1111-4111-8111-111111111111',sid,fid);
denied:=false;
begin perform public.academy_attach_evidence('11111111-1111-4111-8111-111111111111',fid); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'cancelled evidence attached'; end if;
perform public.academy_reserve_evidence('11111111-1111-4111-8111-111111111111',sid,'image/jpeg');
if has_function_privilege('authenticated','public.academy_cancel_evidence(uuid,uuid,uuid)','execute') then raise exception 'cancellation RPC exposed'; end if;
denied:=false;
begin perform public.academy_mark_practical('77777777-7777-4777-8777-777777777777',sid,'{"safety":2,"preparation":2,"technique":2,"quality":2,"organisation":2,"reflection":2}','CI feedback'); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'unallocated marking accepted'; end if;
perform public.academy_allocate_supervisor('11111111-1111-4111-8111-111111111111','77777777-7777-4777-8777-777777777777','11111111-1111-4111-8111-111111111111');
denied:=false;
begin perform public.academy_mark_practical('77777777-7777-4777-8777-777777777777',sid,'{"safety":2,"preparation":2,"technique":2,"quality":2,"organisation":2,"reflection":2}','CI feedback'); exception when raise_exception then if sqlerrm='evidence upload incomplete' then denied:=true; else raise; end if; end;
if not denied then raise exception 'incomplete upload marking accepted'; end if;
for fid in select id from public.academy_evidence_files where submission_id=sid and not attached and cancelled_at is null loop
perform public.academy_attach_evidence('11111111-1111-4111-8111-111111111111',fid);
end loop;
if public.academy_mark_practical('77777777-7777-4777-8777-777777777777',sid,'{"safety":1,"preparation":3,"technique":3,"quality":3,"organisation":3,"reflection":3}','Safety revision required') then raise exception 'unsafe practical passed'; end if;
if not exists(select 1 from public.academy_practical_submissions where id=sid and status='revise') then raise exception 'revision missing'; end if;
if public.academy_practical_eligible('11111111-1111-4111-8111-111111111111',1::smallint) then raise exception 'incomplete competency passed'; end if;
sid:=public.academy_submit_practical('11111111-1111-4111-8111-111111111111','44444444-4444-4444-8444-444444444444','Second synthetic practical evidence for CI');
perform public.academy_change_supervisor('11111111-1111-4111-8111-111111111111','77777777-7777-4777-8777-777777777777','11111111-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222','reassign');
denied:=false;
begin perform public.academy_mark_practical('77777777-7777-4777-8777-777777777777',sid,'{"safety":2,"preparation":2,"technique":2,"quality":2,"organisation":2,"reflection":2}','CI feedback'); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'former supervisor can mark'; end if;
if not exists(select 1 from public.academy_supervisor_students where supervisor_id='22222222-2222-4222-8222-222222222222' and student_id='11111111-1111-4111-8111-111111111111') then raise exception 'replacement allocation missing'; end if;
perform public.academy_change_supervisor('11111111-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222',null,null,'revoke');
if exists(select 1 from public.academy_supervisors where user_id='22222222-2222-4222-8222-222222222222') or exists(select 1 from public.academy_supervisor_students where supervisor_id='22222222-2222-4222-8222-222222222222') then raise exception 'revocation incomplete'; end if;
denied:=false;
begin perform public.academy_mark_practical('22222222-2222-4222-8222-222222222222',sid,'{"safety":2,"preparation":2,"technique":2,"quality":2,"organisation":2,"reflection":2}','CI feedback'); exception when raise_exception then denied:=true; end;
if not denied then raise exception 'revoked supervisor can mark'; end if;
if not exists(select 1 from public.academy_practical_submissions where reviewer='77777777-7777-4777-8777-777777777777' and status='revise') then raise exception 'historical assessment lost'; end if;
end $practical$;

insert into public.academy_lesson_videos(lesson_id,object_path) values ('44444444-4444-4444-8444-444444444444','synthetic/fixture.mp4');
set local role service_role;
do $import$
declare
  actor constant uuid := '11111111-1111-4111-8111-111111111111';
  published_id constant uuid := '44444444-4444-4444-8444-444444444444';
  original_date constant timestamptz := '2026-01-01T00:00:00Z';
  pack jsonb;
  revised_pack jsonb;
  preview jsonb;
  applied jsonb;
  unapproved_id uuid;
  identical_id uuid;
begin
  if has_function_privilege('anon','public.academy_import_curriculum(uuid,jsonb,boolean)','execute')
    or has_function_privilege('authenticated','public.academy_import_curriculum(uuid,jsonb,boolean)','execute') then
    raise exception 'curriculum import RPC exposed';
  end if;
  select jsonb_agg(jsonb_build_object('title',case when i=1 then 'CI published' else 'CI curriculum '||i end,
    'module','hygiene','level',1,'objectives',jsonb_build_array('Synthetic objective '||i)) order by i)
  into pack from generate_series(1,50) as fixture(i);

  preview := public.academy_import_curriculum(actor,pack,true);
  if jsonb_array_length(preview) <> 50 or preview->0->>'lesson_id' is distinct from published_id::text
    or exists(select 1 from jsonb_array_elements(preview) row where row->>'draft_action' is distinct from 'create')
    or exists(select 1 from public.academy_curriculum_drafts) then
    raise exception 'first curriculum preview did not classify new drafts without writes';
  end if;
  applied := public.academy_import_curriculum(actor,pack,false);
  unapproved_id := (applied->1->>'lesson_id')::uuid;
  identical_id := (applied->2->>'lesson_id')::uuid;
  if applied->0->>'lesson_id' is distinct from published_id::text or unapproved_id is null or identical_id is null then
    raise exception 'first curriculum import failed to resolve stable lesson IDs';
  end if;
  perform public.academy_approve_curriculum(actor,published_id);
  update public.academy_curriculum_drafts set imported_at=original_date where lesson_id in (published_id,unapproved_id,identical_id);
  revised_pack := jsonb_set(jsonb_set(pack,'{0,objectives,0}','"New approved lesson objective"'),
    '{1,objectives,0}','"New unapproved lesson objective"');

  preview := public.academy_import_curriculum(actor,revised_pack,true);
  if preview->0->>'draft_action' is distinct from 'retain_approved'
    or preview->1->>'draft_action' is distinct from 'update_unapproved'
    or preview->2->>'draft_action' is distinct from 'unchanged'
    or not exists(select 1 from public.academy_curriculum_drafts where lesson_id=unapproved_id and content=pack->1 and imported_at=original_date) then
    raise exception 'repeat curriculum preview misclassified drafts or changed persisted content';
  end if;
  applied := public.academy_import_curriculum(actor,revised_pack,false);
  if applied is distinct from preview or (select count(*) from public.academy_curriculum_drafts) <> 50 then
    raise exception 'repeat curriculum import changed lesson IDs or created duplicate drafts';
  end if;
  if not exists(select 1 from public.academy_curriculum_drafts where lesson_id=published_id and approved and content=pack->0 and imported_at=original_date)
    or not exists(select 1 from public.academy_curriculum_drafts where lesson_id=unapproved_id and not approved and content=revised_pack->1 and imported_at>original_date)
    or not exists(select 1 from public.academy_curriculum_drafts where lesson_id=identical_id and content=pack->2 and imported_at=original_date) then
    raise exception 'curriculum re-import lost approval, failed to update a draft or rewrote identical content';
  end if;
  applied := public.academy_import_curriculum(actor,revised_pack,false);
  if applied->1->>'draft_action' is distinct from 'unchanged'
    or (select status from public.lessons where id=published_id) is distinct from 'published'
    or (select object_path from public.academy_lesson_videos where lesson_id=published_id) is distinct from 'synthetic/fixture.mp4' then
    raise exception 'repeat curriculum import rewrote a draft, published status or private video mapping';
  end if;
end $import$;
do $captions$
declare
  actor constant uuid := '11111111-1111-4111-8111-111111111111';
  non_admin constant uuid := '22222222-2222-4222-8222-222222222222';
  fixture constant uuid := '44444444-4444-4444-8444-444444444444';
  original_path constant text := 'synthetic/fixture.mp4';
  vtt constant text := E'WEBVTT\n\n00:00.000 --> 00:01.500\nSynthetic caption.\n';
begin
  if has_table_privilege('anon','public.academy_lesson_videos','select')
    or has_table_privilege('authenticated','public.academy_lesson_videos','select')
    or has_function_privilege('authenticated','public.academy_attach_video_captions(uuid,uuid,text,text)','execute') then
    raise exception 'caption storage or write RPC exposed';
  end if;
  begin
    perform public.academy_attach_video_captions(non_admin,fixture,original_path,vtt);
    raise exception 'non-administrator attached captions';
  exception when raise_exception then
    if sqlerrm <> 'admin required' then raise; end if;
  end;
  if public.academy_attach_video_captions(actor,fixture,original_path,vtt) is distinct from true then
    raise exception 'caption attachment rejected';
  end if;
  if not exists(select 1 from public.academy_lesson_videos where lesson_id=fixture and captioned_object_path=original_path and captions_vtt=vtt)
    or not exists(select 1 from public.academy_admin_audit where action='attachVideoCaptions' and target=fixture::text and outcome='succeeded') then
    raise exception 'caption attachment or its audit record is missing';
  end if;
  update public.academy_lesson_videos set object_path='synthetic/replacement.mp4' where lesson_id=fixture;
  if public.academy_attach_video_captions(actor,fixture,original_path,vtt) is distinct from false
    or exists(select 1 from public.academy_lesson_videos where lesson_id=fixture and captioned_object_path=object_path)
    or (select count(*) from public.academy_admin_audit where action='attachVideoCaptions' and target=fixture::text) <> 1 then
    raise exception 'caption upload succeeded against a replaced video';
  end if;
end $captions$;

-- Complete the positive Level 1 practical journey with the previously unpaid synthetic learner.
do $level_one$
declare
  learner constant uuid := '22222222-2222-4222-8222-222222222222';
  admin constant uuid := '11111111-1111-4111-8111-111111111111';
  supervisor constant uuid := '77777777-7777-4777-8777-777777777777';
  passing_rubric constant jsonb := '{"safety":2,"preparation":2,"technique":2,"quality":2,"organisation":2,"reflection":2}';
  module record;
  lesson uuid;
  submission uuid;
  marked integer := 0;
begin
  insert into public.subscriptions(stripe_subscription_id,user_id,stripe_customer_id,status,current_period_end)
  values ('ci-level-one',learner,'ci-level-one-customer','active',now()+interval '1 day');
  perform public.academy_allocate_supervisor(admin,supervisor,learner);

  for module in select slug from public.academy_modules where level=1 order by position loop
    if public.academy_practical_eligible(learner,1::smallint) then
      raise exception 'practical requirement cleared before every Level 1 module was marked';
    end if;
    lesson := public.academy_admin_create_lesson(module.slug,'CI practical '||module.slug,'Synthetic lesson','[]');
    update public.lessons set status='published' where id=lesson;
    submission := public.academy_submit_practical(learner,lesson,'Synthetic Level 1 observation record');
    if public.academy_mark_practical(supervisor,submission,passing_rubric,'Meets the fixture rubric') is distinct from true then
      raise exception 'allocated supervisor could not pass a competent rubric';
    end if;
    if not exists(select 1 from public.academy_practical_submissions
      where id=submission and user_id=learner and reviewer=supervisor
        and status='competent' and rubric=passing_rubric and reviewed_at is not null) then
      raise exception 'competency result was not recorded';
    end if;
    if (select count(*) from public.academy_notification_outbox where user_id=learner
      and kind='practical_reviewed' and event_key=submission::text) <> 1 then
      raise exception 'expected one notification for the completed practical review';
    end if;
    marked := marked+1;
  end loop;
  if marked<>4 or public.academy_practical_eligible(learner,1::smallint) is distinct from true then
    raise exception 'competent submissions in every Level 1 module did not meet the practical requirement';
  end if;
end $level_one$;

do $notice_retry$
declare
  learner constant uuid := '22222222-2222-4222-8222-222222222222';
  certificate constant uuid := '88888888-8888-4888-8888-888888888888';
  first_lease constant uuid := '99999999-9999-4999-8999-999999999999';
  retry_lease constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  notice_id uuid;
  claimed public.academy_notification_outbox%rowtype;
begin
  -- Exercise certificate persistence and its trigger using the API's conflict policy.
  insert into public.academy_certificates(id,user_id,level,recipient_name)
  values (certificate,learner,1,'Fixture Learner') on conflict (user_id,level) do nothing;
  insert into public.academy_certificates(user_id,level,recipient_name)
  values (learner,1,'Duplicate Fixture') on conflict (user_id,level) do nothing;
  select id into strict notice_id from public.academy_notification_outbox
  where user_id=learner and kind='certificate_issued' and event_key=certificate::text;
  if (select count(*) from public.academy_notification_outbox where user_id=learner and kind='certificate_issued') <> 1 then
    raise exception 'retrying issuance enqueued another certificate notice';
  end if;

  -- Keep other synthetic events out of this worker batch.
  update public.academy_notification_outbox set available_at=now()+interval '1 hour' where id<>notice_id;
  select * into strict claimed from public.academy_claim_notifications(first_lease,1);
  if claimed.id<>notice_id or claimed.attempts<>1 then raise exception 'wrong initial claim'; end if;
  if exists(select 1 from public.academy_claim_notifications(retry_lease,1)) then
    raise exception 'an active notice could be claimed twice';
  end if;
  if public.academy_finish_notification(notice_id,first_lease,'retry') is distinct from true then
    raise exception 'retry was not recorded';
  end if;
  if not exists(select 1 from public.academy_notification_outbox
      where id=notice_id and state='pending' and available_at=now()+interval '5 minutes' and lease_token is null)
    or exists(select 1 from public.academy_claim_notifications(retry_lease,1)) then
    raise exception 'notification became available before retry backoff';
  end if;

  update public.academy_notification_outbox set available_at=now() where id=notice_id;
  select * into strict claimed from public.academy_claim_notifications(retry_lease,1);
  if claimed.id<>notice_id or claimed.attempts<>2 or claimed.event_key<>certificate::text then
    raise exception 'retry did not keep the original outbox identity';
  end if;
  if public.academy_finish_notification(notice_id,first_lease,'sent') is distinct from false then
    raise exception 'a stale lease completed a retry';
  end if;
  if public.academy_finish_notification(notice_id,retry_lease,'sent') is distinct from true then
    raise exception 'successful retry could not be recorded';
  end if;
  update public.academy_notification_outbox set available_at=now() where id=notice_id;
  if not exists(select 1 from public.academy_notification_outbox where id=notice_id and state='sent' and attempts=2)
    or exists(select 1 from public.academy_claim_notifications(first_lease,1)) then
    raise exception 'sent notification was eligible for another delivery';
  end if;

  update public.academy_certificates set revoked_at=now() where id=certificate and revoked_at is null;
  if not exists(select 1 from public.academy_certificates where id=certificate and revoked_at is not null
    and recipient_name='Fixture Learner') then
    raise exception 'certificate record was changed or lost during revocation';
  end if;
end $notice_retry$;
reset role;
do $$ begin
  if not exists(select 1 from public.academy_progress where lesson_id='44444444-4444-4444-8444-444444444444') then
    raise exception 'curriculum import removed learner progress';
  end if;
end $$;
rollback;
