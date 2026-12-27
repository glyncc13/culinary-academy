-- Install only on a fresh Supabase staging project, then apply 002.
-- This schema includes the quiz fix from 003. No records are copied.
begin;
set local search_path = public, extensions;

create table public.chef_development_actions (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  review_id uuid,
  created_by uuid not null,
  title text not null,
  details text default ''::text not null,
  due_date date,
  status text default 'not_started'::text not null,
  completed_at timestamp with time zone,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
alter table public.chef_development_actions enable row level security;

create table public.chef_development_reviews (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  reviewer_id uuid not null,
  period_type text not null,
  period_start date not null,
  strengths text default ''::text not null,
  development_areas text default ''::text not null,
  objectives text default ''::text not null,
  follow_up_actions text default ''::text not null,
  next_review_date date,
  status text default 'draft'::text not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
alter table public.chef_development_reviews enable row level security;

create table public.chef_promotion_reviews (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  reviewer_id uuid not null,
  target_role text not null,
  assessment text not null,
  strengths text default ''::text not null,
  development_gaps text default ''::text not null,
  next_steps text default ''::text not null,
  follow_up_date date,
  created_at timestamp with time zone default now() not null
);
alter table public.chef_promotion_reviews enable row level security;

create table public.lesson_completions (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  lesson_id uuid not null,
  learner_id uuid not null,
  completed_at timestamp with time zone default now() not null
);
alter table public.lesson_completions enable row level security;

create table public.lesson_quizzes (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  lesson_id uuid not null,
  pass_percent integer default 80 not null,
  created_at timestamp with time zone default now() not null
);
alter table public.lesson_quizzes enable row level security;

create table public.lessons (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  title text not null,
  category text default 'General'::text not null,
  description text default ''::text not null,
  steps jsonb default '[]'::jsonb not null,
  status text default 'draft'::text not null,
  created_by uuid default auth.uid() not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
alter table public.lessons enable row level security;

create table public.memberships (
  organisation_id uuid not null,
  user_id uuid not null,
  role text not null,
  created_at timestamp with time zone default now() not null
);
alter table public.memberships enable row level security;

create table public.organisations (
  id uuid default gen_random_uuid() not null,
  name text not null,
  created_at timestamp with time zone default now() not null
);
alter table public.organisations enable row level security;

create table public.quiz_attempts (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  quiz_id uuid not null,
  learner_id uuid not null,
  correct_count integer not null,
  total_count integer not null,
  score_percent integer not null,
  passed boolean not null,
  submitted_at timestamp with time zone default now() not null
);
alter table public.quiz_attempts enable row level security;

create table public.quiz_questions (
  id uuid default gen_random_uuid() not null,
  quiz_id uuid not null,
  "position" integer not null,
  prompt text not null,
  options jsonb not null,
  correct_index integer not null
);
alter table public.quiz_questions enable row level security;

create table public.training_assignments (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  lesson_id uuid not null,
  assigned_by uuid not null,
  due_date date not null,
  notes text default ''::text not null,
  status text default 'assigned'::text not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
alter table public.training_assignments enable row level security;

create table public.training_attendance (
  event_id uuid not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  recorded_by uuid not null,
  attendance text not null,
  outcome text not null,
  instructor_feedback text default ''::text not null,
  follow_up_date date,
  recorded_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
alter table public.training_attendance enable row level security;

create table public.training_certificates (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  lesson_id uuid not null,
  issued_by uuid not null,
  issued_at timestamp with time zone default now() not null,
  revoked_at timestamp with time zone,
  revoked_by uuid
);
alter table public.training_certificates enable row level security;

create table public.training_compliance_actions (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  review_id uuid not null,
  title text not null,
  assigned_to uuid not null,
  created_by uuid default auth.uid() not null,
  due_date date not null,
  notes text default ''::text not null,
  status text default 'open'::text not null,
  resolution_notes text default ''::text not null,
  resolved_at timestamp with time zone,
  created_at timestamp with time zone default now() not null
);
alter table public.training_compliance_actions enable row level security;

create table public.training_compliance_reviews (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  reviewed_by uuid not null,
  rating text not null,
  period_days integer not null,
  findings text not null,
  actions text not null,
  next_review_date date,
  snapshot jsonb not null,
  created_at timestamp with time zone default now() not null
);
alter table public.training_compliance_reviews enable row level security;

create table public.training_events (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  created_by uuid not null,
  event_type text not null,
  title text not null,
  starts_at timestamp with time zone not null,
  ends_at timestamp with time zone not null,
  location text default ''::text not null,
  notes text default ''::text not null,
  status text default 'scheduled'::text not null,
  created_at timestamp with time zone default now() not null
);
alter table public.training_events enable row level security;

create table public.training_issue_resolutions (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  event_id uuid not null,
  learner_id uuid not null,
  resolved_by uuid not null,
  resolution_note text not null,
  resolved_at timestamp with time zone default now() not null
);
alter table public.training_issue_resolutions enable row level security;

create table public.training_management_meetings (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  meeting_date date not null,
  title text not null,
  attendees text default ''::text not null,
  decisions text not null,
  next_review_date date,
  created_by uuid not null,
  created_at timestamp with time zone default now() not null
);
alter table public.training_management_meetings enable row level security;

create table public.training_meeting_actions (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  meeting_id uuid not null,
  title text not null,
  assigned_to uuid not null,
  due_date date not null,
  status text default 'open'::text not null,
  resolution_notes text default ''::text not null,
  created_by uuid not null,
  created_at timestamp with time zone default now() not null
);
alter table public.training_meeting_actions enable row level security;

create table public.training_quality_tasks (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  issue_type text not null,
  source_id uuid not null,
  title text not null,
  assigned_to uuid not null,
  created_by uuid default auth.uid() not null,
  due_date date not null,
  notes text default ''::text not null,
  status text default 'open'::text not null,
  resolution_notes text default ''::text not null,
  resolved_at timestamp with time zone,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
alter table public.training_quality_tasks enable row level security;

create table public.training_records (
  id uuid default gen_random_uuid() not null,
  organisation_id uuid not null,
  learner_id uuid not null,
  kind text not null,
  title text not null,
  payload jsonb default '{}'::jsonb not null,
  recorded_by uuid default auth.uid() not null,
  created_at timestamp with time zone default now() not null
);
alter table public.training_records enable row level security;

revoke all on public.chef_development_actions, public.chef_development_reviews, public.chef_promotion_reviews, public.lesson_completions, public.lesson_quizzes, public.lessons, public.memberships, public.organisations, public.quiz_attempts, public.quiz_questions, public.training_assignments, public.training_attendance, public.training_certificates, public.training_compliance_actions, public.training_compliance_reviews, public.training_events, public.training_issue_resolutions, public.training_management_meetings, public.training_meeting_actions, public.training_quality_tasks, public.training_records from public, anon, authenticated;

alter table public.chef_development_actions add constraint chef_development_actions_details_check CHECK (length(details) <= 2000);
alter table public.chef_development_actions add constraint chef_development_actions_pkey PRIMARY KEY (id);
alter table public.chef_development_actions add constraint chef_development_actions_status_check CHECK (status = ANY (ARRAY['not_started'::text, 'in_progress'::text, 'completed'::text, 'cancelled'::text]));
alter table public.chef_development_actions add constraint chef_development_actions_title_check CHECK (length(TRIM(BOTH FROM title)) >= 1 AND length(TRIM(BOTH FROM title)) <= 180);
alter table public.chef_development_reviews add constraint chef_development_reviews_development_areas_check CHECK (length(development_areas) <= 3000);
alter table public.chef_development_reviews add constraint chef_development_reviews_follow_up_actions_check CHECK (length(follow_up_actions) <= 3000);
alter table public.chef_development_reviews add constraint chef_development_reviews_objectives_check CHECK (length(objectives) <= 3000);
alter table public.chef_development_reviews add constraint chef_development_reviews_organisation_id_learner_id_period__key UNIQUE (organisation_id, learner_id, period_type, period_start);
alter table public.chef_development_reviews add constraint chef_development_reviews_period_type_check CHECK (period_type = ANY (ARRAY['monthly'::text, 'quarterly'::text]));
alter table public.chef_development_reviews add constraint chef_development_reviews_pkey PRIMARY KEY (id);
alter table public.chef_development_reviews add constraint chef_development_reviews_status_check CHECK (status = ANY (ARRAY['draft'::text, 'shared'::text, 'completed'::text]));
alter table public.chef_development_reviews add constraint chef_development_reviews_strengths_check CHECK (length(strengths) <= 3000);
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_assessment_check CHECK (assessment = ANY (ARRAY['developing'::text, 'review_ready'::text, 'deferred'::text]));
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_development_gaps_check CHECK (length(development_gaps) <= 3000);
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_next_steps_check CHECK (length(next_steps) <= 3000);
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_pkey PRIMARY KEY (id);
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_strengths_check CHECK (length(strengths) <= 3000);
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_target_role_check CHECK (target_role = ANY (ARRAY['Kitchen Porter'::text, 'Commis Chef'::text, 'Chef de Partie'::text, 'Sous Chef'::text, 'Head Chef'::text]));
alter table public.lesson_completions add constraint lesson_completions_lesson_id_learner_id_key UNIQUE (lesson_id, learner_id);
alter table public.lesson_completions add constraint lesson_completions_pkey PRIMARY KEY (id);
alter table public.lesson_quizzes add constraint lesson_quizzes_lesson_id_key UNIQUE (lesson_id);
alter table public.lesson_quizzes add constraint lesson_quizzes_pass_percent_check CHECK (pass_percent >= 1 AND pass_percent <= 100);
alter table public.lesson_quizzes add constraint lesson_quizzes_pkey PRIMARY KEY (id);
alter table public.lessons add constraint lessons_category_check CHECK (length(category) >= 1 AND length(category) <= 80);
alter table public.lessons add constraint lessons_description_check CHECK (length(description) <= 3000);
alter table public.lessons add constraint lessons_pkey PRIMARY KEY (id);
alter table public.lessons add constraint lessons_status_check CHECK (status = ANY (ARRAY['draft'::text, 'published'::text]));
alter table public.lessons add constraint lessons_steps_check CHECK (jsonb_typeof(steps) = 'array'::text);
alter table public.lessons add constraint lessons_title_check CHECK (length(title) >= 1 AND length(title) <= 160);
alter table public.memberships add constraint memberships_pkey PRIMARY KEY (organisation_id, user_id);
alter table public.memberships add constraint memberships_role_check CHECK (role = ANY (ARRAY['owner'::text, 'instructor'::text, 'learner'::text]));
alter table public.organisations add constraint organisations_name_check CHECK (length(name) >= 1 AND length(name) <= 120);
alter table public.organisations add constraint organisations_pkey PRIMARY KEY (id);
alter table public.quiz_attempts add constraint quiz_attempts_pkey PRIMARY KEY (id);
alter table public.quiz_questions add constraint quiz_questions_correct_index_check CHECK (correct_index >= 0 AND correct_index <= 3);
alter table public.quiz_questions add constraint quiz_questions_options_check CHECK (jsonb_typeof(options) = 'array'::text AND jsonb_array_length(options) = 4);
alter table public.quiz_questions add constraint quiz_questions_pkey PRIMARY KEY (id);
alter table public.quiz_questions add constraint quiz_questions_position_check CHECK ("position" >= 1 AND "position" <= 100);
alter table public.quiz_questions add constraint quiz_questions_prompt_check CHECK (length(prompt) >= 1 AND length(prompt) <= 1000);
alter table public.quiz_questions add constraint quiz_questions_quiz_id_position_key UNIQUE (quiz_id, "position");
alter table public.training_assignments add constraint training_assignments_notes_check CHECK (length(notes) <= 2000);
alter table public.training_assignments add constraint training_assignments_organisation_id_learner_id_lesson_id_key UNIQUE (organisation_id, learner_id, lesson_id);
alter table public.training_assignments add constraint training_assignments_pkey PRIMARY KEY (id);
alter table public.training_assignments add constraint training_assignments_status_check CHECK (status = ANY (ARRAY['assigned'::text, 'completed'::text, 'cancelled'::text]));
alter table public.training_attendance add constraint attendance_event_consistency CHECK (attendance = 'attended'::text OR outcome <> 'completed'::text);
alter table public.training_attendance add constraint training_attendance_attendance_check CHECK (attendance = ANY (ARRAY['attended'::text, 'absent'::text, 'excused'::text]));
alter table public.training_attendance add constraint training_attendance_instructor_feedback_check CHECK (length(instructor_feedback) <= 2000);
alter table public.training_attendance add constraint training_attendance_outcome_check CHECK (outcome = ANY (ARRAY['completed'::text, 'follow_up'::text, 'not_assessed'::text]));
alter table public.training_attendance add constraint training_attendance_pkey PRIMARY KEY (event_id);
alter table public.training_certificates add constraint training_certificates_organisation_id_learner_id_lesson_id_key UNIQUE (organisation_id, learner_id, lesson_id);
alter table public.training_certificates add constraint training_certificates_pkey PRIMARY KEY (id);
alter table public.training_compliance_actions add constraint compliance_action_resolution_consistent CHECK (status = 'resolved'::text AND length(TRIM(BOTH FROM resolution_notes)) >= 10 AND resolved_at IS NOT NULL OR status <> 'resolved'::text AND resolved_at IS NULL);
alter table public.training_compliance_actions add constraint training_compliance_actions_notes_check CHECK (length(notes) <= 2000);
alter table public.training_compliance_actions add constraint training_compliance_actions_pkey PRIMARY KEY (id);
alter table public.training_compliance_actions add constraint training_compliance_actions_resolution_notes_check CHECK (length(resolution_notes) <= 2000);
alter table public.training_compliance_actions add constraint training_compliance_actions_status_check CHECK (status = ANY (ARRAY['open'::text, 'in_progress'::text, 'resolved'::text]));
alter table public.training_compliance_actions add constraint training_compliance_actions_title_check CHECK (length(TRIM(BOTH FROM title)) >= 5 AND length(TRIM(BOTH FROM title)) <= 180);
alter table public.training_compliance_reviews add constraint training_compliance_reviews_actions_check CHECK (length(TRIM(BOTH FROM actions)) >= 10);
alter table public.training_compliance_reviews add constraint training_compliance_reviews_findings_check CHECK (length(TRIM(BOTH FROM findings)) >= 20);
alter table public.training_compliance_reviews add constraint training_compliance_reviews_period_days_check CHECK (period_days = ANY (ARRAY[30, 90, 365]));
alter table public.training_compliance_reviews add constraint training_compliance_reviews_pkey PRIMARY KEY (id);
alter table public.training_compliance_reviews add constraint training_compliance_reviews_rating_check CHECK (rating = ANY (ARRAY['action_required'::text, 'needs_improvement'::text, 'internally_satisfactory'::text]));
alter table public.training_events add constraint training_events_event_type_check CHECK (event_type = ANY (ARRAY['practical_assessment'::text, 'training_session'::text, 'competency_review'::text, 'other'::text]));
alter table public.training_events add constraint training_events_location_check CHECK (length(location) <= 160);
alter table public.training_events add constraint training_events_notes_check CHECK (length(notes) <= 2000);
alter table public.training_events add constraint training_events_pkey PRIMARY KEY (id);
alter table public.training_events add constraint training_events_status_check CHECK (status = ANY (ARRAY['scheduled'::text, 'completed'::text, 'cancelled'::text]));
alter table public.training_events add constraint training_events_title_check CHECK (length(title) >= 1 AND length(title) <= 160);
alter table public.training_events add constraint valid_training_event_duration CHECK (ends_at > starts_at AND ends_at <= (starts_at + '24:00:00'::interval));
alter table public.training_issue_resolutions add constraint training_issue_resolutions_event_id_key UNIQUE (event_id);
alter table public.training_issue_resolutions add constraint training_issue_resolutions_pkey PRIMARY KEY (id);
alter table public.training_issue_resolutions add constraint training_issue_resolutions_resolution_note_check CHECK (length(TRIM(BOTH FROM resolution_note)) >= 1 AND length(TRIM(BOTH FROM resolution_note)) <= 2000);
alter table public.training_management_meetings add constraint training_management_meetings_decisions_check CHECK (length(TRIM(BOTH FROM decisions)) >= 10 AND length(TRIM(BOTH FROM decisions)) <= 5000);
alter table public.training_management_meetings add constraint training_management_meetings_pkey PRIMARY KEY (id);
alter table public.training_management_meetings add constraint training_management_meetings_title_check CHECK (length(TRIM(BOTH FROM title)) >= 3 AND length(TRIM(BOTH FROM title)) <= 180);
alter table public.training_meeting_actions add constraint meeting_action_resolution_notes CHECK (status <> 'resolved'::text OR length(TRIM(BOTH FROM resolution_notes)) >= 10);
alter table public.training_meeting_actions add constraint training_meeting_actions_pkey PRIMARY KEY (id);
alter table public.training_meeting_actions add constraint training_meeting_actions_status_check CHECK (status = ANY (ARRAY['open'::text, 'in_progress'::text, 'resolved'::text]));
alter table public.training_meeting_actions add constraint training_meeting_actions_title_check CHECK (length(TRIM(BOTH FROM title)) >= 3 AND length(TRIM(BOTH FROM title)) <= 240);
alter table public.training_quality_tasks add constraint training_quality_tasks_issue_type_check CHECK (issue_type = ANY (ARRAY['missing_attendance'::text, 'missing_feedback'::text, 'missing_followup'::text, 'overdue_action'::text]));
alter table public.training_quality_tasks add constraint training_quality_tasks_notes_check CHECK (length(notes) <= 2000);
alter table public.training_quality_tasks add constraint training_quality_tasks_organisation_id_issue_type_source_id_key UNIQUE (organisation_id, issue_type, source_id);
alter table public.training_quality_tasks add constraint training_quality_tasks_pkey PRIMARY KEY (id);
alter table public.training_quality_tasks add constraint training_quality_tasks_resolution_notes_check CHECK (length(resolution_notes) <= 2000);
alter table public.training_quality_tasks add constraint training_quality_tasks_status_check CHECK (status = ANY (ARRAY['open'::text, 'in_progress'::text, 'resolved'::text, 'cancelled'::text]));
alter table public.training_quality_tasks add constraint training_quality_tasks_title_check CHECK (length(TRIM(BOTH FROM title)) >= 1 AND length(TRIM(BOTH FROM title)) <= 200);
alter table public.training_records add constraint training_records_kind_check CHECK (kind = ANY (ARRAY['lesson_completion'::text, 'quiz_attempt'::text, 'practical_assessment'::text, 'training_assignment'::text, 'signoff'::text, 'quality_review'::text]));
alter table public.training_records add constraint training_records_pkey PRIMARY KEY (id);
alter table public.training_records add constraint training_records_title_check CHECK (length(title) >= 1 AND length(title) <= 200);
alter table public.chef_development_actions add constraint chef_development_actions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.chef_development_actions add constraint chef_development_actions_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.chef_development_actions add constraint chef_development_actions_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.chef_development_actions add constraint chef_development_actions_review_id_fkey FOREIGN KEY (review_id) REFERENCES chef_development_reviews(id) ON DELETE SET NULL;
alter table public.chef_development_reviews add constraint chef_development_reviews_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.chef_development_reviews add constraint chef_development_reviews_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.chef_development_reviews add constraint chef_development_reviews_reviewer_id_fkey FOREIGN KEY (reviewer_id) REFERENCES auth.users(id);
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.chef_promotion_reviews add constraint chef_promotion_reviews_reviewer_id_fkey FOREIGN KEY (reviewer_id) REFERENCES auth.users(id);
alter table public.lesson_completions add constraint lesson_completions_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.lesson_completions add constraint lesson_completions_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES lessons(id) ON DELETE CASCADE;
alter table public.lesson_completions add constraint lesson_completions_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.lesson_quizzes add constraint lesson_quizzes_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES lessons(id) ON DELETE CASCADE;
alter table public.lesson_quizzes add constraint lesson_quizzes_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.lessons add constraint lessons_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.lessons add constraint lessons_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.memberships add constraint memberships_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.memberships add constraint memberships_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.quiz_attempts add constraint quiz_attempts_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.quiz_attempts add constraint quiz_attempts_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.quiz_attempts add constraint quiz_attempts_quiz_id_fkey FOREIGN KEY (quiz_id) REFERENCES lesson_quizzes(id) ON DELETE CASCADE;
alter table public.quiz_questions add constraint quiz_questions_quiz_id_fkey FOREIGN KEY (quiz_id) REFERENCES lesson_quizzes(id) ON DELETE CASCADE;
alter table public.training_assignments add constraint training_assignments_assigned_by_fkey FOREIGN KEY (assigned_by) REFERENCES auth.users(id);
alter table public.training_assignments add constraint training_assignments_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.training_assignments add constraint training_assignments_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES lessons(id) ON DELETE CASCADE;
alter table public.training_assignments add constraint training_assignments_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_attendance add constraint training_attendance_event_id_fkey FOREIGN KEY (event_id) REFERENCES training_events(id) ON DELETE CASCADE;
alter table public.training_attendance add constraint training_attendance_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id);
alter table public.training_attendance add constraint training_attendance_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_attendance add constraint training_attendance_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES auth.users(id);
alter table public.training_certificates add constraint training_certificates_issued_by_fkey FOREIGN KEY (issued_by) REFERENCES auth.users(id);
alter table public.training_certificates add constraint training_certificates_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.training_certificates add constraint training_certificates_lesson_id_fkey FOREIGN KEY (lesson_id) REFERENCES lessons(id);
alter table public.training_certificates add constraint training_certificates_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_certificates add constraint training_certificates_revoked_by_fkey FOREIGN KEY (revoked_by) REFERENCES auth.users(id);
alter table public.training_compliance_actions add constraint training_compliance_actions_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES auth.users(id);
alter table public.training_compliance_actions add constraint training_compliance_actions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.training_compliance_actions add constraint training_compliance_actions_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_compliance_actions add constraint training_compliance_actions_review_id_fkey FOREIGN KEY (review_id) REFERENCES training_compliance_reviews(id) ON DELETE CASCADE;
alter table public.training_compliance_reviews add constraint training_compliance_reviews_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_compliance_reviews add constraint training_compliance_reviews_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES auth.users(id);
alter table public.training_events add constraint training_events_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.training_events add constraint training_events_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.training_events add constraint training_events_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_issue_resolutions add constraint training_issue_resolutions_event_id_fkey FOREIGN KEY (event_id) REFERENCES training_events(id) ON DELETE CASCADE;
alter table public.training_issue_resolutions add constraint training_issue_resolutions_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id);
alter table public.training_issue_resolutions add constraint training_issue_resolutions_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_issue_resolutions add constraint training_issue_resolutions_resolved_by_fkey FOREIGN KEY (resolved_by) REFERENCES auth.users(id);
alter table public.training_management_meetings add constraint training_management_meetings_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.training_management_meetings add constraint training_management_meetings_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_meeting_actions add constraint training_meeting_actions_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES auth.users(id);
alter table public.training_meeting_actions add constraint training_meeting_actions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.training_meeting_actions add constraint training_meeting_actions_meeting_id_fkey FOREIGN KEY (meeting_id) REFERENCES training_management_meetings(id) ON DELETE CASCADE;
alter table public.training_meeting_actions add constraint training_meeting_actions_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_quality_tasks add constraint training_quality_tasks_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES auth.users(id);
alter table public.training_quality_tasks add constraint training_quality_tasks_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);
alter table public.training_quality_tasks add constraint training_quality_tasks_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.training_quality_tasks add constraint training_quality_tasks_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_records add constraint training_records_learner_id_fkey FOREIGN KEY (learner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.training_records add constraint training_records_organisation_id_fkey FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE;
alter table public.training_records add constraint training_records_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES auth.users(id);
CREATE INDEX chef_actions_org_learner_due ON public.chef_development_actions USING btree (organisation_id, learner_id, due_date);
CREATE INDEX chef_reviews_org_learner ON public.chef_development_reviews USING btree (organisation_id, learner_id, period_start DESC);
CREATE INDEX chef_promotion_reviews_team ON public.chef_promotion_reviews USING btree (organisation_id, learner_id, created_at DESC);
CREATE INDEX lesson_completions_org_learner ON public.lesson_completions USING btree (organisation_id, learner_id);
CREATE INDEX lessons_org_status ON public.lessons USING btree (organisation_id, status);
CREATE INDEX memberships_user ON public.memberships USING btree (user_id);
CREATE INDEX quiz_attempts_org_learner ON public.quiz_attempts USING btree (organisation_id, learner_id, submitted_at DESC);
CREATE INDEX training_assignments_learner ON public.training_assignments USING btree (learner_id, status);
CREATE INDEX training_assignments_org_due ON public.training_assignments USING btree (organisation_id, due_date);
CREATE INDEX training_attendance_org_idx ON public.training_attendance USING btree (organisation_id, learner_id);
CREATE INDEX certificates_learner ON public.training_certificates USING btree (organisation_id, learner_id);
CREATE INDEX training_compliance_actions_org_due ON public.training_compliance_actions USING btree (organisation_id, status, due_date);
CREATE INDEX training_compliance_reviews_org_date ON public.training_compliance_reviews USING btree (organisation_id, created_at DESC);
CREATE INDEX training_events_learner_start ON public.training_events USING btree (learner_id, starts_at);
CREATE INDEX training_events_org_start ON public.training_events USING btree (organisation_id, starts_at);
CREATE INDEX training_issue_resolutions_org ON public.training_issue_resolutions USING btree (organisation_id, resolved_at DESC);
CREATE INDEX training_management_meetings_org_date ON public.training_management_meetings USING btree (organisation_id, meeting_date DESC);
CREATE INDEX training_meeting_actions_org_due ON public.training_meeting_actions USING btree (organisation_id, status, due_date);
CREATE INDEX training_quality_tasks_org_due ON public.training_quality_tasks USING btree (organisation_id, status, due_date);
CREATE INDEX training_records_org_learner ON public.training_records USING btree (organisation_id, learner_id, created_at DESC);

CREATE FUNCTION public.get_published_quiz(p_lesson uuid)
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

CREATE FUNCTION public.is_org_member(org uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select exists(select 1 from public.memberships m where m.organisation_id=org and m.user_id=(select auth.uid())) $function$;

CREATE FUNCTION public.is_org_staff(org uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select exists(select 1 from public.memberships m where m.organisation_id=org and m.user_id=(select auth.uid()) and m.role in ('owner','instructor')) $function$;

CREATE FUNCTION public.issue_training_certificate(p_org uuid, p_learner uuid, p_lesson uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_quiz uuid;v_id uuid;
begin
 if not public.is_org_staff(p_org) then raise exception 'Instructor permission required'; end if;
 if not exists(select 1 from public.memberships where organisation_id=p_org and user_id=p_learner) then raise exception 'Learner not in organisation'; end if;
 if not exists(select 1 from public.lessons where id=p_lesson and organisation_id=p_org and status='published') then raise exception 'Published lesson required'; end if;
 if not exists(select 1 from public.lesson_completions where organisation_id=p_org and learner_id=p_learner and lesson_id=p_lesson) then raise exception 'Lesson not completed'; end if;
 select id into v_quiz from public.lesson_quizzes where organisation_id=p_org and lesson_id=p_lesson;
 if v_quiz is null then raise exception 'Lesson has no assessment'; end if;
 if not exists(select 1 from public.quiz_attempts where organisation_id=p_org and learner_id=p_learner and quiz_id=v_quiz and passed=true) then raise exception 'No passed quiz attempt'; end if;
 insert into public.training_certificates(organisation_id,learner_id,lesson_id,issued_by)
 values(p_org,p_learner,p_lesson,(select auth.uid()))
 on conflict(organisation_id,learner_id,lesson_id) do nothing returning id into v_id;
 if v_id is null then raise exception 'Certificate already exists (possibly revoked)'; end if;
 return v_id;
end $function$;

CREATE FUNCTION public.replace_lesson_quiz(p_lesson uuid, p_pass_percent integer, p_questions jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_org uuid; v_quiz uuid; v_item jsonb; v_position int:=0;
begin
 select organisation_id into v_org from public.lessons where id=p_lesson;
 if v_org is null or not public.is_org_staff(v_org) then raise exception 'Instructor access required'; end if;
 if p_pass_percent not between 1 and 100 or jsonb_typeof(p_questions)<>'array'
  or jsonb_array_length(p_questions) not between 1 and 100 then raise exception 'Invalid quiz'; end if;
 for v_item in select value from jsonb_array_elements(p_questions) loop
  if jsonb_typeof(v_item->'options')<>'array' or jsonb_array_length(v_item->'options')<>4
   or (v_item->>'correct_index') not in ('0','1','2','3')
   or length(trim(coalesce(v_item->>'prompt',''))) not between 1 and 1000
   or exists(select 1 from jsonb_array_elements_text(v_item->'options') o where length(trim(o)) not between 1 and 500)
   then raise exception 'Invalid question'; end if;
 end loop;
 insert into public.lesson_quizzes(organisation_id,lesson_id,pass_percent)
 values(v_org,p_lesson,p_pass_percent)
 on conflict(lesson_id) do update set pass_percent=excluded.pass_percent returning id into v_quiz;
 delete from public.quiz_questions where quiz_id=v_quiz;
 for v_item in select value from jsonb_array_elements(p_questions) loop
  v_position:=v_position+1;
  insert into public.quiz_questions(quiz_id,position,prompt,options,correct_index)
  values(v_quiz,v_position,v_item->>'prompt',v_item->'options',(v_item->>'correct_index')::integer);
 end loop;
 return v_quiz;
end $function$;

CREATE FUNCTION public.revoke_training_certificate(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_org uuid;
begin
 select organisation_id into v_org from public.training_certificates where id=p_id;
 if v_org is null or not public.is_org_staff(v_org) then raise exception 'Instructor permission required'; end if;
 update public.training_certificates set revoked_at=now(),revoked_by=(select auth.uid()) where id=p_id and revoked_at is null;
end $function$;

CREATE FUNCTION public.submit_quiz(p_quiz uuid, p_answers jsonb)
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

revoke execute on function public.get_published_quiz(p_lesson uuid), public.is_org_member(org uuid), public.is_org_staff(org uuid), public.issue_training_certificate(p_org uuid, p_learner uuid, p_lesson uuid), public.replace_lesson_quiz(p_lesson uuid, p_pass_percent integer, p_questions jsonb), public.revoke_training_certificate(p_id uuid), public.submit_quiz(p_quiz uuid, p_answers jsonb) from public, anon;
grant execute on function public.get_published_quiz(p_lesson uuid), public.is_org_member(org uuid), public.is_org_staff(org uuid), public.issue_training_certificate(p_org uuid, p_learner uuid, p_lesson uuid), public.replace_lesson_quiz(p_lesson uuid, p_pass_percent integer, p_questions jsonb), public.revoke_training_certificate(p_id uuid), public.submit_quiz(p_quiz uuid, p_answers jsonb) to authenticated;

create policy "Members can view their organisation" on public.organisations as PERMISSIVE for SELECT to authenticated using (is_org_member(id));
create policy "Members can view team memberships" on public.memberships as PERMISSIVE for SELECT to authenticated using (is_org_member(organisation_id));
create policy "Members can read own records and staff team records" on public.training_records as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff can create training records" on public.training_records as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (recorded_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_records.organisation_id) AND (m.user_id = training_records.learner_id))))));
create policy "Staff see drafts learners see published lessons" on public.lessons as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((status = 'published'::text) OR is_org_staff(organisation_id))));
create policy "Staff create lessons" on public.lessons as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (created_by = ( SELECT auth.uid() AS uid))));
create policy "Staff edit lessons" on public.lessons as PERMISSIVE for UPDATE to authenticated using (is_org_staff(organisation_id)) with check (is_org_staff(organisation_id));
create policy "meeting_actions_staff_select" on public.training_meeting_actions as PERMISSIVE for SELECT to authenticated using (is_org_staff(organisation_id));
create policy "Learners and staff view lesson completions" on public.lesson_completions as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Learners complete published lessons" on public.lesson_completions as PERMISSIVE for INSERT to authenticated with check (((learner_id = ( SELECT auth.uid() AS uid)) AND is_org_member(organisation_id) AND (EXISTS ( SELECT 1
   FROM lessons l
  WHERE ((l.id = lesson_completions.lesson_id) AND (l.organisation_id = lesson_completions.organisation_id) AND (l.status = 'published'::text))))));
create policy "Staff manage quiz settings" on public.lesson_quizzes as PERMISSIVE for ALL to authenticated using (is_org_staff(organisation_id)) with check ((is_org_staff(organisation_id) AND (EXISTS ( SELECT 1
   FROM lessons l
  WHERE ((l.id = lesson_quizzes.lesson_id) AND (l.organisation_id = lesson_quizzes.organisation_id))))));
create policy "Staff manage questions" on public.quiz_questions as PERMISSIVE for ALL to authenticated using ((EXISTS ( SELECT 1
   FROM lesson_quizzes q
  WHERE ((q.id = quiz_questions.quiz_id) AND is_org_staff(q.organisation_id))))) with check ((EXISTS ( SELECT 1
   FROM lesson_quizzes q
  WHERE ((q.id = quiz_questions.quiz_id) AND is_org_staff(q.organisation_id)))));
create policy "Learners see own quiz results staff see team results" on public.quiz_attempts as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff see team assignments learners see own" on public.training_assignments as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Members see own certificates staff see team" on public.training_certificates as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff create assignments" on public.training_assignments as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (assigned_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_assignments.organisation_id) AND (m.user_id = training_assignments.learner_id)))) AND (EXISTS ( SELECT 1
   FROM lessons l
  WHERE ((l.id = training_assignments.lesson_id) AND (l.organisation_id = training_assignments.organisation_id))))));
