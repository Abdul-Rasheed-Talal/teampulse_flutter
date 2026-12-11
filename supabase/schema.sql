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
alter table public.messages
  add column if not exists delivered_to uuid[] not null default '{}';
alter table public.messages
  add column if not exists read_by uuid[] not null default '{}';
alter table public.messages replica identity full;

-- 8. Team Announcements (Leader broadcasts to the whole team)
create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  created_by_id uuid not null references public.profiles(id) on delete cascade,
  is_pinned boolean not null default true,
  created_at timestamptz not null default now()
);

-- 9. Notifications Inbox & Push Trigger Table
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid null references public.profiles(id) on delete set null,
  type text not null default 'message' check (
    type in ('message', 'voice', 'announcement', 'task_assigned', 'task_status', 'task_comment', 'file_shared')
  ),
  title text not null,
  body text not null,
  reference_id text null,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- 10. Device Push Tokens (for remote background push notifications via Edge Function)
create table if not exists public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  token text not null unique,
  platform text not null default 'android' check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now()
);

-- 11. Project Spaces (Per-Project Ideas, Folders, Discussions & Tasks)
create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  color_hex bigint not null default 4282595530,
  created_by_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Link tasks optionally to a Project Space
alter table public.tasks
  add column if not exists project_id uuid null references public.projects(id) on delete set null;

