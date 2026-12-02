alter table public.academy_lesson_videos
  add column captions_vtt text,
  add column captioned_object_path text,
  add constraint academy_video_captions_pair check (
    (captions_vtt is null and captioned_object_path is null)
    or (captions_vtt is not null and captioned_object_path is not null
        and octet_length(captions_vtt) between 1 and 65536)
  );

create function public.academy_attach_video_captions(
  p_actor uuid, p_lesson uuid, p_object_path text, p_captions text
) returns boolean language plpgsql security invoker set search_path = '' as $captions$
begin
  if not exists (select 1 from public.academy_admins where user_id = p_actor) then
    raise exception 'admin required';
  end if;
  if p_captions is null then
    raise exception 'captions required';
  end if;

  update public.academy_lesson_videos
  set captions_vtt = p_captions, captioned_object_path = object_path
  where lesson_id = p_lesson and object_path = p_object_path;
  if not found then
    return false;
  end if;

  insert into public.academy_admin_audit(actor, action, target, request_id, outcome)
  values (p_actor, 'attachVideoCaptions', p_lesson::text, gen_random_uuid(), 'succeeded');
  return true;
end $captions$;

revoke all on function public.academy_attach_video_captions(uuid, uuid, text, text) from public, anon, authenticated;
grant execute on function public.academy_attach_video_captions(uuid, uuid, text, text) to service_role;
