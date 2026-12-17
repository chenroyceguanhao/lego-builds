-- Brickspace / LEGO Builds community schema
-- Run this entire file in Supabase Dashboard -> SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Builder',
  avatar_url text,
  role text not null default 'member' check (role in ('admin','member')),
  created_at timestamptz not null default now()
);
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  caption text not null default '' check (char_length(caption) <= 2000),
  image_url text,
  created_at timestamptz not null default now(),
  constraint posts_need_content check (char_length(trim(caption)) > 0 or image_url is not null)
);
create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);
create table if not exists public.reactions (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null check (emoji in ('❤️','🔥','👏','😍','🧱','🚀')),
  created_at timestamptz not null default now(),
  unique(post_id,user_id,emoji)
);
create index if not exists posts_created_at_idx on public.posts(created_at desc);
create index if not exists posts_user_id_idx on public.posts(user_id);
create index if not exists comments_post_id_idx on public.comments(post_id);
create index if not exists reactions_post_id_idx on public.reactions(post_id);

-- Assign the first profile created the admin role. The advisory lock serializes
-- simultaneous first signups, so only one account can become the initial admin.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
declare assigned_role text;
begin
  perform pg_advisory_xact_lock(834726193);
  if not exists (select 1 from public.profiles where role = 'admin') then
    assigned_role := 'admin';
  else
    assigned_role := 'member';
  end if;
  insert into public.profiles(id, display_name, role)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), split_part(new.email,'@',1), 'Builder'),
    assigned_role
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.posts enable row level security;
alter table public.comments enable row level security;
alter table public.reactions enable row level security;

-- Public community: anyone can browse profiles, posts, comments and reactions.
create policy "Profiles are viewable by everyone" on public.profiles for select using (true);
create policy "Users can update their own profile" on public.profiles for update to authenticated
using (auth.uid() = id) with check (auth.uid() = id and role = (select p.role from public.profiles p where p.id = auth.uid()));

create policy "Posts are viewable by everyone" on public.posts for select using (true);
create policy "Signed-in users can create posts as themselves" on public.posts for insert to authenticated
with check (auth.uid() = user_id);
create policy "Owners and admins can delete posts" on public.posts for delete to authenticated
using (auth.uid() = user_id or exists(select 1 from public.profiles where id = auth.uid() and role = 'admin'));
create policy "Owners can edit posts" on public.posts for update to authenticated
using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "Comments are viewable by everyone" on public.comments for select using (true);
create policy "Signed-in users can comment as themselves" on public.comments for insert to authenticated
with check (auth.uid() = user_id);
create policy "Comment authors can delete their comments" on public.comments for delete to authenticated
using (auth.uid() = user_id or exists(select 1 from public.profiles where id = auth.uid() and role = 'admin'));

create policy "Reactions are viewable by everyone" on public.reactions for select using (true);
create policy "Signed-in users can react as themselves" on public.reactions for insert to authenticated
with check (auth.uid() = user_id);
create policy "Users can remove their own reactions" on public.reactions for delete to authenticated
using (auth.uid() = user_id);

-- Public read bucket for community post images. Uploads are restricted to each user's folder.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('build-photos','build-photos',true,8388608,array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do update set public = true, file_size_limit = 8388608,
allowed_mime_types = array['image/jpeg','image/png','image/webp','image/gif'];

create policy "Community build images are public" on storage.objects for select
using (bucket_id = 'build-photos');
create policy "Users upload images to their own folder" on storage.objects for insert to authenticated
with check (bucket_id = 'build-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Users delete their own build images" on storage.objects for delete to authenticated
using (bucket_id = 'build-photos' and (storage.foldername(name))[1] = auth.uid()::text);