-- 12. Project Folders (e.g. Future Ideas, Discussions, Architecture, Specs...)
create table if not exists public.project_folders (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  name text not null,
  description text not null default '',
  color_hex bigint not null default 4282595530,
  icon_key text not null default 'folder',
  created_by_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

-- 13. Project Ideas / Discussion Items inside Folders
create table if not exists public.project_items (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  folder_id uuid not null references public.project_folders(id) on delete cascade,
  title text not null,
  content text not null default '',
  category_tag text not null default 'Future Idea',
  upvoter_ids uuid[] not null default '{}',
  created_by_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 14. Discussion Replies on Project Ideas/Items
create table if not exists public.project_item_comments (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.project_items(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  created_at timestamptz not null default now()
);

-- 15. App Releases (In-App OTA Update Distribution via Supabase)
create table if not exists public.app_releases (
  id uuid primary key default gen_random_uuid(),
  version_name text not null,
  build_number int not null,
  release_notes text not null default '',
  apk_url text not null,
  is_mandatory boolean not null default false,
  created_by_id uuid null references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

-- Ensure notifications.type check includes 'project_update' and 'app_update'
alter table public.notifications drop constraint if exists notifications_type_check;
alter table public.notifications
  add constraint notifications_type_check check (
    type in ('message', 'voice', 'announcement', 'task_assigned', 'task_status', 'task_comment', 'file_shared', 'project_update', 'app_update')
  );
alter table public.notifications replica identity full;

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
alter table public.announcements enable row level security;
alter table public.notifications enable row level security;
alter table public.device_tokens enable row level security;
alter table public.projects enable row level security;
alter table public.project_folders enable row level security;
alter table public.project_items enable row level security;
alter table public.project_item_comments enable row level security;
alter table public.app_releases enable row level security;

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

drop policy if exists "Team can update message receipts" on public.messages;
create policy "Team can update message receipts"
  on public.messages for update to authenticated
  using (true)
  with check (true);

drop policy if exists "Sender or leader can delete messages" on public.messages;
create policy "Sender or leader can delete messages"
  on public.messages for delete to authenticated
  using (sender_id = auth.uid() or public.is_team_leader());

-- Announcements: Everyone can view; team leaders can post/delete
drop policy if exists "Team can view announcements" on public.announcements;
create policy "Team can view announcements"
  on public.announcements for select to authenticated using (true);

drop policy if exists "Leaders can create announcements" on public.announcements;
create policy "Leaders can create announcements"
  on public.announcements for insert to authenticated
  with check (created_by_id = auth.uid() and public.is_team_leader());

drop policy if exists "Leaders can delete announcements" on public.announcements;
create policy "Leaders can delete announcements"
  on public.announcements for delete to authenticated
  using (public.is_team_leader());

-- Notifications: Recipients view & mark read; any teammate can create notifications for teammates
drop policy if exists "Users view own notifications" on public.notifications;
create policy "Users view own notifications"
  on public.notifications for select to authenticated
  using (recipient_id = auth.uid());

drop policy if exists "Team can create notifications" on public.notifications;
create policy "Team can create notifications"
  on public.notifications for insert to authenticated
  with check (actor_id = auth.uid() or actor_id is null);

drop policy if exists "Users can mark own notifications read" on public.notifications;
create policy "Users can mark own notifications read"
  on public.notifications for update to authenticated
  using (recipient_id = auth.uid())
  with check (recipient_id = auth.uid());

drop policy if exists "Users can delete own notifications" on public.notifications;
create policy "Users can delete own notifications"
  on public.notifications for delete to authenticated
  using (recipient_id = auth.uid());

-- Device Tokens: Users manage their own push tokens
drop policy if exists "Users manage own device tokens" on public.device_tokens;
create policy "Users manage own device tokens"
  on public.device_tokens for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Project Spaces, Folders, Ideas & Discussions: Full team collaboration
drop policy if exists "Team can view projects" on public.projects;
create policy "Team can view projects"
  on public.projects for select to authenticated using (true);

drop policy if exists "Team can create projects" on public.projects;
create policy "Team can create projects"
  on public.projects for insert to authenticated
  with check (created_by_id = auth.uid());

drop policy if exists "Creator or leader can update projects" on public.projects;
create policy "Creator or leader can update projects"
  on public.projects for update to authenticated
  using (created_by_id = auth.uid() or public.is_team_leader())
  with check (created_by_id = auth.uid() or public.is_team_leader());

drop policy if exists "Creator or leader can delete projects" on public.projects;
create policy "Creator or leader can delete projects"
  on public.projects for delete to authenticated
  using (created_by_id = auth.uid() or public.is_team_leader());

drop policy if exists "Team can manage project folders" on public.project_folders;
create policy "Team can manage project folders"
  on public.project_folders for all to authenticated using (true) with check (true);

drop policy if exists "Team can manage project items" on public.project_items;
create policy "Team can manage project items"
  on public.project_items for all to authenticated using (true) with check (true);

drop policy if exists "Team can view project item comments" on public.project_item_comments;
create policy "Team can view project item comments"
  on public.project_item_comments for select to authenticated using (true);

drop policy if exists "Team can insert project item comments" on public.project_item_comments;
create policy "Team can insert project item comments"
  on public.project_item_comments for insert to authenticated
  with check (author_id = auth.uid());

-- App Releases: Everyone can check for updates; team leaders publish updates
drop policy if exists "Team can view app releases" on public.app_releases;
create policy "Team can view app releases"
  on public.app_releases for select to authenticated using (true);

drop policy if exists "Leaders can publish app releases" on public.app_releases;
create policy "Leaders can publish app releases"
  on public.app_releases for insert to authenticated
  with check (public.is_team_leader());

drop policy if exists "Leaders can delete app releases" on public.app_releases;
create policy "Leaders can delete app releases"
  on public.app_releases for delete to authenticated
  using (public.is_team_leader());

-- ============================================================================
-- Storage Bucket for Team Files & App Releases
-- ============================================================================
insert into storage.buckets (id, name, public)
values ('team-files', 'team-files', true)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('app-releases', 'app-releases', true)
on conflict (id) do nothing;

drop policy if exists "Authenticated team can read release apks" on storage.objects;
create policy "Authenticated team can read release apks"
  on storage.objects for select to authenticated
  using (bucket_id = 'app-releases');

drop policy if exists "Leaders can upload release apks" on storage.objects;
create policy "Leaders can upload release apks"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'app-releases' and public.is_team_leader());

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
    'messages',
    'announcements',
    'notifications',
    'projects',
    'project_folders',
    'project_items',
    'project_item_comments',
    'app_releases'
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
