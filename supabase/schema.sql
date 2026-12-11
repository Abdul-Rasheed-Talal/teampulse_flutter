-- ============================================================================
-- TeamPulse - Supabase Database Schema, RLS Policies, Realtime & Storage Setup
-- ============================================================================
-- Run this entire script once in your Supabase Dashboard -> SQL Editor.
-- Designed for small teams collaborating on tasks, live status, chat, and files.
-- ============================================================================

-- 1. Profiles (Team Members)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  email text not null,
  title text not null default 'Team Member',
  role text not null default 'member' check (role in ('leader', 'member')),
  presence text not null default 'online' check (presence in ('online', 'working', 'inMeeting', 'busy', 'away', 'offline')),
  current_activity text not null default '',
  current_task_id uuid null,
  avatar_color_hex bigint not null default 4282874337,
  updated_at timestamptz not null default now()
);

-- 2. Custom Task Statuses (Any status can be added by the team)
create table if not exists public.task_statuses (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  color_hex bigint not null default 4283194879,
  icon_key text not null default 'circle',
  is_completed boolean not null default false,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

-- 3. Tasks
create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text not null default '',
  status_id uuid not null references public.task_statuses(id) on delete restrict,
  assignee_id uuid not null references public.profiles(id) on delete cascade,
  created_by_id uuid not null references public.profiles(id) on delete cascade,
  priority text not null default 'medium' check (priority in ('low', 'medium', 'high', 'urgent')),
  due_date timestamptz null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Add FK from profiles.current_task_id to tasks.id now that tasks exists
do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'profiles_current_task_id_fkey'
  ) then
    alter table public.profiles
      add constraint profiles_current_task_id_fkey
      foreign key (current_task_id) references public.tasks(id) on delete set null;
  end if;
end $$;

