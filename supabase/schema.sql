-- OnlineTest database schema for Supabase (PostgreSQL)
-- Run this in Supabase Dashboard > SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  role text not null default 'learner' check (role in ('admin','faculty','learner')),
  created_at timestamptz not null default now()
);

create table if not exists public.questions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  question_text text not null,
  option_a text not null, option_b text not null, option_c text not null, option_d text not null,
  correct_option smallint not null check (correct_option between 0 and 3),
  difficulty text not null default 'Medium' check (difficulty in ('Easy','Medium','Hard')),
  subject text not null default '', topic text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.tests (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  duration_minutes integer not null check (duration_minutes between 1 and 600),
  pass_percentage integer not null default 40 check (pass_percentage between 0 and 100),
  status text not null default 'draft' check (status in ('draft','published','archived')),
  created_at timestamptz not null default now()
);

create table if not exists public.test_questions (
  test_id uuid not null references public.tests(id) on delete cascade,
  question_id uuid not null references public.questions(id) on delete cascade,
  position integer not null default 0,
  primary key (test_id, question_id)
);

create table if not exists public.attempts (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null references public.tests(id) on delete cascade,
  learner_id uuid not null references auth.users(id) on delete cascade,
  started_at timestamptz not null default now(),
  submitted_at timestamptz,
  score integer,
  total_questions integer,
  percentage numeric(5,2),
  status text not null default 'in_progress' check (status in ('in_progress','submitted','expired')),
  unique(test_id, learner_id, id)
);

create table if not exists public.attempt_answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.attempts(id) on delete cascade,
  question_id uuid not null references public.questions(id),
  selected_option smallint check (selected_option between 0 and 3),
  is_correct boolean not null default false,
  unique(attempt_id, question_id)
);

create table if not exists public.proctor_events (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references public.attempts(id) on delete cascade,
  event_type text not null,
  event_detail jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now()
);

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public
as $$ select exists(select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','faculty')) $$;

alter table public.profiles enable row level security;
alter table public.questions enable row level security;
alter table public.tests enable row level security;
alter table public.test_questions enable row level security;
alter table public.attempts enable row level security;
alter table public.attempt_answers enable row level security;
alter table public.proctor_events enable row level security;

create policy "profile read self or staff" on public.profiles for select using (id = auth.uid() or public.is_staff());
create policy "profile self insert learner only" on public.profiles for insert with check (id = auth.uid() and role = 'learner');
create policy "profile self update name only" on public.profiles for update using (id = auth.uid()) with check (id = auth.uid() and role = 'learner');

create policy "staff manage questions" on public.questions for all using (public.is_staff() and owner_id = auth.uid()) with check (public.is_staff() and owner_id = auth.uid());
create policy "staff manage tests" on public.tests for all using (public.is_staff() and owner_id = auth.uid()) with check (public.is_staff() and owner_id = auth.uid());
create policy "staff manage test questions" on public.test_questions for all using (public.is_staff()) with check (public.is_staff());
create policy "learners see published tests" on public.tests for select using (status = 'published' or (public.is_staff() and owner_id = auth.uid()));
create policy "learners see questions in published tests" on public.questions for select using (
  public.is_staff() or exists (
    select 1 from public.test_questions tq join public.tests t on t.id = tq.test_id
    where tq.question_id = questions.id and t.status = 'published'
  )
);
create policy "learners see published test question mapping" on public.test_questions for select using (
  exists(select 1 from public.tests t where t.id = test_id and t.status = 'published') or public.is_staff()
);

create policy "learner own attempts and staff view" on public.attempts for select using (learner_id = auth.uid() or public.is_staff());
create policy "learner create own attempts" on public.attempts for insert with check (learner_id = auth.uid());
create policy "learner update own attempts" on public.attempts for update using (learner_id = auth.uid()) with check (learner_id = auth.uid());
create policy "answers own attempt or staff" on public.attempt_answers for select using (
  exists(select 1 from public.attempts a where a.id = attempt_id and (a.learner_id = auth.uid() or public.is_staff()))
);
create policy "learner insert own answers" on public.attempt_answers for insert with check (
  exists(select 1 from public.attempts a where a.id = attempt_id and a.learner_id = auth.uid() and a.status = 'in_progress')
);
create policy "learner update own answers" on public.attempt_answers for update using (
  exists(select 1 from public.attempts a where a.id = attempt_id and a.learner_id = auth.uid() and a.status = 'in_progress')
);
create policy "proctor events own attempt or staff" on public.proctor_events for select using (
  exists(select 1 from public.attempts a where a.id = attempt_id and (a.learner_id = auth.uid() or public.is_staff()))
);
create policy "learner log own proctor events" on public.proctor_events for insert with check (
  exists(select 1 from public.attempts a where a.id = attempt_id and a.learner_id = auth.uid())
);


-- Automatically create a learner profile for each new Auth account.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, role)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''), 'learner')
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();


-- Bootstrap an administrator after signing up:
-- update public.profiles set role = 'admin' where id = 'AUTH_USER_UUID';
-- Never expose a Supabase service_role key in browser code.

-- Explicit table privileges for the authenticated Question Bank UI.
-- Row Level Security policies above still restrict which rows staff can access.
grant select, insert, update, delete on public.questions to authenticated;
