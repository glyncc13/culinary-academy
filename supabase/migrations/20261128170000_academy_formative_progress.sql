-- Additive, no backfill, no certificate eligibility changes.
create table public.academy_formative_progress(
 user_id uuid not null references auth.users(id) on delete cascade,
 lesson_id uuid not null references public.lessons(id),
 bank_version text not null,
 answers jsonb not null check(jsonb_typeof(answers)='array' and jsonb_array_length(answers)=5),
 score smallint not null check(score between 0 and 5),
 updated_at timestamptz not null default now(),
 primary key(user_id,lesson_id,bank_version)
);
alter table public.academy_formative_progress enable row level security;
revoke all on public.academy_formative_progress from public,anon,authenticated;
grant select,insert,update on public.academy_formative_progress to service_role;
