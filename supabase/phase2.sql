-- OnlineTest Phase 2: database foundation for shared tests and both learner access methods.
-- Safe to run once; existing questions and tests are preserved.

alter table public.tests
  add column if not exists description text not null default '',
  add column if not exists access_mode text not null default 'both',
  add column if not exists starts_at timestamptz,
  add column if not exists ends_at timestamptz,
  add column if not exists access_token uuid not null default gen_random_uuid(),
  add column if not exists shuffle_questions boolean not null default false,
  add column if not exists shuffle_options boolean not null default false,
  add column if not exists negative_marking numeric(5,2) not null default 0;

alter table public.tests
  drop constraint if exists tests_access_mode_check;
alter table public.tests
  add constraint tests_access_mode_check
  check (access_mode in ('link','login','both'));

alter table public.tests
  drop constraint if exists tests_negative_marking_check;
alter table public.tests
  add constraint tests_negative_marking_check
  check (negative_marking >= 0 and negative_marking <= 100);

create unique index if not exists tests_access_token_uidx
  on public.tests(access_token);

-- Direct-link attempts can be taken by learners who do not have an account.
-- Registered learners will still have learner_id populated.
alter table public.attempts
  alter column learner_id drop not null;

alter table public.attempts
  add column if not exists learner_name text not null default '',
  add column if not exists learner_email text not null default '',
  add column if not exists external_learner_id text not null default '';

-- Table privileges; existing RLS policies continue to control row access.
grant select, insert, update, delete
on public.tests, public.test_questions
to authenticated;

grant select, insert, update
on public.attempts
to authenticated;

grant select, insert, update
on public.attempt_answers, public.proctor_events
to authenticated;

grant usage on schema public to anon, authenticated;