create policy "Staff update assignments" on public.training_assignments as PERMISSIVE for UPDATE to authenticated using (is_org_staff(organisation_id)) with check ((is_org_staff(organisation_id) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_assignments.organisation_id) AND (m.user_id = training_assignments.learner_id)))) AND (EXISTS ( SELECT 1
   FROM lessons l
  WHERE ((l.id = training_assignments.lesson_id) AND (l.organisation_id = training_assignments.organisation_id))))));
create policy "Staff see all events learners see own" on public.training_events as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff schedule events" on public.training_events as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (created_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_events.organisation_id) AND (m.user_id = training_events.learner_id))))));
create policy "Staff update events" on public.training_events as PERMISSIVE for UPDATE to authenticated using (is_org_staff(organisation_id)) with check ((is_org_staff(organisation_id) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_events.organisation_id) AND (m.user_id = training_events.learner_id))))));
create policy "Staff see team reviews learners see own" on public.chef_development_reviews as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff create development reviews" on public.chef_development_reviews as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (reviewer_id = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = chef_development_reviews.organisation_id) AND (m.user_id = chef_development_reviews.learner_id))))));
create policy "Staff update development reviews" on public.chef_development_reviews as PERMISSIVE for UPDATE to authenticated using (is_org_staff(organisation_id)) with check ((is_org_staff(organisation_id) AND (reviewer_id = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = chef_development_reviews.organisation_id) AND (m.user_id = chef_development_reviews.learner_id))))));
create policy "Team actions visible to staff and assigned chef" on public.chef_development_actions as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff create chef actions" on public.chef_development_actions as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (created_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = chef_development_actions.organisation_id) AND (m.user_id = chef_development_actions.learner_id)))) AND ((review_id IS NULL) OR (EXISTS ( SELECT 1
   FROM chef_development_reviews r
  WHERE ((r.id = chef_development_actions.review_id) AND (r.organisation_id = chef_development_actions.organisation_id) AND (r.learner_id = chef_development_actions.learner_id)))))));
