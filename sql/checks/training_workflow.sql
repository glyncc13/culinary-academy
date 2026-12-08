-- Run on staging only. Uses synthetic accounts and rolls back all fixture data.
begin;
insert into auth.users(id,email) values ('10000000-0000-4000-8000-000000000001','culinary-owner@example.invalid'),('10000000-0000-4000-8000-000000000002','culinary-instructor@example.invalid'),('10000000-0000-4000-8000-000000000003','culinary-learner@example.invalid');
insert into public.organisations(id,name) values ('20000000-0000-4000-8000-000000000001','Culinary staging check'),('20000000-0000-4000-8000-000000000002','Separate staging organisation');
insert into public.memberships(organisation_id,user_id,role) values
('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','owner'),
('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','instructor'),
('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000003','learner');
set local role authenticated;
do $check$
declare
 org uuid := '20000000-0000-4000-8000-000000000001';
 lesson uuid := '30000000-0000-4000-8000-000000000001';
 learner uuid := '10000000-0000-4000-8000-000000000003';
 quiz uuid;
 payload jsonb;
begin
 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
 if (select count(*) from public.organisations) <> 1 or not public.is_org_staff(org) then raise exception 'Owner access check failed'; end if;
 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
 insert into public.lessons(id,organisation_id,title,steps,status) values (lesson,org,'Staging lesson','["Check equipment"]','published');
 quiz := public.replace_lesson_quiz(lesson,100,'[{"prompt":"First step?","options":["Check equipment","Skip checks","Start late","Leave"],"correct_index":0}]');
 perform set_config('request.jwt.claim.sub',learner::text,true);
 if public.is_org_staff(org) or (select count(*) from public.organisations) <> 1 then raise exception 'Learner access check failed'; end if;
 insert into public.lesson_completions(organisation_id,lesson_id,learner_id) values(org,lesson,learner);
 payload := public.get_published_quiz(lesson);
 if payload->'questions'->0 ? 'correct_index' then raise exception 'Learner response exposes answer'; end if;
 payload := public.submit_quiz(quiz,jsonb_build_object(payload->'questions'->0->>'id',0));
 if not (payload->>'passed')::boolean then raise exception 'Expected a passing quiz'; end if;
 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
 perform public.issue_training_certificate(org,learner,lesson);
 perform set_config('request.jwt.claim.sub',learner::text,true);
 if not exists(select 1 from public.training_certificates where lesson_id=lesson and learner_id=learner) then raise exception 'Learner cannot read certificate'; end if;
end $check$;
reset role;
select 'Owner, Instructor and Learner database workflow passed' as result;
rollback;