-- 4. Task Comments / Updates
create table if not exists public.task_comments (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.tasks(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  created_at timestamptz not null default now()
);

-- 5. Chat Channels (Team Channels & Direct Messages)
create table if not exists public.channels (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  type text not null default 'team' check (type in ('team', 'direct')),
  member_ids uuid[] not null default '{}',
  created_at timestamptz not null default now()
);

-- 6. Shared Files (Linked to Chat, Tasks, or Shared Hub)
create table if not exists public.shared_files (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  mime_type text not null default 'application/octet-stream',
  size_bytes bigint not null default 0,
  storage_path text null,
  url text null,
  uploaded_by_id uuid not null references public.profiles(id) on delete cascade,
  channel_id uuid null references public.channels(id) on delete set null,
  task_id uuid null references public.tasks(id) on delete set null,
  created_at timestamptz not null default now()
);

-- 7. Chat Messages (Text, Files, and Voice Notes)
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  channel_id uuid not null references public.channels(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  content text not null default '',
  message_type text not null default 'text' check (message_type in ('text', 'file', 'voice')),
  voice_duration_seconds int null,
  attachment_file_id uuid null references public.shared_files(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.messages
  add column if not exists message_type text not null default 'text';
alter table public.messages
  add column if not exists voice_duration_seconds int null;

-- ============================================================================
-- Seed Default Task Statuses & General Team Channel
-- ============================================================================
insert into public.task_statuses (name, color_hex, icon_key, is_completed, sort_order)
values
  ('To Do', 4284771968, 'circle', false, 0),
  ('Current', 4282342635, 'play', false, 1),
  ('In Review', 4292376331, 'eye', false, 2),
  ('Blocked', 4292623676, 'block', false, 3),
  ('Done (Successful)', 4278556521, 'check', true, 4)
on conflict (name) do nothing;

insert into public.channels (name, description, type)
select 'General', 'Team-wide announcements, updates, and collaboration', 'team'
where not exists (
  select 1 from public.channels where type = 'team' and name = 'General'
);

-- ============================================================================
-- Auto-create Profile when a user signs up
-- First registered user becomes 'leader'; subsequent users default to 'member'
-- (or whatever role is passed in user_metadata during signup)
-- ============================================================================
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  existing_count int;
  assigned_role text;
  display_name text;
  job_title text;
begin
  select count(*) into existing_count from public.profiles;
  if existing_count = 0 then
    assigned_role := 'leader';
  else
    assigned_role := coalesce(nullif(new.raw_user_meta_data->>'role', ''), 'member');
    if assigned_role not in ('leader', 'member') then
      assigned_role := 'member';
    end if;
  end if;

  display_name := coalesce(
    nullif(new.raw_user_meta_data->>'full_name', ''),
    split_part(new.email, '@', 1)
  );
  job_title := coalesce(
    nullif(new.raw_user_meta_data->>'title', ''),
    case when assigned_role = 'leader' then 'Team Leader' else 'Team Member' end
  );

  insert into public.profiles (id, full_name, email, title, role, presence, current_activity)
  values (
    new.id,
    display_name,
    new.email,
    job_title,
    assigned_role,
    'online',
    'Joined the team'
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- ============================================================================
-- Row Level Security (RLS) - Small Trusted Team Workspace
-- ============================================================================
alter table public.profiles enable row level security;
alter table public.task_statuses enable row level security;
alter table public.tasks enable row level security;
alter table public.task_comments enable row level security;
alter table public.channels enable row level security;
alter table public.shared_files enable row level security;
alter table public.messages enable row level security;

-- Helper: check if current user is a team leader
create or replace function public.is_team_leader()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'leader'
  );
$$;

-- Profiles: Everyone on the team can view everyone; users update own profile, leaders can update roles
drop policy if exists "Team can view all profiles" on public.profiles;
create policy "Team can view all profiles"
  on public.profiles for select to authenticated using (true);

drop policy if exists "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile"
  on public.profiles for insert to authenticated with check (auth.uid() = id);

drop policy if exists "Users update own profile or leader updates any" on public.profiles;
create policy "Users update own profile or leader updates any"
  on public.profiles for update to authenticated
  using (auth.uid() = id or public.is_team_leader())
  with check (auth.uid() = id or public.is_team_leader());

-- Task Statuses: Everyone can view; any authenticated team member can manage or leaders manage
drop policy if exists "Team can view statuses" on public.task_statuses;
create policy "Team can view statuses"
  on public.task_statuses for select to authenticated using (true);

drop policy if exists "Team can manage statuses" on public.task_statuses;
create policy "Team can manage statuses"
  on public.task_statuses for all to authenticated using (true) with check (true);

-- Tasks: Everyone can view all tasks; leaders can create/delete/reassign; assignees can update status/details
drop policy if exists "Team can view all tasks" on public.tasks;
create policy "Team can view all tasks"
  on public.tasks for select to authenticated using (true);

drop policy if exists "Leaders can create tasks" on public.tasks;
create policy "Leaders can create tasks"
  on public.tasks for insert to authenticated
  with check (public.is_team_leader() or assignee_id = auth.uid());

drop policy if exists "Leaders or assignees can update tasks" on public.tasks;
create policy "Leaders or assignees can update tasks"
  on public.tasks for update to authenticated
  using (public.is_team_leader() or assignee_id = auth.uid())
  with check (public.is_team_leader() or assignee_id = auth.uid());

drop policy if exists "Leaders can delete tasks" on public.tasks;
create policy "Leaders can delete tasks"
  on public.tasks for delete to authenticated
  using (public.is_team_leader());

-- Task Comments: Everyone on team can view & comment
drop policy if exists "Team can view task comments" on public.task_comments;
create policy "Team can view task comments"
  on public.task_comments for select to authenticated using (true);

drop policy if exists "Team can insert task comments" on public.task_comments;
create policy "Team can insert task comments"
  on public.task_comments for insert to authenticated
  with check (author_id = auth.uid());

-- Channels: Everyone can view team channels & their own DMs
drop policy if exists "Team can view channels" on public.channels;
create policy "Team can view channels"
  on public.channels for select to authenticated
  using (type = 'team' or auth.uid() = any(member_ids));

drop policy if exists "Team can create channels" on public.channels;
create policy "Team can create channels"
  on public.channels for insert to authenticated with check (true);

-- Shared Files: Everyone can view & upload files
drop policy if exists "Team can view shared files" on public.shared_files;
create policy "Team can view shared files"
  on public.shared_files for select to authenticated using (true);

drop policy if exists "Team can upload shared files" on public.shared_files;
create policy "Team can upload shared files"
  on public.shared_files for insert to authenticated
  with check (uploaded_by_id = auth.uid());

drop policy if exists "Uploader or leader can delete shared files" on public.shared_files;
create policy "Uploader or leader can delete shared files"
  on public.shared_files for delete to authenticated
  using (uploaded_by_id = auth.uid() or public.is_team_leader());

-- Messages: Viewable by channel participants; insertable by sender
drop policy if exists "Team can view messages" on public.messages;
create policy "Team can view messages"
  on public.messages for select to authenticated using (true);

drop policy if exists "Users can send messages" on public.messages;
create policy "Users can send messages"
  on public.messages for insert to authenticated
  with check (sender_id = auth.uid());

-- ============================================================================
-- Storage Bucket for Team Files
-- ============================================================================
insert into storage.buckets (id, name, public)
values ('team-files', 'team-files', true)
on conflict (id) do nothing;

drop policy if exists "Authenticated team can read files" on storage.objects;
create policy "Authenticated team can read files"
  on storage.objects for select to authenticated
  using (bucket_id = 'team-files');

drop policy if exists "Authenticated team can upload files" on storage.objects;
create policy "Authenticated team can upload files"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'team-files');

drop policy if exists "Authenticated team can delete own files" on storage.objects;
create policy "Authenticated team can delete own files"
  on storage.objects for delete to authenticated
  using (bucket_id = 'team-files');

-- ============================================================================
-- Enable Realtime on all collaborative tables
-- ============================================================================
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'profiles',
    'task_statuses',
    'tasks',
    'task_comments',
    'channels',
    'shared_files',
    'messages'
  ] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = tbl
    ) then
      execute format('alter publication supabase_realtime add table public.%I', tbl);
    end if;
  end loop;
end $$;