create policy "training_compliance_reviews_staff_insert" on public.training_compliance_reviews as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (reviewed_by = auth.uid())));
create policy "Staff update chef actions" on public.chef_development_actions as PERMISSIVE for UPDATE to authenticated using (is_org_staff(organisation_id)) with check ((is_org_staff(organisation_id) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = chef_development_actions.organisation_id) AND (m.user_id = chef_development_actions.learner_id)))) AND ((review_id IS NULL) OR (EXISTS ( SELECT 1
   FROM chef_development_reviews r
  WHERE ((r.id = chef_development_actions.review_id) AND (r.organisation_id = chef_development_actions.organisation_id) AND (r.learner_id = chef_development_actions.learner_id)))))));
create policy "Staff see promotion reviews and chefs see own" on public.chef_promotion_reviews as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff create promotion reviews" on public.chef_promotion_reviews as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (reviewer_id = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = chef_promotion_reviews.organisation_id) AND (m.user_id = chef_promotion_reviews.learner_id))))));
create policy "Team can read attendance" on public.training_attendance as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id)) AND (EXISTS ( SELECT 1
   FROM training_events e
  WHERE ((e.id = training_attendance.event_id) AND (e.organisation_id = training_attendance.organisation_id) AND (e.learner_id = training_attendance.learner_id))))));
