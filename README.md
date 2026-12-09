# OnlineTest

OnlineTest is a browser-based MCQ assessment platform. The repository is hosted on GitHub Pages; Supabase is used for authentication and the shared PostgreSQL database.

## Current prototype
The existing `index.html` is a local-browser prototype. It stores demo questions, tests and results in localStorage. It is not suitable for real examinations or multiple learners yet.

## Backend foundation added
`supabase/schema.sql` creates profiles, question bank, tests, test-question mapping, attempts, answers and proctor-event tables, with Row Level Security policies.

## Connect the free Supabase backend
1. Create a project at https://supabase.com/dashboard (the Free plan is suitable to start).
2. Open **SQL Editor**, paste `supabase/schema.sql`, and run it.
3. In **Project Settings → API**, copy the Project URL and the **anon/public** key.
4. Do not put the `service_role` key in the website or share it.
5. Create the first account using Supabase Auth, then set that user's profile role to admin using the SQL below.

```sql
select id, email from auth.users;
update public.profiles set role = 'admin' where id = 'PASTE_AUTH_USER_UUID';
```

## Important implementation notes
- A production browser exam cannot be made tamper-proof by JavaScript. Visibility changes, fullscreen exits, copy/paste and context-menu events can be logged as warnings, but learners can bypass browser-only controls.
- Correct answers must not be sent to the learner's browser before submission. Production scoring should run in a trusted server-side function, with strict RLS and server-side validation.
- Before using this for high-stakes exams, add server-side scoring, attempt limits, server-controlled timers, audit logs, backups, accessibility checks and security testing.
- GitHub Pages serves static files only; it does not host a private backend. Supabase provides the separate authentication/database layer.

## Publish
In GitHub **Settings → Pages**, choose **Deploy from a branch**, branch `main`, folder `/(root)`. Wait for the deployment to finish, then open:
https://chetansharma-cloud.github.io/onlinetest/
