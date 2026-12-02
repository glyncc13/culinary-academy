create or replace function public.academy_import_curriculum(p_actor uuid, p_rows jsonb, p_preview boolean)
returns jsonb language plpgsql security invoker set search_path = '' as $import$
declare
  row_content jsonb;
  matching_ids uuid[];
  resolved_lesson_id uuid;
  existing_draft public.academy_curriculum_drafts%rowtype;
  lesson_action text;
  draft_action text;
  result jsonb := '[]';
begin
  if not exists (select 1 from public.academy_admins where user_id = p_actor) then
    raise exception 'admin required';
  end if;
  if p_preview is null or jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) <> 50 then
    raise exception 'invalid curriculum';
  end if;

  if not p_preview then
    lock table public.lessons, public.academy_module_lessons in share row exclusive mode;
  end if;

  for row_content in select value from jsonb_array_elements(p_rows) loop
    if not exists (select 1 from public.academy_modules where slug = row_content->>'module' and level = (row_content->>'level')::integer) then
      raise exception 'invalid module';
    end if;
    select array_agg(l.id) into matching_ids from public.lessons l where l.title = row_content->>'title';
    if cardinality(matching_ids) > 1 then
      raise exception 'ambiguous title';
    end if;
    resolved_lesson_id := matching_ids[1];
    if exists (select 1 from public.academy_module_lessons ml where ml.lesson_id = resolved_lesson_id and ml.module_slug <> row_content->>'module') then
      raise exception 'module conflict';
    end if;

    lesson_action := case when resolved_lesson_id is null then 'create draft' else 'preserve existing ID' end;
    if p_preview then
      select d.* into existing_draft from public.academy_curriculum_drafts d where d.lesson_id = resolved_lesson_id;
    else
      -- Keep the classification and update consistent with concurrent approvals.
      select d.* into existing_draft from public.academy_curriculum_drafts d where d.lesson_id = resolved_lesson_id for update;
    end if;
    draft_action := case
      when existing_draft.lesson_id is null then 'create'
      when existing_draft.content = row_content then 'unchanged'
      when existing_draft.approved then 'retain_approved'
      else 'update_unapproved'
    end;

    if not p_preview then
      if resolved_lesson_id is null then
        insert into public.lessons(title, category, description, steps, status)
        values (row_content->>'title', 'Level ' || (row_content->>'level'), row_content->'objectives'->>0, '[]', 'draft')
        returning id into resolved_lesson_id;
      end if;
      insert into public.academy_catalogue(lesson_id) values (resolved_lesson_id) on conflict do nothing;
      if not exists (select 1 from public.academy_module_lessons ml where ml.lesson_id = resolved_lesson_id and ml.module_slug = row_content->>'module') then
        insert into public.academy_module_lessons(module_slug, lesson_id, position)
        values (row_content->>'module', resolved_lesson_id, coalesce((select max(position) from public.academy_module_lessons where module_slug = row_content->>'module'), 0) + 1);
      end if;
      if draft_action in ('create', 'update_unapproved') then
        insert into public.academy_curriculum_drafts as d (lesson_id, content) values (resolved_lesson_id, row_content)
        on conflict on constraint academy_curriculum_drafts_pkey do update
        set content = excluded.content, imported_at = now()
        where not d.approved and d.content is distinct from excluded.content;
      end if;
    end if;

    result := result || jsonb_build_array(jsonb_build_object(
      'title', row_content->>'title', 'lesson_id', resolved_lesson_id, 'action', lesson_action, 'draft_action', draft_action
    ));
  end loop;

  if not p_preview then
    insert into public.academy_admin_audit(actor, action, target, request_id, outcome)
    values (p_actor, 'importCurriculum', '50 drafts', gen_random_uuid(), 'succeeded');
  end if;
  return result;
end $import$;
