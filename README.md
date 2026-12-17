# Brickspace — LEGO Builds Community

A responsive, static HTML community for sharing LEGO creations. Built with vanilla HTML/CSS/JavaScript, Supabase Auth, Postgres and Supabase Storage. Designed for Vercel static hosting.

## Features

- Email/password account creation and login (Supabase Auth)
- The first registered account is automatically assigned the **admin** role. A Postgres advisory transaction lock makes the first-admin assignment safe if signups happen at nearly the same time.
- Public community feed and member profiles
- Upload a build photo (8 MB max; JPEG, PNG, WebP or GIF) and add a caption
- Comments, @username mention styling, likes and emoji reactions
- Share a post using the native share sheet or copy its link
- My Builds and Liked Builds filters
- Admin post removal
- Row Level Security policies for database and storage access

## 1. Create the Supabase project

1. Create a project at https://supabase.com/dashboard.
2. Open **SQL Editor → New query**.
3. Paste the full contents of `schema.sql` and run it.
4. In **Project Settings → API**, copy the Project URL and the anon/public key.
5. Open `index.html` and replace:
   - `YOUR_SUPABASE_URL`
   - `YOUR_SUPABASE_ANON_KEY`
6. Commit and push the updated `index.html` to GitHub.

Only use the Supabase **anon/public** key in browser code. Never put a service-role key in this website or commit it to GitHub.

## 2. Configure authentication

In Supabase **Authentication → URL Configuration**, set the Site URL to your Vercel deployment URL (for example `https://your-project.vercel.app`). Add that URL and your local development URL (`http://localhost:8000`) to the Redirect URLs allow list.

For quick testing you may turn off email confirmation in **Authentication → Providers → Email**. For a public launch, keep email confirmation enabled and configure SMTP so signup emails are delivered reliably.

## 3. Deploy on Vercel

1. Import `chenroyceguanhao/lego-builds` from GitHub in Vercel, or use the Vercel project created for this repo.
2. Framework preset: **Other**. Build command: leave blank. Output directory: `.` (the repository root).
3. Deploy. Every push to the production branch will trigger a new deployment.
4. Add the Vercel URL to Supabase Auth's Site URL and Redirect URLs.

No server-side secrets or build step are required.

## 4. Make yourself the first admin

The first account created after the schema trigger is installed becomes admin automatically. Create your own account first, then invite other builders. If someone has already registered first, do not manually edit client-side code to promote yourself; use the Supabase SQL Editor as the project owner to review and assign the intended admin account:

```sql
-- Replace the email with the intended administrator's email.
update public.profiles
set role = 'admin'
where id = (select id from auth.users where email = 'you@example.com');
```

## Notes / current scope

- @mentions are recognized and styled in captions and comments. The current version does not yet send mention notifications or provide an autocomplete people picker.
- Share uses the browser's native share sheet where available, otherwise copies a direct post link.
- This is a first working version. Before a large public launch, add report/block workflows, moderation audit logs, rate limits, image moderation, pagination, password reset UI and email notification delivery.
- Posts are publicly readable by design. Do not upload private information or images you do not have permission to share.

## Local preview

Run a static server from the project directory, for example:

```bash
python3 -m http.server 8000
```

Then open http://localhost:8000.
