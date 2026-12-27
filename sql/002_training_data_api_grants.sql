-- Apply to the invitation-only Culinary Academy schema. Supabase requires
-- table privileges as well as row-level security policies for Data API access.
begin;

-- Refuse to grant access if any of these tables is missing or lacks RLS.
do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'memberships', 'organisations', 'lessons', 'lesson_completions',
    'quiz_attempts', 'training_records', 'training_assignments',
    'training_events', 'training_attendance', 'training_certificates',
    'chef_development_reviews', 'chef_development_actions',
    'chef_promotion_reviews', 'training_issue_resolutions',
    'training_quality_tasks', 'training_compliance_reviews',
    'training_compliance_actions', 'training_management_meetings',
    'training_meeting_actions'
  ] loop
    if not exists (
      select 1 from pg_catalog.pg_class c
      join pg_catalog.pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relname = table_name
        and c.relkind in ('r', 'p') and c.relrowsecurity
    ) then
      raise exception 'Required table public.% is missing or lacks RLS', table_name;
    end if;
  end loop;
end;
$$;

grant select on
  public.memberships,
  public.organisations,
  public.lessons,
  public.lesson_completions,
  public.quiz_attempts,
  public.training_records,
  public.training_assignments,
  public.training_events,
  public.training_attendance,
  public.training_certificates,
  public.chef_development_reviews,
  public.chef_development_actions,
  public.chef_promotion_reviews,
  public.training_issue_resolutions,
  public.training_quality_tasks,
  public.training_compliance_reviews,
  public.training_compliance_actions,
  public.training_management_meetings,
  public.training_meeting_actions
to authenticated;

grant insert on
  public.lessons,
  public.lesson_completions,
  public.training_records,
  public.training_assignments,
  public.training_events,
  public.training_attendance,
  public.chef_development_reviews,
  public.chef_development_actions,
  public.chef_promotion_reviews,
  public.training_issue_resolutions,
  public.training_quality_tasks,
  public.training_compliance_reviews,
  public.training_compliance_actions,
  public.training_management_meetings,
  public.training_meeting_actions
to authenticated;

grant update on
  public.lessons,
  public.training_assignments,
  public.training_events,
  public.training_attendance,
  public.chef_development_reviews,
  public.chef_development_actions,
  public.training_quality_tasks,
  public.training_compliance_actions,
  public.training_meeting_actions
to authenticated;

commit;