create policy "Staff can record attendance" on public.training_attendance as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (recorded_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM training_events e
  WHERE ((e.id = training_attendance.event_id) AND (e.organisation_id = training_attendance.organisation_id) AND (e.learner_id = training_attendance.learner_id))))));
create policy "compliance_actions_staff_select" on public.training_compliance_actions as PERMISSIVE for SELECT to authenticated using (is_org_staff(organisation_id));
create policy "Staff can amend attendance" on public.training_attendance as PERMISSIVE for UPDATE to authenticated using (is_org_staff(organisation_id)) with check ((is_org_staff(organisation_id) AND (recorded_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM training_events e
  WHERE ((e.id = training_attendance.event_id) AND (e.organisation_id = training_attendance.organisation_id) AND (e.learner_id = training_attendance.learner_id))))));
create policy "Team reads issue resolutions" on public.training_issue_resolutions as PERMISSIVE for SELECT to authenticated using ((is_org_member(organisation_id) AND ((learner_id = ( SELECT auth.uid() AS uid)) OR is_org_staff(organisation_id))));
create policy "Staff close evidenced followups" on public.training_issue_resolutions as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (resolved_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM (training_events e
     JOIN training_attendance a ON ((a.event_id = e.id)))
  WHERE ((e.id = a.event_id) AND (e.organisation_id = training_issue_resolutions.organisation_id) AND (e.learner_id = training_issue_resolutions.learner_id) AND (e.status <> 'cancelled'::text) AND (e.notes ~~ 'Follow-up from accountability:%'::text) AND (a.organisation_id = e.organisation_id) AND (a.learner_id = e.learner_id) AND (a.attendance = 'attended'::text) AND (a.outcome = 'completed'::text))))));
