# TeamPulse — Team Tasks, Live Status, Real-Time Chat & File Sharing

A production-ready Flutter mobile app built for small teams to manage tasks, see what every teammate is doing in real time, chat with zero-delay WebSockets and voice notes, and share files — backed by Supabase.

## Features

- **Live Team Status Board (`Team` tab)**
  - Everyone sees every teammate's live presence (`Available`, `Working`, `In a Meeting`, `Focused / Busy`, `Away`, `Offline`), what they are currently working on, and their active tasks.
  - One-tap status updates with optional linking to an assigned task.
  - Role badges (`Team Leader` / `Team Member`), 1-tap Direct Message, and Leader task assignment directly from any teammate's profile.
- **Task Management & Any Custom Status (`Tasks` tab)**
  - Team Leaders can create, assign, reassign, edit, and delete tasks.
  - Everyone can view all team tasks or filter by **All Team / My Tasks**, **Team Member**, **Status**, or search.
  - One-tap completion from **`Current`** to **`Done (Successful)`** plus a full **Custom Status Manager** so your team can add, customize, or remove any workflow status.
  - Task detail view with attached files and progress comments.
- **Project Spaces, Future Ideas & Discussions (`Projects` tab)**
  - Create dedicated **Project Spaces** by project name.
  - Organize each project with custom category **Folders** (such as `Future Ideas`, `Discussions`, `Architecture`, `UI Concepts`, `Client Notes`, etc.).
  - Post ideas and topics with tags, team upvotes, threaded discussion replies, and one-tap **Turn into Task**.
  - Manage project-scoped **Tasks** inside each project space (synced with the main `Tasks` tab with project badges).
- **Zero-Delay Real-Time Chat & Voice Notes (`Chat` tab)**
  - Powered by Supabase Realtime **WebSocket Broadcast** + incremental Postgres sync + optimistic UI updates, with a live **`Live WS`** connection badge and real-time **typing / voice-recording indicators**.
  - `# General` team channel, custom team channels, and 1-on-1 Direct Messages.
  - **Voice Notes**: Record and send audio voice notes with inline waveform playback.
  - Attach and share files directly inside messages with previews and downloads.
- **Push Notifications, In-App Popups & Team Announcements**
  - Instant **floating popup banners** + **native Android/iOS/Web OS heads-up push notifications** whenever someone sends a message, voice note, team announcement, task assignment, task status change, comment, or shared file.
  - Dedicated **Team Announcements** card on the Team tab (Leaders can broadcast announcements to everyone) and a **Notifications Inbox** with unread badge count, mark-all-read, and tap-to-open navigation.
  - Includes a ready-to-deploy Supabase Edge Function ([`supabase/functions/send-push/index.ts`](supabase/functions/send-push/index.ts)) and `device_tokens` table for optional background push when the app is completely closed.
- **Shared Files Hub (`Files` tab)**
  - Central searchable hub of all files and voice notes shared across chat, tasks, or uploaded directly to Supabase Storage.

## First-Time Database Setup (One-Time)

Your Supabase project credentials are already configured by default in `lib/core/config/supabase_config.dart`.

Before signing up for the first time:
1. Open your Supabase Dashboard → **SQL Editor**.
2. Paste and run the full contents of [`supabase/schema.sql`](supabase/schema.sql).
   - Creates all tables (`profiles`, `task_statuses`, `tasks`, `task_comments`, `channels`, `messages`, `shared_files`), Row Level Security policies, Realtime WebSocket publications, the `team-files` storage bucket, default statuses, and the `# General` channel.
3. Optional: In Supabase Dashboard → **Authentication → Providers → Email**, disable **Confirm email** if you want teammates to sign up and enter immediately without email verification.

## Run & Build

```bash
flutter pub get
flutter run
```

To build a release Android APK:

```bash
flutter build apk --release
```

The first teammate who creates an account automatically becomes **Team Leader**. Every additional teammate who creates an account joins the same live workspace automatically.
