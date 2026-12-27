-- Run in the target Supabase SQL Editor before and after the release migrations.
-- No returned rows means the listed database checks passed.
with required_grants(table_name, privilege) as (
  values
    ('memberships', 'SELECT'),
    ('organisations', 'SELECT'),
    ('lessons', 'SELECT'),
    ('lesson_completions', 'SELECT'),
    ('quiz_attempts', 'SELECT'),
    ('training_records', 'SELECT'),
    ('training_assignments', 'SELECT'),
    ('training_events', 'SELECT'),
    ('training_attendance', 'SELECT'),
    ('training_certificates', 'SELECT'),
    ('chef_development_reviews', 'SELECT'),
    ('chef_development_actions', 'SELECT'),
    ('chef_promotion_reviews', 'SELECT'),
    ('training_issue_resolutions', 'SELECT'),
    ('training_quality_tasks', 'SELECT'),
    ('training_compliance_reviews', 'SELECT'),
    ('training_compliance_actions', 'SELECT'),
    ('training_management_meetings', 'SELECT'),
    ('training_meeting_actions', 'SELECT'),
    ('lessons', 'INSERT'),
    ('lesson_completions', 'INSERT'),
    ('training_records', 'INSERT'),
    ('training_assignments', 'INSERT'),
    ('training_events', 'INSERT'),
    ('training_attendance', 'INSERT'),
    ('chef_development_reviews', 'INSERT'),
    ('chef_development_actions', 'INSERT'),
    ('chef_promotion_reviews', 'INSERT'),
    ('training_issue_resolutions', 'INSERT'),
    ('training_quality_tasks', 'INSERT'),
    ('training_compliance_reviews', 'INSERT'),
    ('training_compliance_actions', 'INSERT'),
    ('training_management_meetings', 'INSERT'),
    ('training_meeting_actions', 'INSERT'),
    ('lessons', 'UPDATE'),
    ('training_assignments', 'UPDATE'),
    ('training_events', 'UPDATE'),
    ('training_attendance', 'UPDATE'),
    ('chef_development_reviews', 'UPDATE'),
    ('chef_development_actions', 'UPDATE'),
    ('training_quality_tasks', 'UPDATE'),
    ('training_compliance_actions', 'UPDATE'),
    ('training_meeting_actions', 'UPDATE')
), tables as (
  select distinct table_name, to_regclass(format('public.%I', table_name)) as oid
  from required_grants
), quiz_functions(signature) as (
  values ('public.get_published_quiz(uuid)'), ('public.submit_quiz(uuid,jsonb)')
), quiz_status as (
  select signature, to_regprocedure(signature) as oid from quiz_functions
)
select table_name as object, 'Missing training table' as finding
from tables where oid is null
union all
select t.table_name, 'Row-level security is disabled'
from tables t join pg_class c on c.oid = t.oid
where not c.relrowsecurity
union all
select g.table_name, 'Authenticated role needs ' || g.privilege
from required_grants g join tables t using (table_name)
where t.oid is not null and not has_table_privilege('authenticated', t.oid, g.privilege)
union all
select signature, 'Missing quiz function'
from quiz_status where oid is null
union all
select s.signature, 'Quiz row-assignment fix required'
from quiz_status s join pg_proc p on p.oid = s.oid
where p.prosrc !~* 'select[[:space:]]+q[.][*][[:space:]]+into[[:space:]]+v_quiz'
order by object, finding;