create policy "Staff read quality tasks" on public.training_quality_tasks as PERMISSIVE for SELECT to authenticated using (is_org_staff(organisation_id));
create policy "Staff create quality tasks" on public.training_quality_tasks as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (created_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_quality_tasks.organisation_id) AND (m.user_id = training_quality_tasks.learner_id)))) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_quality_tasks.organisation_id) AND (m.user_id = training_quality_tasks.assigned_to) AND (m.role = ANY (ARRAY['owner'::text, 'instructor'::text]))))) AND (status = 'open'::text) AND (resolved_at IS NULL) AND (resolution_notes = ''::text)));
create policy "Staff update quality tasks" on public.training_quality_tasks as PERMISSIVE for UPDATE to authenticated using (is_org_staff(organisation_id)) with check ((is_org_staff(organisation_id) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_quality_tasks.organisation_id) AND (m.user_id = training_quality_tasks.assigned_to) AND (m.role = ANY (ARRAY['owner'::text, 'instructor'::text]))))) AND ((status <> 'resolved'::text) OR ((length(TRIM(BOTH FROM resolution_notes)) >= 10) AND (resolved_at IS NOT NULL)))));
create policy "training_compliance_reviews_staff_select" on public.training_compliance_reviews as PERMISSIVE for SELECT to authenticated using (is_org_staff(organisation_id));
create policy "compliance_actions_staff_insert" on public.training_compliance_actions as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (created_by = auth.uid()) AND (status = 'open'::text) AND (resolved_at IS NULL) AND (resolution_notes = ''::text) AND (EXISTS ( SELECT 1
   FROM training_compliance_reviews r
  WHERE ((r.id = training_compliance_actions.review_id) AND (r.organisation_id = training_compliance_actions.organisation_id)))) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_compliance_actions.organisation_id) AND (m.user_id = training_compliance_actions.assigned_to) AND (m.role = ANY (ARRAY['owner'::text, 'instructor'::text])))))));
create policy "compliance_actions_staff_update" on public.training_compliance_actions as PERMISSIVE for UPDATE to authenticated using ((is_org_staff(organisation_id) AND (status <> 'resolved'::text))) with check ((is_org_staff(organisation_id) AND (EXISTS ( SELECT 1
   FROM training_compliance_reviews r
  WHERE ((r.id = training_compliance_actions.review_id) AND (r.organisation_id = training_compliance_actions.organisation_id)))) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_compliance_actions.organisation_id) AND (m.user_id = training_compliance_actions.assigned_to) AND (m.role = ANY (ARRAY['owner'::text, 'instructor'::text])))))));
create policy "management_meetings_staff_select" on public.training_management_meetings as PERMISSIVE for SELECT to authenticated using (is_org_staff(organisation_id));
create policy "management_meetings_staff_insert" on public.training_management_meetings as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (created_by = auth.uid())));
create policy "meeting_actions_staff_insert" on public.training_meeting_actions as PERMISSIVE for INSERT to authenticated with check ((is_org_staff(organisation_id) AND (created_by = auth.uid()) AND (EXISTS ( SELECT 1
   FROM training_management_meetings m
  WHERE ((m.id = training_meeting_actions.meeting_id) AND (m.organisation_id = training_meeting_actions.organisation_id)))) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_meeting_actions.organisation_id) AND (m.user_id = training_meeting_actions.assigned_to) AND (m.role = ANY (ARRAY['owner'::text, 'instructor'::text])))))));
create policy "meeting_actions_staff_update" on public.training_meeting_actions as PERMISSIVE for UPDATE to authenticated using ((is_org_staff(organisation_id) AND (status <> 'resolved'::text))) with check ((is_org_staff(organisation_id) AND (EXISTS ( SELECT 1
   FROM training_management_meetings m
  WHERE ((m.id = training_meeting_actions.meeting_id) AND (m.organisation_id = training_meeting_actions.organisation_id)))) AND (EXISTS ( SELECT 1
   FROM memberships m
  WHERE ((m.organisation_id = training_meeting_actions.organisation_id) AND (m.user_id = training_meeting_actions.assigned_to) AND (m.role = ANY (ARRAY['owner'::text, 'instructor'::text])))))));

notify pgrst, 'reload schema';
commit;
